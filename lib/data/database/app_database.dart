import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/local_date.dart';
import '../../features/categories/data/default_categories.dart';
import '../../features/categories/domain/category.dart';
import '../../features/debts/domain/debt.dart';
import '../../features/mobile_money/domain/parsed_mobile_money_sms.dart';
import '../../features/mobile_money/domain/sms_import.dart';
import '../../features/transactions/domain/transaction.dart';
import 'app_database.steps.dart';
import 'tables/app_meta.dart';
import 'tables/categories.dart';
import 'tables/debts.dart';
import 'tables/people.dart';
import 'tables/repayments.dart';
import 'tables/sms_imports.dart';
import 'tables/transactions.dart';

part 'app_database.g.dart';

/// Base SQLite locale : source de vérité de l'interface (local-first).
///
/// Pour changer le schéma : modifier les tables, incrémenter [schemaVersion],
/// lancer `dart run drift_dev make-migrations`, puis écrire l'étape dans
/// [migration] (voir `docs/database.md`).
@DriftDatabase(
  tables: [
    AppMeta,
    Categories,
    Transactions,
    People,
    Debts,
    Repayments,
    SmsImports,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Base stockée dans le dossier de données de l'application.
  factory AppDatabase.open() => AppDatabase(driftDatabase(name: fileName));

  static const fileName = 'spendings';

  static const _deviceIdKey = 'device_id';

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        await m.createTable(schema.categories);
      },
      from2To3: (m, schema) async {
        await m.createTable(schema.transactions);
        await m.createIndex(schema.transactionsDeletedAtDate);
      },
      from3To4: (m, schema) async {
        await m.addColumn(schema.categories, schema.categories.archivedAt);
      },
      from4To5: (m, schema) async {
        await m.createTable(schema.people);
      },
      from5To6: (m, schema) async {
        await m.createTable(schema.debts);
        await m.createIndex(schema.debtsDeletedAtDate);
      },
      from6To7: (m, schema) async {
        await m.createTable(schema.repayments);
        await m.createIndex(schema.repaymentsDebtIdDeletedAt);
      },
      from7To8: (m, schema) async {
        // Index de la référence opérateur (D5 de la phase 4.1). La
        // catégorie « Frais Mobile Money » est ajoutée par
        // seedDefaultCategories, comme toute nouvelle catégorie par défaut.
        await m.createIndex(schema.transactionsExternalRef);
      },
      from8To9: (m, schema) async {
        // Table locale des SMS Mobile Money détectés (phase 4.4). L'index
        // unique de dedup_key fait partie de la table.
        await m.createTable(schema.smsImports);
        await m.createIndex(schema.smsImportsStatusOccurredAt);
      },
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      // Après toute migration, donc toujours sur le schéma courant : ajoute
      // les catégories par défaut manquantes (base neuve, mise à jour, ou
      // nouvelle catégorie par défaut dans une version future).
      await seedDefaultCategories();
    },
  );

  /// Insère les catégories par défaut absentes, sans rien modifier d'autre.
  ///
  /// `INSERT OR IGNORE` sur l'id (déterministe) : idempotent, ne remplace
  /// jamais une catégorie renommée et ne recrée jamais une catégorie
  /// supprimée par l'utilisateur (sa ligne *tombstone* existe toujours).
  Future<void> seedDefaultCategories() => batch((batch) {
    batch.insertAll(categories, [
      for (final category in defaultCategories)
        CategoriesCompanion.insert(
          id: category.id,
          key: Value(category.key),
          type: category.type,
          icon: category.icon,
          color: category.color,
          sortOrder: category.sortOrder,
          updatedAt: seedUpdatedAt,
          deviceId: seedDeviceId,
        ),
    ], mode: InsertMode.insertOrIgnore);
  });

  /// Lit une valeur locale, ou `null` si absente.
  Future<String?> readMeta(String key) async {
    final entry = await (select(
      appMeta,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return entry?.value;
  }

  /// Valeur locale [key] en direct (`null` si absente).
  Stream<String?> watchMeta(String key) =>
      (select(appMeta)..where((t) => t.key.equals(key)))
          .watchSingleOrNull()
          .map((entry) => entry?.value);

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
