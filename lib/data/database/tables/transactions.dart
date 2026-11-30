import 'package:drift/drift.dart';

import '../../../core/local_date.dart';
import '../../../features/transactions/domain/transaction.dart';
import 'sync_columns.dart';

/// Dépenses et revenus (synchronisés).
///
/// Voir `specs/2026-11-28-add-expense/requirements.md`.
@DataClassName('TransactionRow')
@TableIndex(name: 'transactions_deleted_at_date', columns: {#deletedAt, #date})
// Recherche par référence opérateur (dédoublonnage, étape 4.4).
@TableIndex(name: 'transactions_external_ref', columns: {#externalRef})
class Transactions extends Table with SyncColumns {
  TextColumn get type => textEnum<TransactionType>()();

  /// Montant positif en unités mineures ; le sens vient de [type].
  ///
  /// La contrainte CHECK référence la colonne elle-même (idiome Drift).
  IntColumn get amountMinor =>
      integer()
      // ignore: recursive_getters
      .check(amountMinor.isBiggerThanValue(0))();

  /// Code ISO 4217 (`XOF`, `EUR`…).
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// Jour civil `YYYY-MM-DD`, sans heure ni fuseau.
  TextColumn get date => text().map(const LocalDateConverter())();

  /// Catégorie ; volontairement sans clé étrangère SQL (ordre de synchro).
  TextColumn get categoryId => text().withLength(min: 36, max: 36)();

  TextColumn get note => text().nullable().withLength(min: 1, max: 200)();

  /// Défaut écrit en littéral (`TransactionSource.manual.name`) : l'export
  /// du schéma par `drift_dev` (analyse statique) le recopie tel quel.
  TextColumn get source =>
      textEnum<TransactionSource>().withDefault(const Constant('manual'))();

  /// Référence de l'opérateur Mobile Money (étape 4).
  TextColumn get externalRef => text().nullable()();
}

/// Stocke un [LocalDate] en texte `YYYY-MM-DD`.
class LocalDateConverter extends TypeConverter<LocalDate, String> {
  const LocalDateConverter();

  @override
  LocalDate fromSql(String fromDb) => LocalDate.parse(fromDb);

  @override
  String toSql(LocalDate value) => value.toIso();
}
