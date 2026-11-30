import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  test('le schéma est en version 9 et crée ses tables', () async {
    expect(db.schemaVersion, 9);

    final tables = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .map((row) => row.read<String>('name'))
        .get();
    expect(
      tables,
      containsAll([
        'app_meta',
        'categories',
        'transactions',
        'people',
        'debts',
        'repayments',
        'sms_imports',
      ]),
    );
  });

  test('les clés étrangères sont activées à l\'ouverture', () async {
    final row = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(row.read<int>('foreign_keys'), 1);
  });

  group('app_meta', () {
    test('readMeta renvoie null pour une clé absente', () async {
      expect(await db.readMeta('inconnue'), isNull);
    });

    test('writeMeta insère puis remplace la valeur', () async {
      await db.writeMeta('last_sync', 'a');
      await db.writeMeta('last_sync', 'b');

      expect(await db.readMeta('last_sync'), 'b');
      expect(await db.select(db.appMeta).get(), hasLength(1));
    });
  });

  group('deviceId', () {
    test('est un UUID v4 stable entre les appels', () async {
      final first = await db.deviceId();
      final second = await db.deviceId();

      expect(
        first,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
            r'[0-9a-f]{12}$',
          ),
        ),
      );
      expect(second, first);
    });

    test('appels simultanés : un seul identifiant créé', () async {
      final ids = await Future.wait([db.deviceId(), db.deviceId()]);

      expect(ids.toSet(), hasLength(1));
      expect(await db.select(db.appMeta).get(), hasLength(1));
    });

    test('diffère d\'une base à l\'autre', () async {
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);

      expect(await other.deviceId(), isNot(await db.deviceId()));
    });
  });
}
