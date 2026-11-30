import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../settings/data/settings_repository.dart';
import '../../transactions/data/transaction_repository.dart';
import '../../transactions/domain/transaction_filter.dart';
import 'month_summary.dart';

/// Nombre de mois du graphique d'évolution (D1 de la phase 3.4).
const trendMonths = 6;

/// Revenus et dépenses d'un mois de la fenêtre, dans la devise par défaut.
final class TrendMonth {
  const TrendMonth({
    required this.month,
    required this.income,
    required this.expense,
  });

  final YearMonth month;
  final Money income;
  final Money expense;

  bool get isEmpty => income.isZero && expense.isZero;

  @override
  bool operator ==(Object other) =>
      other is TrendMonth &&
      other.month == month &&
      other.income == income &&
      other.expense == expense;

  @override
  int get hashCode => Object.hash(month, income, expense);

  @override
  String toString() => 'TrendMonth($month, $income, $expense)';
}

/// Les [trendMonths] mois se terminant au mois choisi (D1 et D4 de la
/// phase 3.4).
final class MonthlyTrend {
  const MonthlyTrend({
    required this.months,
    required this.max,
    required this.otherCurrencies,
  });

  /// Du plus ancien au mois choisi, mois vides compris.
  final List<TrendMonth> months;

  /// Plus grand montant (revenus ou dépenses) de la fenêtre.
  final Money max;

  /// Devises des transactions non incluses, par code.
  final List<Currency> otherCurrencies;

  /// Aucune transaction dans la devise par défaut : carte masquée (D7).
  bool get isEmpty => months.every((m) => m.isEmpty);
}

/// Premier mois de la fenêtre qui se termine à [lastMonth].
YearMonth trendStart(YearMonth lastMonth) {
  var month = lastMonth;
  for (var i = 1; i < trendMonths; i++) {
    month = month.previous;
  }
  return month;
}

/// Évolution sur [trendMonths] mois se terminant à [lastMonth], dans
/// [defaultCurrency] (D1 et D4 de la phase 3.4). Les mois hors fenêtre de
/// [totals] sont ignorés ; les autres devises sont seulement listées.
MonthlyTrend monthlyTrend(
  Iterable<MonthlyTotal> totals,
  YearMonth lastMonth,
  Currency defaultCurrency,
) {
  final start = trendStart(lastMonth);
  final byMonth = <YearMonth, MonthlyTotal>{};
  final otherCurrencies = <Currency>{};
  for (final total in totals) {
    if (total.month.isBefore(start) || total.month.isAfter(lastMonth)) {
      continue;
    }
    if (total.income.currency != defaultCurrency) {
      if (!total.income.isZero || !total.expense.isZero) {
        otherCurrencies.add(total.income.currency);
      }
      continue;
    }
    byMonth[total.month] = total;
  }

  final zero = Money(0, defaultCurrency);
  final months = <TrendMonth>[];
  var max = zero;
  for (var month = start, i = 0; i < trendMonths; month = month.next, i++) {
    final total = byMonth[month];
    final point = TrendMonth(
      month: month,
      income: total?.income ?? zero,
      expense: total?.expense ?? zero,
    );
    for (final amount in [point.income, point.expense]) {
      if (amount > max) max = amount;
    }
    months.add(point);
  }
  return MonthlyTrend(
    months: List.unmodifiable(months),
    max: max,
    otherCurrencies: List.unmodifiable(
      otherCurrencies.toList()..sort((a, b) => a.code.compareTo(b.code)),
    ),
  );
}

/// Totaux des 6 mois se terminant au mois de l'Accueil, en direct.
final monthlyTotalsProvider = StreamProvider<List<MonthlyTotal>>((ref) {
  final last = ref.watch(dashboardMonthProvider);
  return ref
      .watch(transactionRepositoryProvider)
      .watchMonthlyTotals(trendStart(last), last);
});

/// Évolution des 6 mois se terminant au mois de l'Accueil (phase 3.4).
final monthlyTrendProvider = Provider<AsyncValue<MonthlyTrend>>((ref) {
  final last = ref.watch(dashboardMonthProvider);
  final defaultCurrency =
      ref.watch(defaultCurrencyProvider).value ??
      SettingsRepository.fallbackCurrency;
  return ref
      .watch(monthlyTotalsProvider)
      .whenData((totals) => monthlyTrend(totals, last, defaultCurrency));
});
