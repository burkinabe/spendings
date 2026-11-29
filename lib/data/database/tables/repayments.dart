import 'package:drift/drift.dart';

import 'sync_columns.dart';
import 'transactions.dart' show LocalDateConverter;

/// Remboursements d'une dette ou d'une créance (synchronisés).
///
/// Voir `specs/2026-11-29-add-repayment/requirements.md`.
@DataClassName('RepaymentRow')
@TableIndex(
  name: 'repayments_debt_id_deleted_at',
  columns: {#debtId, #deletedAt},
)
class Repayments extends Table with SyncColumns {
  /// Dette remboursée ; volontairement sans clé étrangère SQL.
  TextColumn get debtId => text().withLength(min: 36, max: 36)();

  /// Montant positif en unités mineures.
  IntColumn get amountMinor =>
      integer()
      // ignore: recursive_getters
      .check(amountMinor.isBiggerThanValue(0))();

  /// Code ISO 4217, toujours celui de la dette.
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// Jour civil `YYYY-MM-DD`.
  TextColumn get date => text().map(const LocalDateConverter())();

  TextColumn get note => text().nullable().withLength(min: 1, max: 200)();
}
