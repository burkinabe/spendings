import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../categories/domain/category.dart';
import '../domain/day_group.dart';
import '../domain/transaction.dart';
import '../domain/transaction_filter.dart';
import '../domain/transaction_summary.dart';
import 'transaction_repository.dart';

/// Contenu affiché de la liste des transactions.
final class TransactionList {
  const TransactionList({
    required this.groups,
    required this.hasMore,
    this.isLoadingMore = false,
  });

  /// Jours chargés, du plus récent au plus ancien.
  final List<DayGroup> groups;

  /// Vrai s'il reste des transactions plus anciennes à charger.
  final bool hasMore;

  /// Vrai pendant le chargement de la page suivante.
  final bool isLoadingMore;

  bool get isEmpty => groups.isEmpty;
}

/// Liste des transactions groupée par jour, chargée par pages.
///
/// Une seule requête réactive dont la limite grandit de [pageSize] à chaque
/// [loadMore] (voir D2 de la phase 1.3) ; les totaux du jour viennent d'une
/// seconde requête sur les jours chargés (D3). L'état affiché est conservé
/// pendant le chargement de la page suivante.
///
/// Les deux requêtes suivent [transactionFilterProvider] ; un changement de
/// filtre recommence à la première page (D3 de la phase 1.6).
class TransactionListNotifier extends Notifier<AsyncValue<TransactionList>> {
  static const pageSize = 100;

  int _limit = pageSize;
  TransactionFilter _filter = TransactionFilter.none;
  bool _loadingMore = false;
  List<TransactionWithCategory>? _items;
  Map<LocalDate, List<Money>> _totals = const {};
  LocalDate? _totalsFrom;
  StreamSubscription<List<TransactionWithCategory>>? _pageSubscription;
  StreamSubscription<Map<LocalDate, List<Money>>>? _totalsSubscription;

  /// Nombre de transactions actuellement demandées.
  int get limit => _limit;

  @override
  AsyncValue<TransactionList> build() {
    final repository = ref.watch(transactionRepositoryProvider);
    // L'instance survit à la reconstruction : tout repart de zéro.
    _filter = ref.watch(transactionFilterProvider);
    _limit = pageSize;
    _loadingMore = false;
    _items = null;
    _totals = const {};
    _totalsFrom = null;
    ref.onDispose(() {
      _pageSubscription?.cancel();
      _pageSubscription = null;
      _totalsSubscription?.cancel();
      _totalsSubscription = null;
    });
    _subscribePage(repository);
    // Après un changement de filtre, l'ancienne liste reste affichée le
    // temps de recevoir la nouvelle : pas de clignotement.
    return switch (stateOrNull?.value) {
      final previous? => AsyncData(previous),
      null => const AsyncLoading(),
    };
  }

  /// Charge la page suivante, sauf s'il n'y en a plus ou si un chargement
  /// est déjà en cours.
  void loadMore() {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore) return;
    _loadingMore = true;
    _limit += pageSize;
    state = AsyncData(
      TransactionList(
        groups: current.groups,
        hasMore: current.hasMore,
        isLoadingMore: true,
      ),
    );
    _subscribePage(ref.read(transactionRepositoryProvider));
  }

  void _subscribePage(TransactionRepository repository) {
    // L'ancien abonnement est remplacé ; ses données restent affichées
    // jusqu'à l'arrivée de la nouvelle page.
    unawaited(_pageSubscription?.cancel());
    _pageSubscription = repository
        .watchPage(limit: _limit, filter: _filter)
        .listen(
          (items) {
            _items = items;
            _loadingMore = false;
            final oldest = items.isEmpty ? null : items.last.transaction.date;
            if (oldest != _totalsFrom) {
              _totalsFrom = oldest;
              _subscribeTotals(repository, oldest);
            }
            _emit();
          },
          onError: (Object error, StackTrace stackTrace) {
            _loadingMore = false;
            state = AsyncError(error, stackTrace);
          },
        );
  }

  void _subscribeTotals(TransactionRepository repository, LocalDate? from) {
    unawaited(_totalsSubscription?.cancel());
    _totalsSubscription = null;
    if (from == null) {
      _totals = const {};
      return;
    }
    // Les totaux déjà connus restent valables pour les jours plus récents ;
    // un jour sans total connu est totalisé sur ses lignes chargées.
    _totalsSubscription = repository
        .watchDailyTotals(from: from, filter: _filter)
        .listen(
          (totals) {
            _totals = totals;
            _emit();
          },
          onError: (Object error, StackTrace stackTrace) {
            state = AsyncError(error, stackTrace);
          },
        );
  }

  void _emit() {
    final items = _items;
    if (items == null) return;
    state = AsyncData(
      TransactionList(
        groups: groupByDay(items, _totals),
        hasMore: items.length >= _limit,
      ),
    );
  }
}

final transactionListProvider =
    NotifierProvider<TransactionListNotifier, AsyncValue<TransactionList>>(
      TransactionListNotifier.new,
    );

/// Filtres de la liste, en mémoire seulement (D2 de la phase 1.6).
class TransactionFilterNotifier extends Notifier<TransactionFilter> {
  @override
  TransactionFilter build() => TransactionFilter.none;

  void setMonth(YearMonth? month) => state = state.withMonth(month);

  /// Change le type ; retire les catégories de l'autre sens (D7).
  void setType(TransactionType? type, Iterable<Category> categories) =>
      state = state.withType(type, categories);

  void setCategories(Set<String> categoryIds) =>
      state = state.withCategories(categoryIds);

  void clear() => state = TransactionFilter.none;
}

final transactionFilterProvider =
    NotifierProvider<TransactionFilterNotifier, TransactionFilter>(
      TransactionFilterNotifier.new,
    );

/// Total de la sélection courante (D9 de la phase 1.6).
final transactionSummaryProvider = StreamProvider<List<CurrencySummary>>(
  (ref) => ref
      .watch(transactionRepositoryProvider)
      .watchSummary(ref.watch(transactionFilterProvider)),
);
