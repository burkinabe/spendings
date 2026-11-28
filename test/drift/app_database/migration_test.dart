// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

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
}
