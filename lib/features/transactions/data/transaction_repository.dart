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
import '../domain/transaction_filter.dart';
import '../domain/transaction_summary.dart';

/// Total d'une catégorie dans une devise.
typedef CategoryTotal = ({String categoryId, Money total});

/// Revenus et dépenses d'un mois dans une devise.
typedef MonthlyTotal = ({YearMonth month, Money income, Money expense});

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
  ///
  /// Une transaction importée d'un SMS a la [source] `sms` et, si l'opérateur
  /// en donne une, sa référence [externalRef] (espaces autour retirés) ;
  /// une référence sans source `sms`, vide ou trop longue est refusée
  /// (D4 de la phase 4.1).
  Future<Transaction> addTransaction({
    required TransactionType type,
    required Money amount,
    required LocalDate date,
    required String categoryId,
    String? note,
    TransactionSource source = TransactionSource.manual,
    String? externalRef,
  }) async {
    final transaction = Transaction(
      id: const Uuid().v4(),
      type: type,
      amount: amount,
      date: date,
      categoryId: categoryId,
      note: normalizeNote(note),
      source: source,
      externalRef: externalRef?.trim(),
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

  /// La transaction active d'identifiant [id], ou `null` si elle n'existe
  /// pas ou a été supprimée.
  Future<Transaction?> findById(String id) async {
    final row = await (_db.select(
      _db.transactions,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
    return row == null ? null : toDomain(row);
  }

  /// Modifie la transaction active [id] ; renvoie `false` si elle n'existe
  /// plus (rien n'est alors écrit, D5 et D11 de la phase 1.5).
  ///
  /// La source et la référence opérateur ne changent jamais (D4 de la phase
  /// 4.1).
  Future<bool> updateTransaction({
    required String id,
    required TransactionType type,
    required Money amount,
    required LocalDate date,
    required String categoryId,
    String? note,
  }) {
    // Valide le montant comme à la création.
    Transaction(
      id: id,
      type: type,
      amount: amount,
      date: date,
      categoryId: categoryId,
    );
    return _change(
      id,
      deleted: false,
      (updatedAt, deviceId) => TransactionsCompanion(
        updatedAt: Value(updatedAt),
        deviceId: Value(deviceId),
        type: Value(type),
        amountMinor: Value(amount.minorUnits),
        currency: Value(amount.currency.code),
        date: Value(date),
        categoryId: Value(categoryId),
        note: Value(normalizeNote(note)),
      ),
    );
  }

  /// Supprime logiquement la transaction active [id] (*tombstone*) ;
  /// renvoie `false` si elle n'existe plus.
  Future<bool> delete(String id) => _change(
    id,
    deleted: false,
    (updatedAt, deviceId) => TransactionsCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      deletedAt: Value(updatedAt),
    ),
  );

  /// Annule la suppression de [id] ; renvoie `false` si la transaction n'est
  /// pas (ou plus) supprimée. La restauration est une modification plus
  /// récente que la suppression : elle l'emporte à la synchronisation.
  Future<bool> restore(String id) => _change(
    id,
    deleted: true,
    (updatedAt, deviceId) => TransactionsCompanion(
      updatedAt: Value(updatedAt),
      deviceId: Value(deviceId),
      deletedAt: const Value(null),
    ),
  );

  /// Applique [changes] à la ligne [id] si elle est supprimée ([deleted]) ou
  /// active, avec un `updatedAt` strictement plus récent que le précédent.
  Future<bool> _change(
    String id,
    TransactionsCompanion Function(DateTime updatedAt, String deviceId)
    changes, {
    required bool deleted,
  }) {
    return _db.transaction(() async {
      final t = _db.transactions;
      final row =
          await (_db.select(t)..where(
                (r) =>
                    r.id.equals(id) &
                    (deleted ? r.deletedAt.isNotNull() : r.deletedAt.isNull()),
              ))
              .getSingleOrNull();
      if (row == null) return false;
      final now = _now().toUtc();
      final updatedAt = now.isAfter(row.updatedAt)
          ? now
          : row.updatedAt.add(const Duration(milliseconds: 1));
      await (_db.update(t)..where((r) => r.id.equals(id))).write(
        changes(updatedAt, await _db.deviceId()),
      );
      return true;
    });
  }

  /// Les [limit] transactions actives les plus récentes, avec leur catégorie.
  ///
  /// Ordre total et stable : jour, puis dernière modification, puis `id`
  /// (décroissants). Augmenter [limit] étend la liste sans doublon ni trou.
  ///
  /// Seules les transactions qui passent [filter] sont lues (D3 de la phase
  /// 1.6).
  Stream<List<TransactionWithCategory>> watchPage({
    required int limit,
    TransactionFilter filter = TransactionFilter.none,
  }) {
    final t = _db.transactions;
    final query =
        _db.select(t).join([
            leftOuterJoin(
              _db.categories,
              _db.categories.id.equalsExp(t.categoryId),
            ),
          ])
          ..where(_matches(t, filter))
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
  /// transactions actives du jour qui passent [filter] (D4 de la phase 1.6).
  Stream<Map<LocalDate, List<Money>>> watchDailyTotals({
    required LocalDate from,
    TransactionFilter filter = TransactionFilter.none,
  }) {
    final where = _sqlWhere(filter);
    return _db
        .customSelect(
          'SELECT date, currency, '
          'SUM(CASE type WHEN ? THEN -amount_minor ELSE amount_minor END) '
          'AS total '
          'FROM transactions '
          'WHERE ${where.sql} AND date >= ? '
          'GROUP BY date, currency '
          'ORDER BY date DESC, currency',
          variables: [
            Variable.withString(TransactionType.expense.name),
            ...where.variables,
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

  /// Vrai, en direct, s'il existe au moins une transaction non supprimée
  /// (état vide de l'Accueil, D6 de la phase 3.1).
  Stream<bool> watchHasAny() => _db
      .customSelect(
        'SELECT EXISTS (SELECT 1 FROM transactions '
        'WHERE deleted_at IS NULL) AS has_any',
        readsFrom: {_db.transactions},
      )
      .watchSingle()
      .map((row) => row.read<bool>('has_any'))
      .distinct();

  /// Revenus, dépenses et solde de **toutes** les transactions actives qui
  /// passent [filter], une entrée par devise triée par code (D9 de la
  /// phase 1.6).
  Stream<List<CurrencySummary>> watchSummary(TransactionFilter filter) {
    final where = _sqlWhere(filter);
    return _db
        .customSelect(
          'SELECT currency, '
          'SUM(CASE type WHEN ? THEN amount_minor ELSE 0 END) AS income, '
          'SUM(CASE type WHEN ? THEN amount_minor ELSE 0 END) AS expense '
          'FROM transactions '
          'WHERE ${where.sql} '
          'GROUP BY currency '
          'ORDER BY currency',
          variables: [
            Variable.withString(TransactionType.income.name),
            Variable.withString(TransactionType.expense.name),
            ...where.variables,
          ],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              CurrencySummary(
                income: Money(
                  row.read<int>('income'),
                  Currency.fromCode(row.read<String>('currency')),
                ),
                expense: Money(
                  row.read<int>('expense'),
                  Currency.fromCode(row.read<String>('currency')),
                ),
              ),
          ],
        );
  }

  /// Total des dépenses actives de [month] par catégorie et par devise, en
  /// direct (D3 de la phase 3.3). Les devises ne sont jamais additionnées.
  Stream<List<CategoryTotal>> watchExpensesByCategory(YearMonth month) {
    final where = _sqlWhere(
      TransactionFilter(month: month, type: TransactionType.expense),
    );
    return _db
        .customSelect(
          'SELECT category_id, currency, SUM(amount_minor) AS total '
          'FROM transactions '
          'WHERE ${where.sql} '
          'GROUP BY category_id, currency '
          'ORDER BY category_id, currency',
          variables: where.variables,
          readsFrom: {_db.transactions},
        )
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              (
                categoryId: row.read<String>('category_id'),
                total: Money(
                  row.read<int>('total'),
                  Currency.fromCode(row.read<String>('currency')),
                ),
              ),
          ],
        );
  }

  /// Revenus et dépenses actifs de chaque mois de [from] à [to] inclus, par
  /// devise, en direct (D4 de la phase 3.4). Les mois sans transaction sont
  /// absents ; les devises ne sont jamais additionnées.
  Stream<List<MonthlyTotal>> watchMonthlyTotals(YearMonth from, YearMonth to) {
    return _db
        .customSelect(
          'SELECT substr(date, 1, 7) AS month, currency, '
          'SUM(CASE type WHEN ? THEN amount_minor ELSE 0 END) AS income, '
          'SUM(CASE type WHEN ? THEN amount_minor ELSE 0 END) AS expense '
          'FROM transactions '
          'WHERE deleted_at IS NULL AND date BETWEEN ? AND ? '
          'GROUP BY month, currency '
          'ORDER BY month, currency',
          variables: [
            Variable.withString(TransactionType.income.name),
            Variable.withString(TransactionType.expense.name),
            Variable.withString(from.firstDay.toIso()),
            Variable.withString(to.lastDay.toIso()),
          ],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map((rows) => [for (final row in rows) _monthlyTotal(row)]);
  }

  static MonthlyTotal _monthlyTotal(QueryRow row) {
    final month = row.read<String>('month'); // « 2026-11 »
    final currency = Currency.fromCode(row.read<String>('currency'));
    return (
      month: YearMonth(
        int.parse(month.substring(0, 4)),
        int.parse(month.substring(5)),
      ),
      income: Money(row.read<int>('income'), currency),
      expense: Money(row.read<int>('expense'), currency),
    );
  }

  /// Transactions actives qui passent [filter], pour les requêtes typées.
  Expression<bool> _matches($TransactionsTable t, TransactionFilter filter) {
    final month = filter.month;
    final type = filter.type;
    return [
      t.deletedAt.isNull(),
      if (month != null) ...[
        t.date.isBiggerOrEqualValue(month.firstDay.toIso()),
        t.date.isSmallerOrEqualValue(month.lastDay.toIso()),
      ],
      if (type != null) t.type.equals(type.name),
      if (filter.categoryIds.isNotEmpty) t.categoryId.isIn(filter.categoryIds),
    ].reduce((a, b) => a & b);
  }

  /// Même condition que [_matches], en SQL brut pour `customSelect`.
  ({String sql, List<Variable<Object>> variables}) _sqlWhere(
    TransactionFilter filter,
  ) {
    final month = filter.month;
    final type = filter.type;
    final ids = filter.categoryIds.toList();
    return (
      sql: [
        'deleted_at IS NULL',
        if (month != null) 'date BETWEEN ? AND ?',
        if (type != null) 'type = ?',
        if (ids.isNotEmpty)
          'category_id IN (${List.filled(ids.length, '?').join(', ')})',
      ].join(' AND '),
      variables: [
        if (month != null) ...[
          Variable.withString(month.firstDay.toIso()),
          Variable.withString(month.lastDay.toIso()),
        ],
        if (type != null) Variable.withString(type.name),
        for (final id in ids) Variable.withString(id),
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
