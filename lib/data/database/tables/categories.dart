import 'package:drift/drift.dart';

import '../../../features/categories/domain/category.dart';
import 'sync_columns.dart';

/// Catégories de dépenses et de revenus (synchronisées).
///
/// Voir `specs/2026-11-28-default-categories/requirements.md`.
@DataClassName('CategoryRow')
class Categories extends Table with SyncColumns {
  /// Clé stable d'une catégorie par défaut ; `null` pour celles de l'utilisateur.
  TextColumn get key => text().nullable().unique()();

  /// Nom choisi par l'utilisateur ; `null` = nom traduit de [key].
  TextColumn get name => text().nullable().withLength(min: 1, max: 50)();

  TextColumn get type => textEnum<CategoryType>()();

  /// Nom symbolique de l'icône (registre `CategoryIcons`).
  TextColumn get icon => text()();

  /// Couleur ARGB 32 bits.
  IntColumn get color => integer()();

  IntColumn get sortOrder => integer()();

  /// Archivage (UTC) : la catégorie n'est plus proposée à la saisie mais
  /// ses transactions la gardent ; `null` = active. Distinct de `deletedAt`.
  DateTimeColumn get archivedAt => dateTime().nullable()();
}
