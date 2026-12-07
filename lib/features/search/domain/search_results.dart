import '../../../core/money/money.dart';
import '../../categories/domain/category.dart';
import '../../debts/data/debt_repository.dart'
    show DebtWithPerson, DebtWithPersonRemaining;
import '../../debts/domain/person_balance.dart';
import '../../debts/domain/repayment.dart';
import '../../people/domain/person.dart';
import '../../transactions/domain/transaction.dart';
import 'search_matcher.dart';

/// Nombre maximal de lignes affichées par groupe (D2 de l'étape 7.1).
const searchGroupLimit = 50;

/// Les données actives consultées par la recherche, chargées en une fois
/// (D4, D5). Ne contient aucune ligne supprimée.
final class SearchData {
  const SearchData({
    this.transactions = const [],
    this.debts = const [],
    this.repayments = const [],
    this.people = const [],
  });

  /// Transactions, la plus récente d'abord, avec leur catégorie.
  final List<TransactionWithCategory> transactions;

  /// Dettes, la plus récente d'abord, avec leur personne.
  final List<DebtWithPerson> debts;

  /// Remboursements actifs de toutes les dettes.
  final List<Repayment> repayments;

  /// Personnes, par ordre alphabétique.
  final List<Person> people;
}

/// Un groupe de résultats : [total] correspondances, dont [shown] (au plus
/// [searchGroupLimit]) affichées.
final class SearchGroup<T> {
  const SearchGroup(this.total, this.shown);

  const SearchGroup.empty() : total = 0, shown = const [];

  final int total;
  final List<T> shown;

  bool get isEmpty => total == 0;

  /// Des lignes sont masquées : il faut préciser la recherche.
  bool get truncated => total > shown.length;
}

/// Une personne trouvée et son solde net par devise (D2).
typedef PersonResult = ({Person person, List<Money> balance});

/// Résultat d'une recherche, groupé par type.
final class SearchResults {
  const SearchResults({
    this.transactions = const SearchGroup.empty(),
    this.debts = const SearchGroup.empty(),
    this.people = const SearchGroup.empty(),
  });

  final SearchGroup<TransactionWithCategory> transactions;
  final SearchGroup<DebtWithPerson> debts;
  final SearchGroup<PersonResult> people;

  bool get isEmpty => transactions.isEmpty && debts.isEmpty && people.isEmpty;
}

/// Cherche [query] dans [data] (étape 7.1, D2 à D4).
///
/// Fonction pure : [categoryName] donne le nom affiché d'une catégorie
/// (traduit pour une catégorie par défaut). Requête vide : aucun résultat.
/// L'ordre de [data] est conservé ; chaque groupe est plafonné à
/// [limit] lignes. Ne journalise rien et ne mémorise pas la requête (D7).
SearchResults searchIn(
  SearchData data,
  String query, {
  required String Function(Category category) categoryName,
  int limit = searchGroupLimit,
}) {
  if (searchTerms(query).isEmpty) return const SearchResults();

  final transactions = [
    for (final entry in data.transactions)
      if (matchesQuery(query, [
        entry.transaction.note,
        if (entry.category case final category?) categoryName(category),
        amountSearchText(
          entry.transaction.amount.minorUnits,
          entry.transaction.amount.currency.code,
        ),
        entry.transaction.amount.currency.code,
      ]))
        entry,
  ];

  final repaymentsByDebt = <String, List<Repayment>>{};
  for (final repayment in data.repayments) {
    (repaymentsByDebt[repayment.debtId] ??= []).add(repayment);
  }
  final debts = [
    for (final entry in data.debts)
      if (matchesQuery(query, [
        entry.debt.note,
        entry.person?.name,
        amountSearchText(
          entry.debt.amount.minorUnits,
          entry.debt.amount.currency.code,
        ),
        entry.debt.amount.currency.code,
        for (final repayment
            in repaymentsByDebt[entry.debt.id] ?? const <Repayment>[]) ...[
          repayment.note,
          amountSearchText(
            repayment.amount.minorUnits,
            repayment.amount.currency.code,
          ),
        ],
      ]))
        entry,
  ];

  final balances = balancesByPerson([for (final e in data.debts) e.asDebtRest]);
  final people = [
    for (final person in data.people)
      if (matchesQuery(query, [person.name, person.phone]))
        (person: person, balance: balances[person.id] ?? const <Money>[]),
  ];

  return SearchResults(
    transactions: _group(transactions, limit),
    debts: _group(debts, limit),
    people: _group(people, limit),
  );
}

SearchGroup<T> _group<T>(List<T> matches, int limit) =>
    SearchGroup(matches.length, List.unmodifiable(matches.take(limit)));
