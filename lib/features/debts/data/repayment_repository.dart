import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../transactions/domain/transaction.dart' show normalizeNote;
import '../domain/repayment.dart';
import 'debt_repository.dart';

/// Raison d'un remboursement refusé (D5, D6 et D9 de la phase 2.4).
enum RepaymentRefusal {
  /// La dette n'existe pas ou a été supprimée.
  debtGone,

  /// Le montant n'est pas positif ou n'est pas dans la devise de la dette.
  invalidAmount,

  /// Le montant dépasse le reste à payer.
  exceedsRemaining,

  /// La date précède la dette ou dépasse aujourd'hui.
  invalidDate,
}

/// Remboursement refusé ; rien n'a été écrit.
final class RepaymentRefused implements Exception {
  const RepaymentRefused(this.reason);

  final RepaymentRefusal reason;

  @override
  String toString() => 'RepaymentRefused(${reason.name})';
}

/// Accès aux remboursements stockés dans la base locale.
class RepaymentRepository {
  RepaymentRepository(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  late final _debts = DebtRepository(_db, _now);

  /// Enregistre un remboursement de la dette [debtId] et le renvoie.
  ///
  /// Dans une transaction SQL : la dette doit exister, [amount] être positif
  /// et dans sa devise, au plus le reste à payer, et [date] entre le jour de
  /// la dette et aujourd'hui. Sinon lève [RepaymentRefused] sans rien écrire.
  Future<Repayment> add({
    required String debtId,
    required Money amount,
    required LocalDate date,
    String? note,
  }) {
    return _db.transaction(() async {
      final entry = await _debts.findById(debtId);
      if (entry == null) {
        throw const RepaymentRefused(RepaymentRefusal.debtGone);
      }
      final debt = entry.debt;
      if (!amount.isPositive || amount.currency != debt.amount.currency) {
        throw const RepaymentRefused(RepaymentRefusal.invalidAmount);
      }
      if (amount > entry.rest) {
        throw const RepaymentRefused(RepaymentRefusal.exceedsRemaining);
      }
      final today = LocalDate.fromDateTime(_now());
      if (date.isBefore(debt.date) || date.isAfter(today)) {
        throw const RepaymentRefused(RepaymentRefusal.invalidDate);
      }
      final repayment = Repayment(
        id: const Uuid().v4(),
        debtId: debtId,
        amount: amount,
        date: date,
        note: normalizeNote(note),
      );
      await _db
          .into(_db.repayments)
          .insert(
            RepaymentsCompanion.insert(
              id: repayment.id,
              updatedAt: _now().toUtc(),
              deviceId: await _db.deviceId(),
              debtId: debtId,
              amountMinor: amount.minorUnits,
              currency: amount.currency.code,
              date: date,
              note: Value(repayment.note),
            ),
          );
      return repayment;
    });
  }

  /// Supprime logiquement le remboursement actif [id] (« Annuler », D8) ;
  /// `false` s'il n'existe pas ou plus.
  Future<bool> delete(String id) {
    return _db.transaction(() async {
      final r = _db.repayments;
      final row =
          await (_db.select(r)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
              .getSingleOrNull();
      if (row == null) return false;
      final now = _now().toUtc();
      final updatedAt = now.isAfter(row.updatedAt)
          ? now
          : row.updatedAt.add(const Duration(milliseconds: 1));
      await (_db.update(r)..where((t) => t.id.equals(id))).write(
        RepaymentsCompanion(
          updatedAt: Value(updatedAt),
          deviceId: Value(await _db.deviceId()),
          deletedAt: Value(updatedAt),
        ),
      );
      return true;
    });
  }

  /// Annule la suppression du remboursement [id] (D5 de la phase 2.6).
  ///
  /// `false` s'il n'est pas supprimé ou si sa dette n'existe plus ; lève
  /// [RepaymentRefused] (`exceedsRemaining`) si le restaurer ferait
  /// dépasser le reste à payer.
  Future<bool> restore(String id) {
    return _db.transaction(() async {
      final r = _db.repayments;
      final row =
          await (_db.select(r)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNotNull()))
              .getSingleOrNull();
      if (row == null) return false;
      final entry = await _debts.findById(row.debtId);
      if (entry == null) return false;
      if (row.amountMinor > entry.rest.minorUnits) {
        throw const RepaymentRefused(RepaymentRefusal.exceedsRemaining);
      }
      final now = _now().toUtc();
      final updatedAt = now.isAfter(row.updatedAt)
          ? now
          : row.updatedAt.add(const Duration(milliseconds: 1));
      await (_db.update(r)..where((t) => t.id.equals(id))).write(
        RepaymentsCompanion(
          updatedAt: Value(updatedAt),
          deviceId: Value(await _db.deviceId()),
          deletedAt: const Value(null),
        ),
      );
      return true;
    });
  }

  /// Remboursements actifs de [debtId], le plus récent d'abord (date, puis
  /// dernière modification) (D4 de la phase 2.6).
  Stream<List<Repayment>> watchForDebt(String debtId) {
    final query = _db.select(_db.repayments)
      ..where((t) => t.debtId.equals(debtId) & t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.date),
        (t) => OrderingTerm.desc(t.updatedAt),
        (t) => OrderingTerm.desc(t.id),
      ]);
    return query.watch().map((rows) => rows.map(toDomain).toList());
  }

  static Repayment toDomain(RepaymentRow row) => Repayment(
    id: row.id,
    debtId: row.debtId,
    amount: Money(row.amountMinor, Currency.fromCode(row.currency)),
    date: row.date,
    note: row.note,
  );
}

final repaymentRepositoryProvider = Provider<RepaymentRepository>(
  (ref) => RepaymentRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  ),
);

/// Remboursements actifs d'une dette, en direct.
final repaymentsForDebtProvider =
    StreamProvider.family<List<Repayment>, String>(
      (ref, debtId) =>
          ref.watch(repaymentRepositoryProvider).watchForDebt(debtId),
    );
