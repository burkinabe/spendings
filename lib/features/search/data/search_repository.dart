import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../categories/data/category_repository.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/data/repayment_repository.dart';
import '../../people/data/person_repository.dart';
import '../../transactions/data/transaction_repository.dart';
import '../domain/search_results.dart';

/// Charge en une fois les lignes actives que la recherche parcourt (étape
/// 7.1, D4 et D5). Lecture seule : ne modifie rien et ne journalise rien.
class SearchRepository {
  SearchRepository(this._db, this._debts, this._people);

  final AppDatabase _db;
  final DebtRepository _debts;
  final PersonRepository _people;

  Future<SearchData> load() async {
    final t = _db.transactions;
    final rows =
        await (_db.select(t).join([
                leftOuterJoin(
                  _db.categories,
                  _db.categories.id.equalsExp(t.categoryId),
                ),
              ])
              ..where(t.deletedAt.isNull())
              ..orderBy([
                OrderingTerm.desc(t.date),
                OrderingTerm.desc(t.updatedAt),
                OrderingTerm.desc(t.id),
              ]))
            .get();
    final transactions = [
      for (final row in rows)
        (
          transaction: TransactionRepository.toDomain(row.readTable(t)),
          category: switch (row.readTableOrNull(_db.categories)) {
            final category? => CategoryRepository.toDomain(category),
            null => null,
          },
        ),
    ];

    final repayments = [
      for (final row in await (_db.select(
        _db.repayments,
      )..where((r) => r.deletedAt.isNull())).get())
        RepaymentRepository.toDomain(row),
    ];

    return SearchData(
      transactions: transactions,
      debts: await _debts.listAll(),
      repayments: repayments,
      people: await _people.listAll(),
    );
  }
}

final searchRepositoryProvider = Provider<SearchRepository>(
  (ref) => SearchRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(debtRepositoryProvider),
    ref.watch(personRepositoryProvider),
  ),
);

/// Données de la recherche, chargées à l'ouverture de l'écran et libérées à
/// sa fermeture (D5). Une saisie ne relance jamais cette requête.
final searchDataProvider = FutureProvider.autoDispose<SearchData>(
  (ref) => ref.watch(searchRepositoryProvider).load(),
);

/// Requête saisie ; en mémoire seulement, jamais écrite ni journalisée (D7).
/// Remise à vide à la fermeture de l'écran.
class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String query) => state = query;
}

final searchQueryProvider =
    NotifierProvider.autoDispose<SearchQueryNotifier, String>(
      SearchQueryNotifier.new,
    );
