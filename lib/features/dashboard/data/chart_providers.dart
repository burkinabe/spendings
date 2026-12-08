import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/domain/category.dart';
import '../../settings/data/settings_repository.dart';
import 'category_breakdown.dart';
import 'chart_currency.dart';
import 'month_summary.dart';
import 'monthly_trend.dart';

/// Devise choisie par l'utilisateur pour les graphiques (D3 de l'étape 7.4),
/// en mémoire seulement : `null` tant qu'il n'a rien choisi. Jamais stockée.
class ChartCurrencyNotifier extends Notifier<Currency?> {
  @override
  Currency? build() => null;

  void select(Currency currency) => state = currency;
}

final chartCurrencyProvider =
    NotifierProvider<ChartCurrencyNotifier, Currency?>(
      ChartCurrencyNotifier.new,
    );

Currency _defaultCurrency(Ref ref) =>
    ref.watch(defaultCurrencyProvider).value ??
    SettingsRepository.fallbackCurrency;

/// Devises proposées par le sélecteur (D2) ; vide tant que les données ne
/// sont pas lues.
final chartCurrenciesProvider = Provider<List<Currency>>((ref) {
  final expenses = ref.watch(expensesByCategoryProvider).value;
  final monthly = ref.watch(monthlyTotalsProvider).value;
  if (expenses == null || monthly == null) return const [];
  return chartCurrencies(expenses, monthly, _defaultCurrency(ref));
});

/// Devise des deux graphiques (D3).
final effectiveChartCurrencyProvider = Provider<Currency>(
  (ref) => effectiveChartCurrency(
    ref.watch(chartCurrencyProvider),
    ref.watch(chartCurrenciesProvider),
    _defaultCurrency(ref),
  ),
);

/// Répartition des dépenses du mois de l'Accueil dans la devise des
/// graphiques (D1 à D5 de la phase 3.3, D4 de l'étape 7.4) ; catégories
/// archivées comprises.
final categoryBreakdownProvider = Provider<AsyncValue<CategoryBreakdown>>((
  ref,
) {
  final totals = ref.watch(expensesByCategoryProvider);
  final active = ref.watch(categoriesByTypeProvider(CategoryType.expense));
  final archived = ref.watch(archivedCategoriesProvider);
  final currency = ref.watch(effectiveChartCurrencyProvider);
  for (final value in [totals, active, archived]) {
    if (value case AsyncError(:final error, :final stackTrace)) {
      return AsyncError(error, stackTrace);
    }
  }
  if (!totals.hasValue || !active.hasValue || !archived.hasValue) {
    return const AsyncLoading();
  }
  return AsyncData(
    categoryBreakdown(totals.requireValue, {
      for (final category in [...active.requireValue, ...archived.requireValue])
        category.id: category,
    }, currency),
  );
});

/// Évolution des 6 mois se terminant au mois de l'Accueil, dans la devise des
/// graphiques (phase 3.4, D4 de l'étape 7.4).
final monthlyTrendProvider = Provider<AsyncValue<MonthlyTrend>>((ref) {
  final last = ref.watch(dashboardMonthProvider);
  final currency = ref.watch(effectiveChartCurrencyProvider);
  return ref
      .watch(monthlyTotalsProvider)
      .whenData((totals) => monthlyTrend(totals, last, currency));
});

/// Code de la devise affichée, seulement quand le sélecteur est visible
/// (au moins 2 devises) : sert à titrer les deux graphiques.
final chartCurrencyLabelProvider = Provider<String?>((ref) {
  if (ref.watch(chartCurrenciesProvider).length < 2) return null;
  return ref.watch(effectiveChartCurrencyProvider).code;
});
