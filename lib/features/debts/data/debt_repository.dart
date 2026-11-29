import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/money/money.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../people/data/person_repository.dart';
import '../../people/domain/person.dart';
import '../../transactions/domain/transaction.dart' show normalizeNote;
import '../domain/debt.dart';
import '../domain/debt_status.dart';
import '../domain/debt_totals.dart';

/// Une dette, sa personne (`null` si absente ou supprimée) et le total de
/// ses remboursements non supprimés (D2 de la phase 2.4).
typedef DebtWithPerson = ({Debt debt, Person? person, Money repaid});

/// Reste à payer d'une dette de la liste.
extension DebtWithPersonRemaining on DebtWithPerson {
  Money get rest => remaining(debt, [repaid]);

  /// Statut au jour [today] (D2 de la phase 2.5).
  DebtStatus statusOn(LocalDate today) => debtStatus(debt, repaid, today);
}

/// Totaux d'une liste de dettes au jour [today] (retards compris).
DebtTotals totalsOf(Iterable<DebtWithPerson> entries, LocalDate today) =>
    DebtTotals.of(
      entries.map(
        (e) => (rest: e.rest, overdue: e.statusOn(today) == DebtStatus.overdue),
      ),
    );

/// Accès aux dettes et créances stockées dans la base locale.
class DebtRepository {
  DebtRepository(this._db, this._now);

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Enregistre une dette ou une créance et la renvoie (D1 de la phase 2.2).
  ///
  /// Lève [ArgumentError] si le montant n'est pas positif ou si l'échéance
  /// précède la date (D7).
  Future<Debt> add({
    required DebtDirection direction,
    required String personId,
    required Money amount,
    required LocalDate date,
    LocalDate? dueDate,
    String? note,
  }) async {
    final debt = Debt(
      id: const Uuid().v4(),
      direction: direction,
      personId: personId,
      amount: amount,
      date: date,
      dueDate: dueDate,
      note: normalizeNote(note),
    );
    await _db
        .into(_db.debts)
        .insert(
          DebtsCompanion.insert(
            id: debt.id,
            updatedAt: _now().toUtc(),
            deviceId: await _db.deviceId(),
            direction: debt.direction,
            personId: debt.personId,
            amountMinor: debt.amount.minorUnits,
            currency: debt.amount.currency.code,
            date: debt.date,
            dueDate: Value(debt.dueDate),
            note: Value(debt.note),
          ),
        );
    return debt;
  }

  /// Dettes non supprimées avec leur personne et le total remboursé, la
  /// plus récente d'abord (date, dernière modification, `id`) (D2 de la
  /// phase 2.2, D2 de la phase 2.4).
  Stream<List<DebtWithPerson>> watchAll() =>
      _query().watch().map((rows) => rows.map(_read).toList());

  /// La dette non supprimée [id] avec sa personne et le total remboursé,
  /// ou `null`.
  Future<DebtWithPerson?> findById(String id) async {
    final row = await (_query()..where(_db.debts.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _read(row);
  }

  late final _repaidSum = _db.repayments.amountMinor.sum();

  /// Somme des remboursements non supprimés, par dette.
  late final _repaid = Subquery(
    _db.selectOnly(_db.repayments)
      ..addColumns([_db.repayments.debtId, _repaidSum])
      ..where(_db.repayments.deletedAt.isNull())
      ..groupBy([_db.repayments.debtId]),
    'repaid',
  );

  JoinedSelectStatement<HasResultSet, dynamic> _query() {
    final d = _db.debts;
    final p = _db.people;
    return _db.select(d).join([
        leftOuterJoin(p, p.id.equalsExp(d.personId) & p.deletedAt.isNull()),
        leftOuterJoin(
          _repaid,
          _repaid.ref(_db.repayments.debtId).equalsExp(d.id),
          useColumns: false,
        ),
      ])
      ..addColumns([_repaid.ref(_repaidSum)])
      ..where(d.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.desc(d.date),
        OrderingTerm.desc(d.updatedAt),
        OrderingTerm.desc(d.id),
      ]);
  }

  DebtWithPerson _read(TypedResult row) {
    final debt = toDomain(row.readTable(_db.debts));
    return (
      debt: debt,
      person: switch (row.readTableOrNull(_db.people)) {
        final person? => PersonRepository.toDomain(person),
        null => null,
      },
      repaid: Money(
        row.read(_repaid.ref(_repaidSum)) ?? 0,
        debt.amount.currency,
      ),
    );
  }

  /// Vrai si [personId] a au moins une dette non supprimée (D9).
  Future<bool> hasDebts(String personId) async {
    final row =
        await (_db.select(_db.debts)
              ..where((t) => t.personId.equals(personId) & t.deletedAt.isNull())
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  static Debt toDomain(DebtRow row) => Debt(
    id: row.id,
    direction: row.direction,
    personId: row.personId,
    amount: Money(row.amountMinor, Currency.fromCode(row.currency)),
    date: row.date,
    dueDate: row.dueDate,
    note: row.note,
  );
}

final debtRepositoryProvider = Provider<DebtRepository>(
  (ref) =>
      DebtRepository(ref.watch(appDatabaseProvider), ref.watch(clockProvider)),
);

/// Dettes non supprimées avec leur personne, en direct.
final debtsProvider = StreamProvider<List<DebtWithPerson>>(
  (ref) => ref.watch(debtRepositoryProvider).watchAll(),
);

/// Dettes d'un sens, dans l'ordre de [debtsProvider] (D5 de la phase 2.3).
final debtsByDirectionProvider =
    Provider.family<AsyncValue<List<DebtWithPerson>>, DebtDirection>(
      (ref, direction) => ref
          .watch(debtsProvider)
          .whenData(
            (debts) => [
              for (final entry in debts)
                if (entry.debt.direction == direction) entry,
            ],
          ),
    );

/// Sous-onglet choisi dans l'onglet Dettes, en mémoire (D2 de la phase
/// 2.3) : « Je dois » au démarrage.
class DebtTabNotifier extends Notifier<DebtDirection> {
  @override
  DebtDirection build() => DebtDirection.iOwe;

  void select(DebtDirection direction) => state = direction;
}

final debtTabProvider = NotifierProvider<DebtTabNotifier, DebtDirection>(
  DebtTabNotifier.new,
);
