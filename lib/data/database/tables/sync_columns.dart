import 'package:drift/drift.dart';

/// Colonnes communes à toutes les tables synchronisées avec Google Drive.
///
/// - [id] : UUID v4 généré sur l'appareil, unique entre appareils.
/// - [updatedAt] : dernière modification (UTC), sert au *last-writer-wins*.
/// - [deletedAt] : suppression logique (*tombstone*) ; `null` si actif.
/// - [deviceId] : appareil auteur de la dernière modification.
mixin SyncColumns on Table {
  TextColumn get id => text().withLength(min: 36, max: 36)();

  DateTimeColumn get updatedAt => dateTime()();

  DateTimeColumn get deletedAt => dateTime().nullable()();

  TextColumn get deviceId => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
