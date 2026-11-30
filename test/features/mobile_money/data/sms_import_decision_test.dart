import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/mobile_money/data/sms_import_repository.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../../helpers.dart';
import '../fixture_cases.dart';

String categoryId(String key) => defaultCategoryId(key);

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );
  final moov = FixtureFile.load(
    moovFixturesPath,
    MobileMoneyOperator.moovMoney,
  );
  FixtureCase orangeCase(String id) =>
      orange.cases.firstWhere((c) => c.id == id);
  FixtureCase moovCase(String id) => moov.cases.firstWhere((c) => c.id == id);

  late AppDatabase db;
  late SmsImportRepository repository;
  late TransactionRepository transactions;
  late CategoryRepository categories;
  final now = DateTime.utc(2026, 11, 30, 21);

  setUp(() {
    db = memoryDatabase();
    repository = SmsImportRepository(db, () => now);
    transactions = TransactionRepository(db, () => now);
    categories = CategoryRepository(db, () => now);
  });

  tearDown(() => db.close());

  /// Importe [body] (de [sender]) et renvoie la proposition en attente.
  Future<SmsImport> importBody(
    String sender,
    String body, {
    DateTime? receivedAt,
  }) async {
    final result = await repository.importSms(
      sender: sender,
      body: body,
      receivedAt: receivedAt ?? now,
    );
    expect(result, SmsImportResult.imported);
    final pending = await repository.watchPending().first;
    return pending.firstWhere((p) => p.rawBody == body);
  }

  Future<SmsImport> importCase(FixtureCase c) =>
      importBody(c.sender, c.body, receivedAt: c.receivedAt);

  Future<SmsImportRow> row(String id) =>
      (db.select(db.smsImports)..where((t) => t.id.equals(id))).getSingle();

  LocalDate dayOf(SmsImport sms) =>
      LocalDate.fromDateTime(sms.detected.occurredAt.toLocal());

  group('catégorie suggérée par nature', () {
    final cases = {
      ('orange', 'transfer_sent_zero_fees'): otherExpenseKey,
      ('orange', 'transfer_received'): 'other_income',
      ('orange', 'merchant_payment'): 'shopping',
      ('orange', 'internet_bundle_self'): 'phone_internet',
      ('orange', 'airtime_other_number_2023_format'): 'phone_internet',
      ('moov', 'bill_payment_sonabel'): 'utilities',
      ('moov', 'data_bundle'): 'phone_internet',
      ('moov', 'transfer_received'): 'other_income',
    };
    for (final MapEntry(key: (file, id), value: key) in cases.entries) {
      test('$file $id → $key', () async {
        final sms = await importCase(
          file == 'orange' ? orangeCase(id) : moovCase(id),
        );
        expect((await repository.suggestCategory(sms))?.key, key);
      });
    }

    test('dépôt et retrait : aucune catégorie', () async {
      for (final id in ['cash_in_agent', 'cash_out_agent']) {
        final sms = await importCase(orangeCase(id));
        expect(await repository.suggestCategory(sms), isNull, reason: id);
      }
    });

    test('catégorie archivée → « Autres », puis première active', () async {
      final sms = await importCase(orangeCase('merchant_payment'));
      await categories.archive(categoryId('shopping'));
      expect((await repository.suggestCategory(sms))?.key, otherExpenseKey);
      await categories.archive(categoryId(otherExpenseKey));
      expect((await repository.suggestCategory(sms))?.key, 'food');
    });

    test('aucune catégorie active du type → null', () async {
      final sms = await importCase(orangeCase('transfer_received'));
      for (final c in await categories.watchByType(CategoryType.income).first) {
        await categories.archive(c.id);
      }
      expect(await repository.suggestCategory(sms), isNull);
    });
  });

  group('catégorie apprise par contrepartie', () {
    String transferTo(String name, String reference) =>
        'Cher client, vous avez transfere 2,000.00 FCFA, Frais: 0.0 FCFA, '
        'Taxe:  FCFA au numero 70000001,$name. Votre solde est de 1 FCFA. '
        'ID Trans: $reference.';

    test('reprend la catégorie de la dernière validation', () async {
      final first = await importBody(
        'OrangeMoney',
        transferTo('ISSOUFOU', 'PP261130.1329.20000001'),
      );
      await repository.accept(first.id, categoryId: categoryId('food'));

      final second = await importBody(
        'OrangeMoney',
        transferTo('  issoufou ', 'PP261130.1400.20000002'),
      );
      expect((await repository.suggestCategory(second))?.key, 'food');
    });

    test('pas pour un autre opérateur ni un autre sens', () async {
      final first = await importBody(
        'OrangeMoney',
        transferTo('AWA KABORE', 'PP261130.1329.20000003'),
      );
      await repository.accept(first.id, categoryId: categoryId('food'));
      // Moov : même nom, autre opérateur.
      final moovReceived = await importCase(moovCase('transfer_received'));
      expect(moovReceived.detected.counterparty, 'AWA KABORE');
      expect(
        (await repository.suggestCategory(moovReceived))?.key,
        'other_income',
      );
    });

    test('transaction supprimée ou catégorie archivée → par nature', () async {
      final first = await importBody(
        'OrangeMoney',
        transferTo('ISSOUFOU', 'PP261130.1329.20000004'),
      );
      final created = await repository.accept(
        first.id,
        categoryId: categoryId('food'),
      );
      final second = await importBody(
        'OrangeMoney',
        transferTo('ISSOUFOU', 'PP261130.1400.20000005'),
      );

      await categories.archive(categoryId('food'));
      expect((await repository.suggestCategory(second))?.key, otherExpenseKey);
      await categories.restore(categoryId('food'));
      expect((await repository.suggestCategory(second))?.key, 'food');

      await transactions.delete(created.single);
      expect((await repository.suggestCategory(second))?.key, otherExpenseKey);
    });
  });

  group('valider', () {
    test('envoi → dépense, catégorie suggérée, sans frais', () async {
      final sms = await importCase(orangeCase('transfer_sent_zero_fees'));
      final created = await repository.accept(sms.id);
      expect(created, hasLength(1));

      final transaction = (await transactions.findById(created.single))!;
      expect(transaction.type, TransactionType.expense);
      expect(transaction.amount, sms.detected.amount);
      expect(transaction.date, dayOf(sms));
      expect(transaction.categoryId, categoryId(otherExpenseKey));
      expect(transaction.note, 'ISSOUFOU');
      expect(transaction.source, TransactionSource.sms);
      expect(transaction.externalRef, 'PP261130.1329.10000001');

      final stored = await row(sms.id);
      expect(stored.status, SmsImportStatus.accepted);
      expect(stored.transactionId, created.single);
      expect(stored.rawBody, isNull);
      expect(stored.decidedAt, now);
    });

    test('réception → revenu', () async {
      final sms = await importCase(orangeCase('transfer_received'));
      final created = await repository.accept(sms.id);
      final transaction = (await transactions.findById(created.single))!;
      expect(transaction.type, TransactionType.income);
      expect(transaction.categoryId, categoryId('other_income'));
      expect(transaction.note, 'AWA KABORE');
    });

    test('catégorie choisie', () async {
      final sms = await importCase(orangeCase('merchant_payment'));
      final created = await repository.accept(
        sms.id,
        categoryId: categoryId('food'),
      );
      expect(
        (await transactions.findById(created.single))!.categoryId,
        categoryId('food'),
      );
    });

    test('frais → dépense séparée dans « Frais Mobile Money »', () async {
      final sms = await importCase(moovCase('bill_payment_sonabel'));
      final created = await repository.accept(sms.id);
      expect(created, hasLength(2));
      final main = (await transactions.findById(created[0]))!;
      final fees = (await transactions.findById(created[1]))!;
      expect(main.amount.minorUnits, 10000);
      expect(main.categoryId, categoryId('utilities'));
      expect(fees.type, TransactionType.expense);
      expect(fees.amount.minorUnits, 150);
      expect(fees.categoryId, categoryId(mobileMoneyFeesKey));
      expect(fees.date, main.date);
      expect(fees.source, TransactionSource.sms);
      expect(fees.externalRef, 'DID0000005');
      expect((await row(sms.id)).transactionId, main.id);
    });

    test('frais : repli si « Frais Mobile Money » est archivée', () async {
      await categories.archive(categoryId(mobileMoneyFeesKey));
      final sms = await importCase(moovCase('bill_payment_sonabel'));
      final created = await repository.accept(sms.id);
      expect(
        (await transactions.findById(created[1]))!.categoryId,
        categoryId(otherExpenseKey),
      );
    });

    test('dépôt ou retrait sans frais : rien créé, acceptée', () async {
      for (final id in ['cash_in_agent', 'cash_out_agent']) {
        final sms = await importCase(orangeCase(id));
        expect(await repository.accept(sms.id), isEmpty, reason: id);
        final stored = await row(sms.id);
        expect(stored.status, SmsImportStatus.accepted);
        expect(stored.transactionId, isNull);
      }
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('dépôt avec frais : seuls les frais sont créés', () async {
      final body = orangeCase('cash_in_agent').body
          .replaceFirst('Frais:  FCFA', 'Frais: 50.0 FCFA');
      final sms = await importBody('OrangeMoney', body);
      final created = await repository.accept(sms.id);
      final fees = (await transactions.findById(created.single))!;
      expect(fees.type, TransactionType.expense);
      expect(fees.amount.minorUnits, 50);
      expect(fees.categoryId, categoryId(mobileMoneyFeesKey));
      expect((await row(sms.id)).transactionId, fees.id);
    });

    test('catégorie d\'un autre type ou archivée → ArgumentError', () async {
      final sms = await importCase(orangeCase('transfer_sent_zero_fees'));
      expect(
        () => repository.accept(sms.id, categoryId: categoryId('salary')),
        throwsArgumentError,
      );
      await categories.archive(categoryId('food'));
      expect(
        () => repository.accept(sms.id, categoryId: categoryId('food')),
        throwsArgumentError,
      );
      expect((await row(sms.id)).status, SmsImportStatus.pending);
    });

    test('aucune catégorie de dépense active → exception, rien créé', () async {
      final sms = await importCase(orangeCase('transfer_sent_zero_fees'));
      for (final c
          in await categories.watchByType(CategoryType.expense).first) {
        await categories.archive(c.id);
      }
      await expectLater(
        repository.accept(sms.id),
        throwsA(isA<NoActiveCategoryException>()),
      );
      expect(await db.select(db.transactions).get(), isEmpty);
      expect((await row(sms.id)).status, SmsImportStatus.pending);
    });

    test('atomicité : frais impossibles → revenu annulé aussi', () async {
      final body = orangeCase('transfer_received').body
          .replaceFirst('Frais:  FCFA', 'Frais: 100.0 FCFA');
      final sms = await importBody('OrangeMoney', body);
      for (final c
          in await categories.watchByType(CategoryType.expense).first) {
        await categories.archive(c.id);
      }
      await expectLater(
        repository.accept(sms.id),
        throwsA(isA<NoActiveCategoryException>()),
      );
      expect(await db.select(db.transactions).get(), isEmpty);
      final stored = await row(sms.id);
      expect(stored.status, SmsImportStatus.pending);
      expect(stored.rawBody, body);
    });

    test('proposition déjà décidée ou inconnue → StateError', () async {
      final sms = await importCase(orangeCase('transfer_sent_zero_fees'));
      await repository.markIgnored(sms.id);
      expect(() => repository.accept(sms.id), throwsStateError);
      expect(() => repository.accept('inconnu'), throwsStateError);
      expect(await db.select(db.transactions).get(), isEmpty);
    });
  });

  group('annuler', () {
    test('après validation : transactions supprimées, en attente', () async {
      final sms = await importCase(moovCase('bill_payment_sonabel'));
      final created = await repository.accept(sms.id);
      await repository.undoDecision(sms.id, transactionIds: created);

      for (final id in created) {
        expect(await transactions.findById(id), isNull);
      }
      final stored = await row(sms.id);
      expect(stored.status, SmsImportStatus.pending);
      expect(stored.transactionId, isNull);
      expect(stored.decidedAt, isNull);
      expect(stored.rawBody, isNull);
      expect(await repository.watchPendingCount().first, 1);

      // Peut être validée de nouveau.
      expect(await repository.accept(sms.id), hasLength(2));
    });

    test('après refus : en attente', () async {
      final sms = await importCase(orangeCase('transfer_sent_zero_fees'));
      await repository.markIgnored(sms.id);
      await repository.undoDecision(sms.id);
      expect((await row(sms.id)).status, SmsImportStatus.pending);
    });

    test('proposition en attente ou inconnue → StateError', () async {
      final sms = await importCase(orangeCase('transfer_sent_zero_fees'));
      expect(() => repository.undoDecision(sms.id), throwsStateError);
      expect(() => repository.undoDecision('inconnu'), throwsStateError);
    });
  });
}
