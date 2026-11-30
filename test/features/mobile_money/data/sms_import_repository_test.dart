import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/mobile_money/data/sms_import_repository.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../../helpers.dart';
import '../fixture_cases.dart';

const _transactionId = '4d5e6f70-8192-4a0b-9c2d-3e4f5a6b7c8d';

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );
  final moov = FixtureFile.load(
    moovFixturesPath,
    MobileMoneyOperator.moovMoney,
  );
  final allCases = [...orange.cases, ...moov.cases];
  final recognised = allCases.where((c) => c.expectedJson != null).toList();
  final rejected = allCases.where((c) => c.expectedJson == null).toList();
  final orangeTransfer = orange.cases.firstWhere(
    (c) => c.id == 'transfer_sent_zero_fees',
  );

  late AppDatabase db;
  late SmsImportRepository repository;
  late DateTime now;

  setUp(() {
    db = memoryDatabase();
    now = DateTime.utc(2026, 11, 30, 21);
    repository = SmsImportRepository(db, () => now);
  });

  tearDown(() => db.close());

  Future<SmsImportResult> importCase(FixtureCase c) => repository.importSms(
    sender: c.sender,
    body: c.body,
    receivedAt: c.receivedAt,
  );

  Future<List<SmsImportRow>> rows() => db.select(db.smsImports).get();

  group('import', () {
    test('chaque fixture reconnue donne une proposition en attente', () async {
      for (final c in recognised) {
        expect(await importCase(c), SmsImportResult.imported, reason: c.id);
      }
      final pending = await repository.watchPending().first;
      expect(pending, hasLength(recognised.length));

      for (final c in recognised) {
        final expected = c.expected(1)!;
        final stored = pending.singleWhere(
          (p) => p.detected.reference == expected.reference,
        );
        expect(stored.detected, expected, reason: c.id);
        expect(stored.status, SmsImportStatus.pending);
        expect(stored.rawBody, c.body);
        expect(stored.sender, c.sender);
        expect(stored.receivedAt, c.receivedAt);
        expect(stored.createdAt, now);
        expect(stored.dedupKey, smsDedupKey(expected));
        expect(stored.transactionId, isNull);
        expect(stored.decidedAt, isNull);
      }
    });

    test('les rejets ne stockent rien', () async {
      for (final c in rejected) {
        expect(await importCase(c), SmsImportResult.unrecognised, reason: c.id);
      }
      expect(await rows(), isEmpty);
    });

    test('expéditeur inconnu, vide ou trop long → rien stocké', () async {
      for (final sender in ['Orange', 'Wave', '', '   ', 'x' * 101]) {
        expect(
          await repository.importSms(
            sender: sender,
            body: orangeTransfer.body,
            receivedAt: orangeTransfer.receivedAt,
          ),
          SmsImportResult.unrecognised,
          reason: sender,
        );
      }
      expect(await rows(), isEmpty);
    });

    test('texte de plus de 2 000 caractères → rien stocké', () async {
      final long = orangeTransfer.body.padRight(
        SmsImportRepository.maxBodyLength + 1,
      );
      expect(
        await repository.importSms(
          sender: orangeTransfer.sender,
          body: long,
          receivedAt: orangeTransfer.receivedAt,
        ),
        SmsImportResult.unrecognised,
      );
      expect(await rows(), isEmpty);

      final exact = orangeTransfer.body.padRight(
        SmsImportRepository.maxBodyLength,
      );
      expect(
        await repository.importSms(
          sender: orangeTransfer.sender,
          body: exact,
          receivedAt: orangeTransfer.receivedAt,
        ),
        SmsImportResult.imported,
      );
    });

    test('expéditeur gardé sans espaces autour', () async {
      await repository.importSms(
        sender: '  OrangeMoney ',
        body: orangeTransfer.body,
        receivedAt: orangeTransfer.receivedAt,
      );
      expect((await rows()).single.sender, 'OrangeMoney');
    });
  });

  group('doublons', () {
    test('même SMS deux fois → imported puis duplicate', () async {
      expect(await importCase(orangeTransfer), SmsImportResult.imported);
      expect(await importCase(orangeTransfer), SmsImportResult.duplicate);
      expect(await rows(), hasLength(1));
    });

    test('même opération, texte et réception différents → duplicate', () async {
      await importCase(orangeTransfer);
      expect(
        await repository.importSms(
          sender: 'Orange Money',
          body: '${orangeTransfer.body}\n',
          receivedAt: orangeTransfer.receivedAt.add(const Duration(days: 3)),
        ),
        SmsImportResult.duplicate,
      );
    });

    test('après acceptation ou refus → toujours duplicate', () async {
      final moovPayment = moov.cases.firstWhere(
        (c) => c.id == 'merchant_payment',
      );
      await importCase(orangeTransfer);
      await importCase(moovPayment);
      final pending = await repository.watchPending().first;
      await repository.markAccepted(
        pending.firstWhere((p) => p.sender == 'OrangeMoney').id,
        transactionId: _transactionId,
      );
      await repository.markIgnored(
        pending.firstWhere((p) => p.sender == 'Moov Money').id,
      );

      expect(await importCase(orangeTransfer), SmsImportResult.duplicate);
      expect(await importCase(moovPayment), SmsImportResult.duplicate);
      expect(await rows(), hasLength(2));
    });

    Future<String> addSmsTransaction(String reference) async {
      final transactions = TransactionRepository(db, () => now);
      final created = await transactions.addTransaction(
        type: TransactionType.expense,
        amount: const Money(5000, Currency.xof),
        date: LocalDate(2026, 11, 30),
        categoryId: defaultCategories.first.id,
        source: TransactionSource.sms,
        externalRef: reference,
      );
      return created.id;
    }

    test('transaction SMS de même référence (restaurée) → duplicate', () async {
      await addSmsTransaction('PP261130.1329.10000001');
      expect(await importCase(orangeTransfer), SmsImportResult.duplicate);
      expect(await rows(), isEmpty);
    });

    test('transaction SMS supprimée de même référence → duplicate', () async {
      final id = await addSmsTransaction('PP261130.1329.10000001');
      await TransactionRepository(db, () => now).delete(id);
      expect(await importCase(orangeTransfer), SmsImportResult.duplicate);
    });

    test('autre référence → imported', () async {
      await addSmsTransaction('PP261130.1329.99999999');
      expect(await importCase(orangeTransfer), SmsImportResult.imported);
    });
  });

  group('décisions', () {
    late String id;

    setUp(() async {
      await importCase(orangeTransfer);
      id = (await rows()).single.id;
    });

    test('markAccepted : statut, transaction, date, texte effacé', () async {
      now = DateTime.utc(2026, 12, 1, 9);
      await repository.markAccepted(id, transactionId: _transactionId);
      final row = (await rows()).single;
      expect(row.status, SmsImportStatus.accepted);
      expect(row.transactionId, _transactionId);
      expect(row.decidedAt, now);
      expect(row.rawBody, isNull);
      expect(row.amountMinor, 5000);
    });

    test(
      'markIgnored : statut, date, texte effacé, pas de transaction',
      () async {
        await repository.markIgnored(id);
        final row = (await rows()).single;
        expect(row.status, SmsImportStatus.ignored);
        expect(row.transactionId, isNull);
        expect(row.decidedAt, now);
        expect(row.rawBody, isNull);
      },
    );

    test('une proposition déjà décidée ou inconnue → StateError', () async {
      await repository.markIgnored(id);
      expect(() => repository.markIgnored(id), throwsStateError);
      expect(
        () => repository.markAccepted(id, transactionId: _transactionId),
        throwsStateError,
      );
      expect(() => repository.markIgnored('inconnu'), throwsStateError);
      expect((await rows()).single.status, SmsImportStatus.ignored);
    });

    test('identifiant de transaction invalide → ArgumentError', () async {
      expect(
        () => repository.markAccepted(id, transactionId: 'court'),
        throwsArgumentError,
      );
      expect((await rows()).single.status, SmsImportStatus.pending);
    });
  });

  group('lecture', () {
    test('watchPending : du plus récent au plus ancien', () async {
      for (final c in recognised) {
        await importCase(c);
      }
      final pending = await repository.watchPending().first;
      final dates = pending.map((p) => p.detected.occurredAt).toList();
      final sorted = [...dates]..sort((a, b) => b.compareTo(a));
      expect(dates, sorted);
    });

    test('watchPendingCount suit les imports et les décisions', () async {
      final counts = <int>[];
      final subscription = repository.watchPendingCount().listen(counts.add);
      addTearDown(subscription.cancel);

      await pumpEventQueue();
      await importCase(orangeTransfer);
      await pumpEventQueue();
      await importCase(moov.cases.first);
      await pumpEventQueue();
      await repository.markIgnored((await rows()).first.id);
      await pumpEventQueue();

      expect(counts, [0, 1, 2, 1]);
    });
  });

  group('contraintes SQL', () {
    SmsImportsCompanion row({
      String id = '00000000-0000-4000-8000-000000000001',
      int amount = 5000,
      int fees = 0,
      String key = 'orangeMoney|ref|X',
    }) => SmsImportsCompanion.insert(
      id: id,
      mobileOperator: MobileMoneyOperator.orangeMoney,
      country: 'BF',
      kind: MobileMoneyKind.transferSent,
      direction: MobileMoneyDirection.outgoing,
      amountMinor: amount,
      feesMinor: fees,
      currency: 'XOF',
      dedupKey: key,
      occurredAt: now,
      receivedAt: now,
      sender: 'OrangeMoney',
      parserVersion: 1,
      status: SmsImportStatus.pending,
      createdAt: now,
    );

    test('montant > 0 et frais ≥ 0', () async {
      expect(
        () => db.into(db.smsImports).insert(row(amount: 0)),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.into(db.smsImports).insert(row(fees: -1)),
        throwsA(isA<SqliteException>()),
      );
      await db.into(db.smsImports).insert(row(fees: 0));
    });

    test('dedup_key unique', () async {
      await db.into(db.smsImports).insert(row());
      expect(
        () => db
            .into(db.smsImports)
            .insert(row(id: '00000000-0000-4000-8000-000000000002')),
        throwsA(isA<SqliteException>()),
      );
    });
  });
}
