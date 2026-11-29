import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import 'debt.dart';
import 'debt_status.dart';

/// Ordre des listes de dettes (D3 de la phase 2.8).
///
/// Stocké en texte (voir [storedName]) dans `app_meta` : ne pas changer ces
/// valeurs.
enum DebtSort {
  /// La plus récente d'abord : l'ordre fourni par la base.
  recent('recent'),

  /// En retard, puis échéance à venir, puis sans échéance, puis soldées.
  dueDate('due_date');

  const DebtSort(this.storedName);

  final String storedName;

  /// Le tri de nom [value], ou `null` s'il est absent ou inconnu.
  static DebtSort? fromStored(String? value) {
    for (final sort in values) {
      if (sort.storedName == value) return sort;
    }
    return null;
  }
}

/// Dettes à afficher, dans l'ordre [sort] (D1, D3 et D4 de la phase 2.8).
///
/// [entries] arrive dans l'ordre « Plus récentes » (date, dernière
/// modification, `id`), celui de la base ; [debtOf] et [repaidOf] donnent
/// la dette d'une entrée et le total de ses remboursements non supprimés.
///
/// - Sans [showSettled], les dettes soldées sont retirées.
/// - [DebtSort.recent] garde l'ordre reçu.
/// - [DebtSort.dueDate] : d'abord les dettes en retard (échéance la plus
///   ancienne d'abord), puis celles dont l'échéance est à venir (la plus
///   proche d'abord, aujourd'hui compris), puis celles sans échéance, puis
///   les soldées ; à égalité, l'ordre reçu.
///
/// Le statut dépend du jour [today].
List<T> arrangeDebts<T>(
  Iterable<T> entries, {
  required Debt Function(T entry) debtOf,
  required Money Function(T entry) repaidOf,
  required DebtSort sort,
  required bool showSettled,
  required LocalDate today,
}) {
  final kept = [
    for (final (index, entry) in entries.indexed)
      if (debtStatus(debtOf(entry), repaidOf(entry), today) case final status
          when showSettled || status != DebtStatus.settled)
        (
          index: index,
          entry: entry,
          group: _group(status, debtOf(entry)),
          due: debtOf(entry).dueDate,
        ),
  ];
  if (sort == DebtSort.dueDate) {
    // `List.sort` n'est pas stable : l'index reçu départage.
    kept.sort((a, b) {
      final byGroup = a.group.compareTo(b.group);
      if (byGroup != 0) return byGroup;
      // Groupes « en retard » et « à venir » : par échéance croissante.
      if (a.group <= _upcoming) {
        final byDue = a.due!.compareTo(b.due!);
        if (byDue != 0) return byDue;
      }
      return a.index.compareTo(b.index);
    });
  }
  return List.unmodifiable(kept.map((k) => k.entry));
}

const _overdue = 0;
const _upcoming = 1;
const _noDue = 2;
const _settled = 3;

/// Groupe d'une dette pour [DebtSort.dueDate], dans l'ordre d'affichage.
int _group(DebtStatus status, Debt debt) => switch (status) {
  DebtStatus.settled => _settled,
  DebtStatus.overdue => _overdue,
  _ when debt.dueDate != null => _upcoming,
  _ => _noDue,
};
