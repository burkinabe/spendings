import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../categories/data/category_repository.dart';
import '../../categories/domain/category.dart';
import '../domain/transaction.dart';

/// Une transaction avec sa catégorie (`null` si introuvable localement).
typedef TransactionWithCategory = ({
  Transaction transaction,
  Category? category,
});

/// Accès aux transactions stockées dans la base locale.
class TransactionRepository {
  TransactionRepository(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Enregistre une dépense saisie à la main et renvoie la transaction créée.
  Future<Transaction> addExpense({
    required Money amount,
    required LocalDate date,
    required String categoryId,
    String? note,
  }) async {
    final transaction = Transaction(
      id: const Uuid().v4(),
      type: TransactionType.expense,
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

  /// Transactions actives, de la plus récente à la plus ancienne (jour, puis
  /// dernière modification), avec leur catégorie.
  Stream<List<TransactionWithCategory>> watchRecent({int limit = 50}) {
    final query =
        _db.select(_db.transactions).join([
            leftOuterJoin(
              _db.categories,
              _db.categories.id.equalsExp(_db.transactions.categoryId),
            ),
          ])
          ..where(_db.transactions.deletedAt.isNull())
          ..orderBy([
            OrderingTerm.desc(_db.transactions.date),
            OrderingTerm.desc(_db.transactions.updatedAt),
          ])
          ..limit(limit);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            transaction: toDomain(row.readTable(_db.transactions)),
            category: switch (row.readTableOrNull(_db.categories)) {
              final category? => CategoryRepository.toDomain(category),
              null => null,
            },
          ),
      ],
    );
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

/// Dernières transactions avec leur catégorie, mises à jour en direct.
final recentTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>(
      (ref) => ref.watch(transactionRepositoryProvider).watchRecent(),
    );
