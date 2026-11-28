import 'package:drift/drift.dart';

/// Paires clé/valeur propres à cet appareil (jamais synchronisées).
///
/// Exemple : l'identifiant de l'appareil, la date de dernière synchro.
@DataClassName('AppMetaEntry')
class AppMeta extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
