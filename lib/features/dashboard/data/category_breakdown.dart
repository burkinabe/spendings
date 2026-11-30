import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/domain/category.dart';
import '../../settings/data/settings_repository.dart';
import '../../transactions/data/transaction_repository.dart';
import 'month_summary.dart';

/// Nombre de catégories affichées avant « Autres » (D4 de la phase 3.3).
const maxVisibleCategories = 5;

/// Une part de l'anneau et sa ligne de légende (D4 et D5 de la phase 3.3).
final class BreakdownSlice {
  const BreakdownSlice({
    required this.category,
    required this.categoryIds,
    required this.amount,
    required this.percent,
    required this.isTiny,
  });

  /// La catégorie, ou `null` pour « Autres ».
  final Category? category;

  /// Catégories couvertes : une seule, ou toutes celles d'« Autres ».
  final Set<String> categoryIds;

  final Money amount;

  /// Pourcentage entier ; la somme des parts fait 100 (plus fort reste).
  final int percent;

  /// Part non nulle dont le pourcentage arrondi vaut 0 : « < 1 % ».
  final bool isTiny;

  bool get isOthers => category == null;
}

/// Répartition des dépenses d'un mois dans la devise par défaut (D2 de la
/// phase 3.3).
final class CategoryBreakdown {
  const CategoryBreakdown({
    required this.slices,
    required this.total,
    required this.otherCurrencies,
  });

  /// Parts du plus gros au plus petit, « Autres » en dernier.
  final List<BreakdownSlice> slices;

  /// Total des dépenses du mois dans la devise par défaut.
  final Money total;

  /// Devises des dépenses non incluses, par code.
  final List<Currency> otherCurrencies;

  /// Aucune dépense dans la devise par défaut : carte masquée (D8).
  bool get isEmpty => slices.isEmpty;
}

/// Pourcentages entiers de [amounts] par la méthode du plus fort reste : la
/// somme fait 100 dès qu'un montant est positif (D5 de la phase 3.3). À
/// reste égal, le premier montant l'emporte. Calcul entier, sans `double`.
List<int> percentages(List<int> amounts) {
  final total = amounts.fold(0, (sum, a) => sum + a);
  if (total <= 0) return List.filled(amounts.length, 0);
  final result = [for (final a in amounts) a * 100 ~/ total];
  var missing = 100 - result.fold(0, (sum, p) => sum + p);
  final byRemainder = [for (var i = 0; i < amounts.length; i++) i]
    ..sort((a, b) {
      final diff = (amounts[b] * 100 % total) - (amounts[a] * 100 % total);
      return diff != 0 ? diff : a - b;
    });
  for (final i in byRemainder) {
    if (missing == 0) break;
    result[i]++;
    missing--;
  }
  return result;
}

/// Répartition des dépenses [totals] dans [defaultCurrency] (D2 à D5 de la
/// phase 3.3).
///
/// Tri par montant décroissant, puis par ordre des catégories
/// (`sortOrder`, puis `id`). Les [maxVisibleCategories] premières sont
/// affichées, les autres regroupées dans « Autres », sauf si une seule
/// catégorie connue resterait seule dedans. Une catégorie absente de
/// [categories] va toujours dans « Autres ».
CategoryBreakdown categoryBreakdown(
  Iterable<CategoryTotal> totals,
  Map<String, Category> categories,
  Currency defaultCurrency,
) {
  final known = <(Category, Money)>[];
  final unknown = <String, Money>{};
  final otherCurrencies = <Currency>{};
  var total = Money(0, defaultCurrency);
  for (final (:categoryId, total: amount) in totals) {
    if (amount.currency != defaultCurrency) {
      if (amount.isPositive) otherCurrencies.add(amount.currency);
      continue;
    }
    if (!amount.isPositive) continue;
    total += amount;
    switch (categories[categoryId]) {
      case final category?:
        known.add((category, amount));
      case null:
        unknown[categoryId] = amount;
    }
  }
  known.sort((a, b) {
    final byAmount = b.$2.compareTo(a.$2);
    if (byAmount != 0) return byAmount;
    final byOrder = a.$1.sortOrder.compareTo(b.$1.sortOrder);
    return byOrder != 0 ? byOrder : a.$1.id.compareTo(b.$1.id);
  });

  final showAll = unknown.isEmpty && known.length <= maxVisibleCategories + 1;
  final visible = showAll ? known : known.take(maxVisibleCategories).toList();
  final grouped = [if (!showAll) ...known.skip(maxVisibleCategories)];
  final othersIds = {
    for (final (category, _) in grouped) category.id,
    ...unknown.keys,
  };
  final othersAmount = Money.sum([
    for (final (_, amount) in grouped) amount,
    ...unknown.values,
  ], defaultCurrency);

  final parts = [
    for (final (category, amount) in visible)
      (category: category, ids: {category.id}, amount: amount),
    if (othersIds.isNotEmpty)
      (category: null, ids: othersIds, amount: othersAmount),
  ];
  final percents = percentages([for (final p in parts) p.amount.minorUnits]);
  return CategoryBreakdown(
    slices: List.unmodifiable([
      for (final (i, part) in parts.indexed)
        BreakdownSlice(
          category: part.category,
          categoryIds: Set.unmodifiable(part.ids),
          amount: part.amount,
          percent: percents[i],
          isTiny: part.amount.isPositive && percents[i] == 0,
        ),
    ]),
    total: total,
    otherCurrencies: List.unmodifiable(
      otherCurrencies.toList()..sort((a, b) => a.code.compareTo(b.code)),
    ),
  );
}

/// Totaux des dépenses par catégorie du mois de l'Accueil, en direct.
final expensesByCategoryProvider = StreamProvider<List<CategoryTotal>>(
  (ref) => ref
      .watch(transactionRepositoryProvider)
      .watchExpensesByCategory(ref.watch(dashboardMonthProvider)),
);

/// Répartition des dépenses du mois de l'Accueil (D1 à D5 de la phase
/// 3.3) ; catégories archivées comprises.
final categoryBreakdownProvider = Provider<AsyncValue<CategoryBreakdown>>((
  ref,
) {
  final totals = ref.watch(expensesByCategoryProvider);
  final active = ref.watch(categoriesByTypeProvider(CategoryType.expense));
  final archived = ref.watch(archivedCategoriesProvider);
  final defaultCurrency =
      ref.watch(defaultCurrencyProvider).value ??
      SettingsRepository.fallbackCurrency;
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
    }, defaultCurrency),
  );
});
