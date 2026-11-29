import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../categories/data/category_repository.dart';
import '../domain/transaction.dart';

/// Accès aux transactions stockées dans la base locale.
class TransactionRepository {
  TransactionRepository(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Enregistre une transaction ([type] : dépense ou revenu) saisie à la
  /// main et renvoie la transaction créée.
  ///
  /// Le type de la catégorie n'est pas vérifié ici : c'est le rôle du
  /// formulaire (D4 de la phase 1.4).
  Future<Transaction> addTransaction({
    required TransactionType type,
    required Money amount,
    required LocalDate date,
    required String categoryId,
    String? note,
  }) async {
    final transaction = Transaction(
      id: const Uuid().v4(),
      type: type,
      amount: amount,
      date: date,
      categoryId: categoryId,
      note: normalizeNote(note),
    );
    await _db
        .into(_db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: transaction.id,
            updatedAt: _now().toUtc(),
            deviceId: await _db.deviceId(),
            type: transaction.type,
            amountMinor: transaction.amount.minorUnits,
            currency: transaction.amount.currency.code,
            date: transaction.date,
            categoryId: transaction.categoryId,
            note: Value(transaction.note),
            source: Value(transaction.source),
            externalRef: Value(transaction.externalRef),
          ),
        );
    return transaction;
  }

  /// Les [limit] transactions actives les plus récentes, avec leur catégorie.
  ///
  /// Ordre total et stable : jour, puis dernière modification, puis `id`
  /// (décroissants). Augmenter [limit] étend la liste sans doublon ni trou.
  Stream<List<TransactionWithCategory>> watchPage({required int limit}) {
    final t = _db.transactions;
    final query =
        _db.select(t).join([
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
          ])
          ..limit(limit);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            transaction: toDomain(row.readTable(t)),
            category: switch (row.readTableOrNull(_db.categories)) {
              final category? => CategoryRepository.toDomain(category),
              null => null,
            },
          ),
      ],
    );
  }

  /// Total net signé de chaque jour à partir de [from] inclus, par devise
  /// (revenus positifs, dépenses négatives), calculé sur toutes les
  /// transactions actives du jour.
  Stream<Map<LocalDate, List<Money>>> watchDailyTotals({
    required LocalDate from,
  }) {
    return _db
        .customSelect(
          'SELECT date, currency, '
          'SUM(CASE type WHEN ? THEN -amount_minor ELSE amount_minor END) '
          'AS total '
          'FROM transactions '
          'WHERE deleted_at IS NULL AND date >= ? '
          'GROUP BY date, currency '
          'ORDER BY date DESC, currency',
          variables: [
            Variable.withString(TransactionType.expense.name),
            Variable.withString(from.toIso()),
          ],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map((rows) {
          final totals = <LocalDate, List<Money>>{};
          for (final row in rows) {
            totals
                .putIfAbsent(
                  LocalDate.parse(row.read<String>('date')),
                  () => [],
                )
                .add(
                  Money(
                    row.read<int>('total'),
                    Currency.fromCode(row.read<String>('currency')),
                  ),
                );
          }
          return totals;
        });
  }

  /// Convertit une ligne de la base en [Transaction].
  static Transaction toDomain(TransactionRow row) => Transaction(
    id: row.id,
    type: row.type,
    amount: Money(row.amountMinor, Currency.fromCode(row.currency)),
    date: row.date,
    categoryId: row.categoryId,
    note: row.note,
    source: row.source,
    externalRef: row.externalRef,
  );
}

final transactionRepositoryProvider = Provider<TransactionRepository>(
  (ref) => TransactionRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  ),
);
