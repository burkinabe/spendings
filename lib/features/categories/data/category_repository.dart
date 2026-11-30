import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../domain/category.dart';
import 'default_categories.dart';

/// Accès aux catégories stockées dans la base locale.
class CategoryRepository {
  CategoryRepository(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Catégories **actives** (ni archivées ni supprimées) d'un type, triées
  /// par ordre puis nom : celles proposées à la saisie et dans les filtres.
  ///
  /// Le flux émet de nouveau à chaque modification de la table.
  Stream<List<Category>> watchByType(CategoryType type) =>
      _activeByType(type).watch().map((rows) => rows.map(toDomain).toList());

  /// Catégories actives d'un type, lues une fois (même ordre que
  /// [watchByType]).
  ///
  /// Lecture simple plutôt que `watchByType(type).first` : le premier
  /// événement d'un flux Drift n'arrive jamais sous l'horloge simulée des
  /// tests de widgets.
  Future<List<Category>> activeByType(CategoryType type) async =>
      (await _activeByType(type).get()).map(toDomain).toList();

  SimpleSelectStatement<$CategoriesTable, CategoryRow> _activeByType(
    CategoryType type,
  ) => _db.select(_db.categories)
    ..where(
      (t) =>
          t.type.equalsValue(type) &
          t.deletedAt.isNull() &
          t.archivedAt.isNull(),
    )
    ..orderBy([
      (t) => OrderingTerm.asc(t.sortOrder),
      (t) => OrderingTerm.asc(t.name),
    ]);

  /// Catégories archivées (non supprimées) : dépenses puis revenus, chacune
  /// dans l'ordre.
  Stream<List<Category>> watchArchived() {
    final query = _db.select(_db.categories)
      ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNotNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.type),
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    return query.watch().map((rows) => rows.map(toDomain).toList());
  }

  /// La catégorie non supprimée [id], archivée ou non ; `null` sinon.
  Future<Category?> findById(String id) async {
    final row = await (_db.select(
      _db.categories,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
    return row == null ? null : toDomain(row);
  }

  /// Catégorie des frais Mobile Money (D3 de la phase 4.1) : « Frais Mobile
  /// Money » si elle est active, sinon « Autres dépenses », sinon la
  /// première catégorie de dépense active ; `null` s'il n'y en a aucune.
  Future<Category?> mobileMoneyFeesCategory() async {
    final active = await activeByType(CategoryType.expense);
    for (final id in [
      defaultCategoryId(mobileMoneyFeesKey),
      defaultCategoryId(otherExpenseKey),
    ]) {
      for (final category in active) {
        if (category.id == id) return category;
      }
    }
    return active.firstOrNull;
  }

  /// La catégorie non supprimée [id], archivée ou non, en direct.
  Stream<Category?> watchById(String id) =>
      (_db.select(_db.categories)
            ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
          .watchSingleOrNull()
          .map((row) => row == null ? null : toDomain(row));

  /// Crée une catégorie de l'utilisateur, placée en fin de son type (D10 de
  /// la phase 1.7), et la renvoie.
  Future<Category> create({
    required String name,
    required CategoryType type,
    required String icon,
    required int color,
  }) {
    return _db.transaction(() async {
      final maxOrder = _db.categories.sortOrder.max();
      final last =
          await (_db.selectOnly(_db.categories)
                ..addColumns([maxOrder])
                ..where(_db.categories.type.equalsValue(type)))
              .map((row) => row.read(maxOrder))
              .getSingle();
      final category = Category(
        id: const Uuid().v4(),
        name: name,
        type: type,
        icon: icon,
        color: color,
        sortOrder: (last ?? -1) + 1,
      );
      await _db
          .into(_db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: category.id,
              updatedAt: _now().toUtc(),
              deviceId: await _db.deviceId(),
              name: Value(name),
              type: type,
              icon: icon,
              color: color,
              sortOrder: category.sortOrder,
            ),
          );
      return category;
    });
  }

  /// Modifie nom, icône et couleur de la catégorie [id] ; renvoie `false`
  /// si elle n'existe plus. [name] `null` = nom traduit d'une catégorie par
  /// défaut (D8). Le type ne change jamais.
  Future<bool> update({
    required String id,
    required String? name,
    required String icon,
    required int color,
  }) => _change(
    id,
    archived: null,
    (updatedAt, deviceId) => CategoriesCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      name: Value(name),
      icon: Value(icon),
      color: Value(color),
    ),
  );

  /// Archive la catégorie active [id] ; `false` si elle n'est pas active.
  Future<bool> archive(String id) => _change(
    id,
    archived: false,
    (updatedAt, deviceId) => CategoriesCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      archivedAt: Value(updatedAt),
    ),
  );

  /// Désarchive la catégorie [id] ; `false` si elle n'est pas archivée.
  Future<bool> restore(String id) => _change(
    id,
    archived: true,
    (updatedAt, deviceId) => CategoriesCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      archivedAt: const Value(null),
    ),
  );

  /// Vrai si une autre catégorie non supprimée du même [type], active ou
  /// archivée, s'affiche déjà sous ce nom, sans tenir compte de la casse ni
  /// des espaces aux extrémités (D7). [nameOf] donne le nom affiché (nom
  /// traduit pour une catégorie par défaut).
  Future<bool> isNameTaken(
    String name,
    CategoryType type, {
    required String Function(Category) nameOf,
    String? exceptId,
  }) async {
    final wanted = normalizeName(name);
    final rows = await (_db.select(
      _db.categories,
    )..where((t) => t.type.equalsValue(type) & t.deletedAt.isNull())).get();
    return rows
        .map(toDomain)
        .any((c) => c.id != exceptId && normalizeName(nameOf(c)) == wanted);
  }

  /// Clé de comparaison d'un nom : sans espaces aux extrémités, en minuscules.
  static String normalizeName(String name) => name.trim().toLowerCase();

  /// Applique [changes] à la catégorie non supprimée [id] si son état
  /// d'archivage vaut [archived] (`null` : peu importe), avec un `updatedAt`
  /// strictement plus récent que le précédent.
  Future<bool> _change(
    String id,
    CategoriesCompanion Function(DateTime updatedAt, String deviceId) changes, {
    required bool? archived,
  }) {
    return _db.transaction(() async {
      final c = _db.categories;
      final row =
          await (_db.select(c)..where(
                (r) =>
                    r.id.equals(id) &
                    r.deletedAt.isNull() &
                    switch (archived) {
                      null => const Constant(true),
                      true => r.archivedAt.isNotNull(),
                      false => r.archivedAt.isNull(),
                    },
              ))
              .getSingleOrNull();
      if (row == null) return false;
      final now = _now().toUtc();
      final updatedAt = now.isAfter(row.updatedAt)
          ? now
          : row.updatedAt.add(const Duration(milliseconds: 1));
      await (_db.update(c)..where((r) => r.id.equals(id))).write(
        changes(updatedAt, await _db.deviceId()),
      );
      return true;
    });
  }

  /// Convertit une ligne de la base en [Category].
  static Category toDomain(CategoryRow row) => Category(
    id: row.id,
    key: row.key,
    name: row.name,
    type: row.type,
    icon: row.icon,
    color: row.color,
    sortOrder: row.sortOrder,
    archivedAt: row.archivedAt,
  );
}

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  ),
);

/// Catégories actives d'un type, mises à jour en direct.
final categoriesByTypeProvider =
    StreamProvider.family<List<Category>, CategoryType>(
      (ref, type) => ref.watch(categoryRepositoryProvider).watchByType(type),
    );

/// Une catégorie (archivée ou non), `null` si absente ou supprimée.
final categoryByIdProvider = StreamProvider.family<Category?, String>(
  (ref, id) => ref.watch(categoryRepositoryProvider).watchById(id),
);

/// Catégories archivées, mises à jour en direct.
final archivedCategoriesProvider = StreamProvider<List<Category>>(
  (ref) => ref.watch(categoryRepositoryProvider).watchArchived(),
);
