import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../transactions/data/transaction_repository.dart';
import '../../transactions/domain/transaction_filter.dart';
import '../../transactions/domain/transaction_summary.dart';

/// Mois affiché par l'Accueil, en mémoire (D1 de la phase 3.1) : le mois
/// en cours au départ, jamais après lui.
class DashboardMonthNotifier extends Notifier<YearMonth> {
  @override
  YearMonth build() => _current;

  YearMonth get _current =>
      YearMonth.of(LocalDate.fromDateTime(ref.read(clockProvider)()));

  /// Le mois affiché est-il le mois en cours (flèche › inactive) ?
  bool get isCurrent => !state.isBefore(_current);

  void previous() => state = state.previous;

  /// Mois suivant, sans dépasser le mois en cours.
  void next() {
    if (!isCurrent) state = state.next;
  }

  /// Choisit [month] (toucher un mois de l'évolution, D5 de la phase 3.4),
  /// sans dépasser le mois en cours.
  void select(YearMonth month) =>
      state = month.isAfter(_current) ? _current : month;
}

final dashboardMonthProvider =
    NotifierProvider<DashboardMonthNotifier, YearMonth>(
      DashboardMonthNotifier.new,
    );

/// Le filtre « ce mois uniquement » : celui des totaux de l'Accueil, et
/// celui appliqué à l'onglet Transactions quand on touche une carte (D4 et
/// D5 de la phase 3.1).
TransactionFilter monthOnly(YearMonth month) => TransactionFilter(month: month);

/// Totaux du mois affiché, une entrée par devise présente (D3 et D4 de la
/// phase 3.1), en direct, triés par code de devise.
final monthSummaryProvider = StreamProvider<List<CurrencySummary>>(
  (ref) => ref
      .watch(transactionRepositoryProvider)
      .watchSummary(monthOnly(ref.watch(dashboardMonthProvider))),
);

/// Au moins une transaction non supprimée, en direct (D6 de la phase 3.1).
final hasAnyTransactionProvider = StreamProvider<bool>(
  (ref) => ref.watch(transactionRepositoryProvider).watchHasAny(),
);

/// Cartes du résumé dans l'ordre d'affichage (D3 de la phase 3.1) : la
/// devise par défaut d'abord, puis les autres par code. Les totaux ne sont
/// jamais additionnés entre devises.
List<CurrencySummary> orderSummaries(
  Iterable<CurrencySummary> summaries,
  Currency defaultCurrency,
) {
  final ordered = summaries.toList()
    ..sort(
      (a, b) => compareDefaultFirst(a.currency, b.currency, defaultCurrency),
    );
  return List.unmodifiable(ordered);
}

/// Ordre des devises de l'Accueil : [defaultCurrency] d'abord, puis les
/// autres par code (D3 de la phase 3.1, D2 de la phase 3.2).
int compareDefaultFirst(Currency a, Currency b, Currency defaultCurrency) {
  final aDefault = a == defaultCurrency;
  final bDefault = b == defaultCurrency;
  if (aDefault != bDefault) return aDefault ? -1 : 1;
  return a.code.compareTo(b.code);
}
