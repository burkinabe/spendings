import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/data/snapshot/snapshot.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../helpers.dart';

String _id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
final _t = DateTime.utc(2026, 12, 3, 10);
final _now = DateTime.utc(2026, 12, 4, 8, 15);

void main() {
  late AppDatabase db;
  late SnapshotExporter exporter;

  setUp(() {
    db = memoryDatabase();
    addTearDown(db.close);
    exporter = SnapshotExporter(db, now: () => _now.toLocal());
  });

  Future<void> insertData({bool deletedPerson = false}) async {
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: _id(1),
            type: CategoryType.expense,
            icon: 'x',
            color: 1,
            sortOrder: 0,
            updatedAt: _t,
            deviceId: 'd1',
          ),
        );
    await db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: _id(1),
            name: 'Awa',
            updatedAt: _t,
            deviceId: 'd1',
          ),
        );
    await db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: _id(2),
            name: 'Supprimé',
            updatedAt: _t,
            deletedAt: Value(deletedPerson ? _t : null),
            deviceId: 'd1',
          ),
        );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: _id(1),
            type: TransactionType.expense,
            amountMinor: 500,
            currency: 'XOF',
            date: LocalDate(2026, 12, 3),
            categoryId: _id(1),
            updatedAt: _t,
            deviceId: 'd1',
          ),
        );
    await db
        .into(db.debts)
        .insert(
          DebtsCompanion.insert(
            id: _id(1),
            direction: DebtDirection.iOwe,
            personId: _id(1),
            amountMinor: 1000,
            currency: 'XOF',
            date: LocalDate(2026, 12, 1),
            updatedAt: _t,
            deviceId: 'd1',
          ),
        );
    await db
        .into(db.repayments)
        .insert(
          RepaymentsCompanion.insert(
            id: _id(1),
            debtId: _id(1),
            amountMinor: 200,
            currency: 'XOF',
            date: LocalDate(2026, 12, 2),
            updatedAt: _t,
            deviceId: 'd1',
          ),
        );
  }

  test(
    'contient les cinq tables, avec l\'appareil et la date en UTC',
    () async {
      await insertData();

      final snapshot = await exporter.export();

      expect(snapshot.categories.map((r) => r.id), contains(_id(1)));
      expect(snapshot.people, hasLength(2));
      expect(snapshot.transactions.single.amountMinor, 500);
      expect(snapshot.debts.single.amountMinor, 1000);
      expect(snapshot.repayments.single.amountMinor, 200);
      expect(snapshot.deviceId, await db.deviceId());
      expect(snapshot.exportedAt, _now);
      expect(snapshot.exportedAt.isUtc, isTrue);
    },
  );

  test('les lignes supprimées (tombstones) sont incluses', () async {
    await insertData(deletedPerson: true);

    final snapshot = await exporter.export();

    final deleted = snapshot.people.singleWhere((p) => p.id == _id(2));
    expect(deleted.deletedAt, _t);
    expect(Snapshot.fromBytes(snapshot.toBytes()), snapshot);
  });

  test('sms_imports et app_meta ne sont jamais exportés', () async {
    await insertData();
    await db
        .into(db.smsImports)
        .insert(
          SmsImportsCompanion.insert(
            id: _id(9),
            mobileOperator: MobileMoneyOperator.orangeMoney,
            country: 'BF',
            kind: MobileMoneyKind.transferSent,
            direction: MobileMoneyDirection.outgoing,
            amountMinor: 100,
            feesMinor: 0,
            currency: 'XOF',
            dedupKey: 'k',
            occurredAt: _t,
            receivedAt: _t,
            sender: 'OrangeMoney',
            rawBody: const Value('TEXTE-SMS-SECRET'),
            parserVersion: 1,
            status: SmsImportStatus.pending,
            createdAt: _t,
          ),
        );
    await db.writeMeta('reglage_local', 'VALEUR-LOCALE-SECRETE');

    final text = utf8.decode((await exporter.export()).toBytes());

    expect(text, isNot(contains('TEXTE-SMS-SECRET')));
    expect(text, isNot(contains('VALEUR-LOCALE-SECRETE')));
    expect(text, isNot(contains('sms_imports')));
    expect(text, isNot(contains('reglage_local')));
  });

  test('deux exports sans changement donnent les mêmes octets', () async {
    await insertData();

    final a = await exporter.export();
    final b = await exporter.export();

    expect(a.toBytes(), b.toBytes());
  });

  test('base vide : snapshot valide', () async {
    final snapshot = await exporter.export();

    expect(snapshot.people, isEmpty);
    expect(snapshot.transactions, isEmpty);
    expect(Snapshot.fromBytes(snapshot.toBytes()), snapshot);
  });

  test('une écriture concurrente ne coupe pas l\'export en deux', () async {
    await insertData();

    final export = exporter.export();
    // Écriture lancée pendant l'export : elle passe avant ou après, jamais
    // au milieu (une seule transaction).
    final write = db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: _id(3),
            name: 'Nouvelle',
            updatedAt: _t,
            deviceId: 'd1',
          ),
        );
    final snapshot = await export;
    await write;

    expect(snapshot.people.length, anyOf(2, 3));
    expect(snapshot.people.where((p) => p.id == _id(3)).length, lessThan(2));
  });

  test('le provider utilise la base et l\'horloge', () async {
    await insertData();
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => _now),
      ],
    );
    addTearDown(container.dispose);

    final snapshot = await container.read(snapshotExporterProvider).export();

    expect(snapshot.exportedAt, _now);
    expect(snapshot.people, hasLength(2));
  });

  test('le snapshot n\'est écrit dans aucun journal (D6)', () {
    // Le code de l'export ne doit pas appeler print/debugPrint/log.
    for (final file in [
      'lib/data/snapshot/snapshot.dart',
      'lib/data/snapshot/snapshot_json.dart',
      'lib/data/snapshot/snapshot_exporter.dart',
      'lib/data/snapshot/snapshot_exception.dart',
    ]) {
      final source = File(file).readAsStringSync();
      expect(
        RegExp(r'\b(print|debugPrint|log)\(').hasMatch(source),
        isFalse,
        reason: file,
      );
    }
  });
}
