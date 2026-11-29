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

/// Total des restes d'une liste de dettes, par devise, et nombre de dettes
/// (D4 de la phase 2.3). Les devises ne sont jamais additionnées.
final class DebtTotals {
  const DebtTotals._(this.byCurrency, this.count);

  /// Restes additionnés par devise, dans l'ordre de première apparition.
  final List<Money> byCurrency;

  final int count;

  bool get isEmpty => count == 0;

  /// Totaux des [debts], chacune comptée pour son [remaining].
  factory DebtTotals.of(Iterable<Debt> debts) {
    final totals = <Currency, Money>{};
    var count = 0;
    for (final debt in debts) {
      final rest = remaining(debt);
      totals.update(
        rest.currency,
        (total) => total + rest,
        ifAbsent: () => rest,
      );
      count++;
    }
    return DebtTotals._(List.unmodifiable(totals.values), count);
  }
}
