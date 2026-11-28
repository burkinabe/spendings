import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../domain/category.dart';

/// Accès aux catégories stockées dans la base locale.
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  /// Catégories actives (non supprimées) d'un type, triées par ordre puis nom.
  ///
  /// Le flux émet de nouveau à chaque modification de la table.
  Stream<List<Category>> watchByType(CategoryType type) {
    final query = _db.select(_db.categories)
      ..where((t) => t.type.equalsValue(type) & t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    return query.watch().map((rows) => rows.map(toDomain).toList());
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
  );
}

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(ref.watch(appDatabaseProvider)),
);

/// Catégories actives d'un type, mises à jour en direct.
final categoriesByTypeProvider =
    StreamProvider.family<List<Category>, CategoryType>(
      (ref, type) => ref.watch(categoryRepositoryProvider).watchByType(type),
    );
