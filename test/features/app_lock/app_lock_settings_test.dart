import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/snapshot/snapshot_exporter.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('désactivé par défaut', () async {
    expect(await settings.appLockEnabled(), isFalse);
    expect(await settings.watchAppLockEnabled().first, isFalse);
  });

  test('activer puis désactiver, en direct', () async {
    final values = <bool>[];
    final sub = settings.watchAppLockEnabled().listen(values.add);
    await pumpEventQueue();

    await settings.setAppLockEnabled(true);
    await pumpEventQueue();
    expect(await settings.appLockEnabled(), isTrue);

    await settings.setAppLockEnabled(false);
    await pumpEventQueue();
    expect(await settings.appLockEnabled(), isFalse);

    expect(values, [false, true, false]);
    await sub.cancel();
  });

  test('valeur illisible : désactivé', () async {
    await db.writeMeta(SettingsRepository.appLockEnabledKey, 'peut-être');
    expect(await settings.appLockEnabled(), isFalse);
  });

  test('le réglage n’apparaît pas dans le snapshot (D1)', () async {
    await settings.setAppLockEnabled(true);
    final snapshot = await SnapshotExporter(db).export();
    final json = utf8.decode(snapshot.toBytes());
    expect(json, isNot(contains('app_lock')));
  });
}
