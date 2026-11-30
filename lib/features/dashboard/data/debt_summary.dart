import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/domain/debt.dart';
import '../../debts/domain/debt_status.dart';
import '../../debts/domain/debt_totals.dart';
import '../../settings/data/settings_repository.dart';
import 'month_summary.dart';

/// Dettes ouvertes d'un sens : reste par devise et nombre en retard (D2 et
/// D3 de la phase 3.2).
final class DebtSideSummary {
  const DebtSideSummary._(this.totals, this.count, this.overdue);

  static const empty = DebtSideSummary._([], 0, 0);

  /// Restes ouverts par devise : devise par défaut d'abord, puis par code.
  /// Jamais additionnés entre devises.
  final List<Money> totals;

  /// Nombre de dettes ouvertes.
  final int count;

  /// Nombre de dettes ouvertes en retard.
  final int overdue;

  bool get isEmpty => count == 0;
}

/// Résumé des dettes de l'Accueil, au jour donné (D1 de la phase 3.2).
final class DebtSummary {
  const DebtSummary({required this.iOwe, required this.owedToMe});

  /// Ce que je dois.
  final DebtSideSummary iOwe;

  /// Ce qu'on me doit.
  final DebtSideSummary owedToMe;

  DebtSideSummary side(DebtDirection direction) => switch (direction) {
    DebtDirection.iOwe => iOwe,
    DebtDirection.owedToMe => owedToMe,
  };

  /// Aucune dette ouverte : la carte est masquée (D5 de la phase 3.2).
  bool get isEmpty => iOwe.isEmpty && owedToMe.isEmpty;
}

/// Résumé des dettes ouvertes de [entries] au jour [today] (D2 et D3 de la
/// phase 3.2).
///
/// Une dette est **ouverte** si son statut n'est pas « soldée » : les
/// soldées, trop-perçus compris, ne comptent pas. Les dettes supprimées ne
/// sont pas dans [entries] (`debtsProvider`).
DebtSummary openDebtSummary(
  Iterable<DebtWithPerson> entries,
  LocalDate today,
  Currency defaultCurrency,
) {
  DebtSideSummary sideOf(DebtDirection direction) {
    final totals = DebtTotals.of([
      for (final entry in entries)
        if (entry.debt.direction == direction)
          if (entry.statusOn(today) case final status
              when status != DebtStatus.settled)
            (rest: entry.rest, overdue: status == DebtStatus.overdue),
    ]);
    if (totals.isEmpty) return DebtSideSummary.empty;
    final ordered = totals.byCurrency.toList()
      ..sort(
        (a, b) => compareDefaultFirst(a.currency, b.currency, defaultCurrency),
      );
    return DebtSideSummary._(
      List.unmodifiable(ordered),
      totals.count,
      totals.overdue,
    );
  }

  return DebtSummary(
    iOwe: sideOf(DebtDirection.iOwe),
    owedToMe: sideOf(DebtDirection.owedToMe),
  );
}

/// Résumé des dettes ouvertes, en direct, au jour de `clockProvider`
/// (D1 et D3 de la phase 3.2) ; indépendant du mois de l'Accueil.
final debtSummaryProvider = Provider<AsyncValue<DebtSummary>>((ref) {
  final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
  final defaultCurrency =
      ref.watch(defaultCurrencyProvider).value ??
      SettingsRepository.fallbackCurrency;
  return ref
      .watch(debtsProvider)
      .whenData((debts) => openDebtSummary(debts, today, defaultCurrency));
});
