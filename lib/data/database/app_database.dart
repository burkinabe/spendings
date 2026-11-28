import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import 'tables/app_meta.dart';

part 'app_database.g.dart';

/// Base SQLite locale : source de vérité de l'interface (local-first).
///
/// Pour changer le schéma : modifier les tables, incrémenter [schemaVersion],
/// lancer `dart run drift_dev make-migrations`, puis écrire l'étape dans
/// [migration] (voir `docs/database.md`).
@DriftDatabase(tables: [AppMeta])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Base stockée dans le dossier de données de l'application.
  factory AppDatabase.open() => AppDatabase(driftDatabase(name: fileName));

  static const fileName = 'spendings';

  static const _deviceIdKey = 'device_id';

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    // Aucune migration pour l'instant : la v1 est le premier schéma.
    // Les étapes futures iront ici via `stepByStep` (database.steps.dart).
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Lit une valeur locale, ou `null` si absente.
  Future<String?> readMeta(String key) async {
    final entry = await (select(
      appMeta,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return entry?.value;
  }

  Future<void> writeMeta(String key, String value) => into(appMeta)
      .insertOnConflictUpdate(AppMetaCompanion.insert(key: key, value: value));

  /// Identifiant stable de cet appareil, créé au premier appel.
  ///
  /// Sert à remplir la colonne `deviceId` de chaque modification.
  Future<String> deviceId() => transaction(() async {
    final existing = await readMeta(_deviceIdKey);
    if (existing != null) return existing;
    final created = const Uuid().v4();
    await writeMeta(_deviceIdKey, created);
    return created;
  });
}
