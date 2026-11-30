// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart' hide isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;
import 'generated/schema_v6.dart' as v6;
import 'generated/schema_v7.dart' as v7;
import 'generated/schema_v8.dart' as v8;
import 'generated/schema_v9.dart' as v9;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  test(
    'v1 → v2 conserve app_meta et ajoute les catégories par défaut',
    () async {
      const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
      final oldAppMetaData = [
        const v1.AppMetaData(key: 'device_id', value: deviceId),
      ];
      final expectedNewAppMetaData = [
        const v2.AppMetaData(key: 'device_id', value: deviceId),
      ];

      await verifier.testWithDataIntegrity(
        oldVersion: 1,
        newVersion: 2,
        createOld: v1.DatabaseAtV1.new,
        createNew: v2.DatabaseAtV2.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insertAll(oldDb.appMeta, oldAppMetaData);
        },
        validateItems: (newDb) async {
          expect(
            await newDb.select(newDb.appMeta).get(),
            expectedNewAppMetaData,
          );
          expect(
            await newDb.select(newDb.categories).get(),
            hasLength(defaultCategories.length),
          );
        },
      );
    },
  );

  test('v2 → v3 conserve catégories et app_meta, crée transactions', () async {
    const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
    final food = defaultCategories.first;
    final renamedAt = DateTime.utc(2026, 11, 20);

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.appMeta,
          const v2.AppMetaData(key: 'device_id', value: deviceId),
        );
        batch.insert(
          oldDb.categories,
          v2.CategoriesCompanion.insert(
            id: food.id,
            updatedAt: renamedAt.toIso8601String(),
            deviceId: deviceId,
            key: Value(food.key),
            name: const Value('Courses'),
            type: food.type.name,
            icon: food.icon,
            color: food.color,
            sortOrder: food.sortOrder,
          ),
        );
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.appMeta).get(), [
          const v3.AppMetaData(key: 'device_id', value: deviceId),
        ]);
        final categories = await newDb.select(newDb.categories).get();
        expect(categories, hasLength(defaultCategories.length));
        final renamed = categories.singleWhere((c) => c.id == food.id);
        expect(renamed.name, 'Courses');
        expect(renamed.deviceId, deviceId);
        expect(await newDb.select(newDb.transactions).get(), isEmpty);
      },
    );
  });

  test(
    'v3 → v4 conserve catégories et transactions, ajoute archived_at',
    () async {
      const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
      const transactionId = '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d';
      final food = defaultCategories.first;
      final renamedAt = DateTime.utc(2026, 11, 20).toIso8601String();

      await verifier.testWithDataIntegrity(
        oldVersion: 3,
        newVersion: 4,
        createOld: v3.DatabaseAtV3.new,
        createNew: v4.DatabaseAtV4.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.categories,
            v3.CategoriesCompanion.insert(
              id: food.id,
              updatedAt: renamedAt,
              deviceId: deviceId,
              key: Value(food.key),
              name: const Value('Courses'),
              type: food.type.name,
              icon: food.icon,
              color: food.color,
              sortOrder: food.sortOrder,
            ),
          );
          batch.insert(
            oldDb.transactions,
            v3.TransactionsCompanion.insert(
              id: transactionId,
              updatedAt: renamedAt,
              deviceId: deviceId,
              type: 'expense',
              amountMinor: 1500,
              currency: 'XOF',
              date: '2026-11-20',
              categoryId: food.id,
              note: const Value('Marché'),
            ),
          );
        },
        validateItems: (newDb) async {
          final categories = await newDb.select(newDb.categories).get();
          expect(categories, hasLength(defaultCategories.length));
          expect(categories.every((c) => c.archivedAt == null), isTrue);
          final renamed = categories.singleWhere((c) => c.id == food.id);
          expect(renamed.name, 'Courses');
          expect(renamed.updatedAt, DateTime.utc(2026, 11, 20));
          final transactions = await newDb.select(newDb.transactions).get();
          expect(transactions, hasLength(1));
          expect(transactions.single.categoryId, food.id);
          expect(transactions.single.amountMinor, 1500);
          expect(transactions.single.note, 'Marché');
        },
      );
    },
  );

  test('v4 → v5 conserve catégories et transactions, crée people', () async {
    const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
    const transactionId = '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d';
    final food = defaultCategories.first;
    final at = DateTime.utc(2026, 11, 20);

    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 5,
      createOld: v4.DatabaseAtV4.new,
      createNew: v5.DatabaseAtV5.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.categories,
          v4.CategoriesCompanion.insert(
            id: food.id,
            updatedAt: at,
            deviceId: deviceId,
            key: Value(food.key),
            name: const Value('Courses'),
            type: food.type.name,
            icon: food.icon,
            color: food.color,
            sortOrder: food.sortOrder,
            archivedAt: Value(at),
          ),
        );
        batch.insert(
          oldDb.transactions,
          v4.TransactionsCompanion.insert(
            id: transactionId,
            updatedAt: at,
            deviceId: deviceId,
            type: 'expense',
            amountMinor: 1250,
            currency: 'EUR',
            date: '2026-11-20',
            categoryId: food.id,
          ),
        );
      },
      validateItems: (newDb) async {
        final categories = await newDb.select(newDb.categories).get();
        final courses = categories.singleWhere((c) => c.id == food.id);
        expect(courses.name, 'Courses');
        expect(courses.archivedAt, at);
        final transactions = await newDb.select(newDb.transactions).get();
        expect(transactions.single.amountMinor, 1250);
        expect(transactions.single.currency, 'EUR');
        expect(await newDb.select(newDb.people).get(), isEmpty);
      },
    );
  });

  test('v5 → v6 conserve transactions et personnes, crée debts', () async {
    const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
    const transactionId = '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d';
    const personId = '2b3c4d5e-6f70-4a8b-9c0d-1e2f3a4b5c6d';
    final food = defaultCategories.first;
    final at = DateTime.utc(2026, 11, 20);

    await verifier.testWithDataIntegrity(
      oldVersion: 5,
      newVersion: 6,
      createOld: v5.DatabaseAtV5.new,
      createNew: v6.DatabaseAtV6.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.transactions,
          v5.TransactionsCompanion.insert(
            id: transactionId,
            updatedAt: at,
            deviceId: deviceId,
            type: 'expense',
            amountMinor: 1500,
            currency: 'XOF',
            date: '2026-11-20',
            categoryId: food.id,
          ),
        );
        batch.insert(
          oldDb.people,
          v5.PeopleCompanion.insert(
            id: personId,
            updatedAt: at,
            deviceId: deviceId,
            name: 'Ali',
            phone: const Value('70 12 34 56'),
          ),
        );
      },
      validateItems: (newDb) async {
        final transactions = await newDb.select(newDb.transactions).get();
        expect(transactions.single.amountMinor, 1500);
        final people = await newDb.select(newDb.people).get();
        expect(people.single.name, 'Ali');
        expect(people.single.phone, '70 12 34 56');
        expect(await newDb.select(newDb.debts).get(), isEmpty);
      },
    );
  });

  test('v6 → v7 conserve dettes et personnes, crée repayments', () async {
    const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
    const personId = '2b3c4d5e-6f70-4a8b-9c0d-1e2f3a4b5c6d';
    const debtId = '3c4d5e6f-7081-4a9b-8c1d-2e3f4a5b6c7d';
    final at = DateTime.utc(2026, 11, 20);

    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.people,
          v6.PeopleCompanion.insert(
            id: personId,
            updatedAt: at,
            deviceId: deviceId,
            name: 'Ali',
          ),
        );
        batch.insert(
          oldDb.debts,
          v6.DebtsCompanion.insert(
            id: debtId,
            updatedAt: at,
            deviceId: deviceId,
            direction: 'owed_to_me',
            personId: personId,
            amountMinor: 15000,
            currency: 'XOF',
            date: '2026-11-20',
            dueDate: const Value('2026-12-20'),
          ),
        );
      },
      validateItems: (newDb) async {
        final debts = await newDb.select(newDb.debts).get();
        expect(debts.single.direction, 'owed_to_me');
        expect(debts.single.amountMinor, 15000);
        expect(debts.single.dueDate, '2026-12-20');
        expect((await newDb.select(newDb.people).get()).single.name, 'Ali');
        expect(await newDb.select(newDb.repayments).get(), isEmpty);
      },
    );
  });

  test('v7 → v8 conserve transactions et catégories, indexe la référence, '
      'ajoute « Frais Mobile Money » une fois', () async {
    const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
    const transactionId = '4d5e6f70-8192-4a0b-9c2d-3e4f5a6b7c8d';
    final food = defaultCategories.first;
    final at = DateTime.utc(2026, 11, 20);

    await verifier.testWithDataIntegrity(
      oldVersion: 7,
      newVersion: 8,
      createOld: v7.DatabaseAtV7.new,
      createNew: v8.DatabaseAtV8.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.categories,
          v7.CategoriesCompanion.insert(
            id: food.id,
            updatedAt: at,
            deviceId: deviceId,
            key: Value(food.key),
            name: const Value('Courses'),
            type: food.type.name,
            icon: food.icon,
            color: food.color,
            sortOrder: food.sortOrder,
          ),
        );
        batch.insert(
          oldDb.transactions,
          v7.TransactionsCompanion.insert(
            id: transactionId,
            updatedAt: at,
            deviceId: deviceId,
            type: 'expense',
            amountMinor: 2500,
            currency: 'XOF',
            date: '2026-11-20',
            categoryId: food.id,
            note: const Value('Marché'),
          ),
        );
      },
      validateItems: (newDb) async {
        final transaction =
            (await newDb.select(newDb.transactions).get()).single;
        expect(transaction.id, transactionId);
        expect(transaction.amountMinor, 2500);
        expect(transaction.note, 'Marché');
        expect(transaction.source, 'manual');
        expect(transaction.externalRef, isNull);

        final categories = await newDb.select(newDb.categories).get();
        expect(categories, hasLength(defaultCategories.length));
        expect(categories.singleWhere((c) => c.id == food.id).name, 'Courses');
        final fees = categories.where((c) => c.key == mobileMoneyFeesKey);
        expect(fees, hasLength(1));
        expect(fees.single.sortOrder, 15);
        expect(fees.single.type, 'expense');

        final index = await newDb
            .customSelect(
              "SELECT sql FROM sqlite_master WHERE type = 'index' "
              "AND name = 'transactions_external_ref'",
            )
            .getSingle();
        expect(index.read<String>('sql'), contains('external_ref'));
      },
    );
  });

  test('v8 → v9 conserve transactions et catégories, crée sms_imports '
      'vide avec ses index', () async {
    const deviceId = '0b1c2d3e-4f50-4a6b-8c7d-9e0f1a2b3c4d';
    const manualId = '4d5e6f70-8192-4a0b-9c2d-3e4f5a6b7c8d';
    const smsId = '5e6f7081-92a3-4b1c-8d3e-4f5a6b7c8d9e';
    final food = defaultCategories.first;
    const at = '2026-11-20T00:00:00.000Z';

    await verifier.testWithDataIntegrity(
      oldVersion: 8,
      newVersion: 9,
      createOld: v8.DatabaseAtV8.new,
      createNew: v9.DatabaseAtV9.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.categories,
          v8.CategoriesCompanion.insert(
            id: food.id,
            updatedAt: at,
            deviceId: deviceId,
            key: Value(food.key),
            name: const Value('Courses'),
            type: food.type.name,
            icon: food.icon,
            color: food.color,
            sortOrder: food.sortOrder,
          ),
        );
        batch.insertAll(oldDb.transactions, [
          v8.TransactionsCompanion.insert(
            id: manualId,
            updatedAt: at,
            deviceId: deviceId,
            type: 'expense',
            amountMinor: 2500,
            currency: 'XOF',
            date: '2026-11-20',
            categoryId: food.id,
            note: const Value('Marché'),
          ),
          v8.TransactionsCompanion.insert(
            id: smsId,
            updatedAt: at,
            deviceId: deviceId,
            type: 'expense',
            amountMinor: 5000,
            currency: 'XOF',
            date: '2026-11-20',
            categoryId: food.id,
            source: const Value('sms'),
            externalRef: const Value('PP261130.1329.10000001'),
          ),
        ]);
      },
      validateItems: (newDb) async {
        final transactions = await newDb.select(newDb.transactions).get();
        expect(
          transactions.map((t) => t.id),
          unorderedEquals([manualId, smsId]),
        );
        final sms = transactions.singleWhere((t) => t.id == smsId);
        expect(sms.source, 'sms');
        expect(sms.externalRef, 'PP261130.1329.10000001');

        final categories = await newDb.select(newDb.categories).get();
        expect(categories, hasLength(defaultCategories.length));
        expect(categories.singleWhere((c) => c.id == food.id).name, 'Courses');

        expect(await newDb.select(newDb.smsImports).get(), isEmpty);

        final indexes = await newDb
            .customSelect(
              "SELECT name, sql FROM sqlite_master WHERE type = 'index' "
              "AND tbl_name = 'sms_imports'",
            )
            .get();
        final names = indexes.map((r) => r.read<String>('name')).toList();
        expect(names, contains('sms_imports_status_occurred_at'));
        // L'index unique de dedup_key est créé par la contrainte UNIQUE.
        expect(
          names.any((n) => n.startsWith('sqlite_autoindex_sms_imports')),
          isTrue,
        );
      },
    );
  });
}
