import '../../../core/money/money.dart';
import '../../transactions/data/transaction_repository.dart';
import 'month_summary.dart' show compareDefaultFirst;

/// Devises que le sélecteur de l'Accueil propose (D2 de l'étape 7.4) : celles
/// qui ont au moins une dépense dans le mois affiché ([expenseTotals]) ou un
/// mouvement dans les mois de la fenêtre d'évolution ([monthlyTotals]).
///
/// La devise par défaut d'abord, puis les autres par code. Jamais de somme
/// entre devises : seules leurs présences sont lues.
List<Currency> chartCurrencies(
  Iterable<CategoryTotal> expenseTotals,
  Iterable<MonthlyTotal> monthlyTotals,
  Currency defaultCurrency,
) {
  final present = <Currency>{
    for (final entry in expenseTotals)
      if (entry.total.isPositive) entry.total.currency,
    for (final entry in monthlyTotals)
      if (!entry.income.isZero || !entry.expense.isZero) entry.income.currency,
  };
  return List.unmodifiable(
    present.toList()
      ..sort((a, b) => compareDefaultFirst(a, b, defaultCurrency)),
  );
}

/// Devise des graphiques (D3 de l'étape 7.4) : [selected] si elle est dans
/// [available], sinon la devise par défaut si elle y est, sinon la première
/// de [available], sinon la devise par défaut.
Currency effectiveChartCurrency(
  Currency? selected,
  List<Currency> available,
  Currency defaultCurrency,
) {
  if (selected != null && available.contains(selected)) return selected;
  if (available.contains(defaultCurrency) || available.isEmpty) {
    return defaultCurrency;
  }
  return available.first;
}
