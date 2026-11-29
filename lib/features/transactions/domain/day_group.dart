import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import 'transaction.dart';

/// Les transactions d'un jour, avec le total net de la journée.
final class DayGroup {
  const DayGroup({
    required this.date,
    required this.totals,
    required this.items,
  });

  final LocalDate date;

  /// Total net signé du jour (revenus positifs, dépenses négatives), un
  /// montant par devise, dans l'ordre des codes devise.
  final List<Money> totals;

  /// Transactions du jour, dans l'ordre d'affichage.
  final List<TransactionWithCategory> items;
}

/// Regroupe [items] (déjà triés par jour décroissant) par jour.
///
/// Les totaux viennent de [totals], calculés sur toutes les transactions du
/// jour et pas seulement sur celles chargées : une page qui coupe une
/// journée n'en fausse pas le total. Un jour absent de [totals] est
/// totalisé à partir des lignes chargées.
List<DayGroup> groupByDay(
  List<TransactionWithCategory> items,
  Map<LocalDate, List<Money>> totals,
) {
  final groups = <DayGroup>[];
  var start = 0;
  while (start < items.length) {
    final date = items[start].transaction.date;
    var end = start + 1;
    while (end < items.length && items[end].transaction.date == date) {
      end++;
    }
    final dayItems = items.sublist(start, end);
    groups.add(
      DayGroup(
        date: date,
        totals: totals[date] ?? netTotals(dayItems.map((i) => i.transaction)),
        items: dayItems,
      ),
    );
    start = end;
  }
  return groups;
}

/// Total net signé par devise, trié par code devise.
List<Money> netTotals(Iterable<Transaction> transactions) {
  final byCurrency = <Currency, int>{};
  for (final transaction in transactions) {
    final signed = signedAmount(transaction);
    byCurrency.update(
      signed.currency,
      (sum) => sum + signed.minorUnits,
      ifAbsent: () => signed.minorUnits,
    );
  }
  return [for (final entry in byCurrency.entries) Money(entry.value, entry.key)]
    ..sort((a, b) => a.currency.code.compareTo(b.currency.code));
}

/// Montant signé : négatif pour une dépense, positif pour un revenu.
Money signedAmount(Transaction transaction) =>
    transaction.type == TransactionType.expense
    ? -transaction.amount
    : transaction.amount;
