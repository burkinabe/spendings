import 'package:drift/drift.dart';

import 'sync_columns.dart';

/// Personnes liées aux dettes et créances (synchronisées).
///
/// Voir `specs/2026-11-29-people/requirements.md`.
@DataClassName('PersonRow')
class People extends Table with SyncColumns {
  TextColumn get name => text().withLength(min: 1, max: 50)();

  /// Téléphone tel que saisi, facultatif (aide à distinguer les homonymes).
  TextColumn get phone => text().nullable().withLength(max: 30)();
}
