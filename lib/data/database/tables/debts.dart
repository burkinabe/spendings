import 'package:drift/drift.dart';

import '../../../features/debts/domain/debt.dart';
import 'sync_columns.dart';
import 'transactions.dart' show LocalDateConverter;

/// Dettes et créances (synchronisées).
///
/// Voir `specs/2026-11-29-record-debt/requirements.md`.
@DataClassName('DebtRow')
@TableIndex(name: 'debts_deleted_at_date', columns: {#deletedAt, #date})
class Debts extends Table with SyncColumns {
  /// `i_owe` (je dois) ou `owed_to_me` (on me doit).
  TextColumn get direction => text().map(const DebtDirectionConverter())();

  /// Personne ; volontairement sans clé étrangère SQL (ordre de synchro).
  TextColumn get personId => text().withLength(min: 36, max: 36)();

  /// Montant initial positif en unités mineures ; le sens vient de
  /// [direction].
  IntColumn get amountMinor =>
      integer()
      // ignore: recursive_getters
      .check(amountMinor.isBiggerThanValue(0))();

  /// Code ISO 4217.
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// Jour civil `YYYY-MM-DD`.
  TextColumn get date => text().map(const LocalDateConverter())();

  /// Échéance facultative, jour civil `YYYY-MM-DD`.
  TextColumn get dueDate => text().map(const LocalDateConverter()).nullable()();

  TextColumn get note => text().nullable().withLength(min: 1, max: 200)();
}

/// Stocke un [DebtDirection] en `i_owe` / `owed_to_me`.
class DebtDirectionConverter extends TypeConverter<DebtDirection, String> {
  const DebtDirectionConverter();

  @override
  DebtDirection fromSql(String fromDb) => DebtDirection.fromSql(fromDb);

  @override
  String toSql(DebtDirection value) => value.sqlName;
}
