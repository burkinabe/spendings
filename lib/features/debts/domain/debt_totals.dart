import '../../../core/money/money.dart';
import 'debt.dart';

/// Reste à payer d'une dette : montant − somme des [repayments], en unités
/// mineures, **sans plafond** (un trop-perçu donne un reste négatif ; le
/// statut de l'étape 2.5 l'interprète) (D3 de la phase 2.3).
///
/// Lève [CurrencyMismatchError] si un remboursement n'est pas dans la
/// devise de la dette.
Money remaining(Debt debt, [Iterable<Money> repayments = const []]) =>
    debt.amount - Money.sum(repayments, debt.amount.currency);

/// Total des restes d'une liste de dettes, par devise, nombre de dettes et
/// nombre de dettes en retard (D4 de la phase 2.3, D6 de la phase 2.5). Les
/// devises ne sont jamais additionnées.
final class DebtTotals {
  const DebtTotals._(this.byCurrency, this.count, this.overdue);

  /// Restes additionnés par devise, dans l'ordre de première apparition.
  final List<Money> byCurrency;

  final int count;

  /// Dettes en retard (statut calculé par l'appelant).
  final int overdue;

  bool get isEmpty => count == 0;

  /// Totaux des [debts] : pour chacune, son reste et si elle est en retard.
  factory DebtTotals.of(Iterable<({Money rest, bool overdue})> debts) {
    final totals = <Currency, Money>{};
    var count = 0;
    var overdue = 0;
    for (final debt in debts) {
      final rest = debt.rest;
      totals.update(
        rest.currency,
        (total) => total + rest,
        ifAbsent: () => rest,
      );
      count++;
      if (debt.overdue) overdue++;
    }
    return DebtTotals._(List.unmodifiable(totals.values), count, overdue);
  }
}
