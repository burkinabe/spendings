import '../../../core/money/money.dart';
import 'debt.dart';

/// Une dette et son reste à payer (montant − remboursements non supprimés).
typedef DebtRest = ({Debt debt, Money rest});

/// Solde net d'une personne, **par devise** (D1–D3 de la phase 2.7) :
/// Σ restes « on me doit » − Σ restes « je dois ».
///
/// - Positif : la personne me doit ; négatif : je lui dois.
/// - Un reste négatif (trop-perçu) compte pour 0 (D2).
/// - Les devises ne sont jamais additionnées ; celles dont le solde est nul
///   sont omises, les autres gardent l'ordre de première apparition.
/// - Liste vide : quitte (aucune dette, ou tout s'annule).
///
/// L'appelant ne passe que les dettes non supprimées de la personne.
List<Money> personBalance(Iterable<DebtRest> debts) {
  final totals = <Currency, Money>{};
  for (final (:debt, :rest) in debts) {
    final owed = rest.isNegative ? Money.zero(rest.currency) : rest;
    final signed = debt.direction == DebtDirection.owedToMe ? owed : -owed;
    totals.update(
      signed.currency,
      (total) => total + signed,
      ifAbsent: () => signed,
    );
  }
  return List.unmodifiable(totals.values.where((m) => !m.isZero));
}

/// Soldes nets de toutes les personnes, par `personId` (D5 de la phase
/// 2.7). Une personne sans dette n'apparaît pas : elle est quitte.
Map<String, List<Money>> balancesByPerson(Iterable<DebtRest> debts) {
  final byPerson = <String, List<DebtRest>>{};
  for (final entry in debts) {
    (byPerson[entry.debt.personId] ??= []).add(entry);
  }
  return Map.unmodifiable({
    for (final MapEntry(:key, :value) in byPerson.entries)
      key: personBalance(value),
  });
}
