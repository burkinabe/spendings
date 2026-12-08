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
import '../../settings/data/settings_repository.dart';
import '../../transactions/domain/transaction.dart' show normalizeNote;
import '../domain/debt.dart';
import '../domain/debt_arrangement.dart';
import '../domain/debt_status.dart';
import '../domain/debt_totals.dart';
import '../domain/person_balance.dart';

/// Une dette, sa personne (`null` si absente ou supprimée) et le total de
/// ses remboursements non supprimés (D2 de la phase 2.4).
typedef DebtWithPerson = ({Debt debt, Person? person, Money repaid});

/// Reste à payer d'une dette de la liste.
extension DebtWithPersonRemaining on DebtWithPerson {
  Money get rest => remaining(debt, [repaid]);

  /// Statut au jour [today] (D2 de la phase 2.5).
  DebtStatus statusOn(LocalDate today) => debtStatus(debt, repaid, today);

  /// La dette et son reste, pour le solde par personne (phase 2.7).
  DebtRest get asDebtRest => (debt: debt, rest: rest);
}

/// Totaux d'une liste de dettes au jour [today] (retards compris).
DebtTotals totalsOf(Iterable<DebtWithPerson> entries, LocalDate today) =>
    DebtTotals.of(
      entries.map(
        (e) => (rest: e.rest, overdue: e.statusOn(today) == DebtStatus.overdue),
      ),
    );

/// Raison d'une modification de dette refusée (D7 de la phase 2.6).
enum DebtUpdateRefusal {
  /// La dette n'existe pas ou a été supprimée.
  debtGone,

  /// Le montant serait inférieur au déjà remboursé.
  belowRepaid,

  /// La devise changerait alors que des remboursements existent.
  currencyLocked,

  /// La date serait après le premier remboursement.
  dateAfterFirstRepayment,
}

/// Modification refusée ; rien n'a été écrit.
final class DebtUpdateRefused implements Exception {
  const DebtUpdateRefused(this.reason);

  final DebtUpdateRefusal reason;

  @override
  String toString() => 'DebtUpdateRefused(${reason.name})';
}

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

  /// Comme [watchAll], en lecture simple (la recherche, étape 7.1) : le
  /// premier événement d'un flux Drift n'arrive jamais sous l'horloge
  /// simulée des tests de widgets.
  Future<List<DebtWithPerson>> listAll() async =>
      (await _query().get()).map(_read).toList();

  /// La dette non supprimée [id] avec sa personne et le total remboursé,
  /// ou `null`.
  Future<DebtWithPerson?> findById(String id) async {
    final row = await (_query()..where(_db.debts.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _read(row);
  }

  /// La dette non supprimée [id] en direct (détail, D2 de la phase 2.6).
  Stream<DebtWithPerson?> watchById(String id) =>
      (_query()..where(_db.debts.id.equals(id))).watchSingleOrNull().map(
        (row) => row == null ? null : _read(row),
      );

  /// Jour du premier remboursement actif de [debtId], ou `null`.
  Future<LocalDate?> firstRepaymentDate(String debtId) async {
    final row = await _db
        .customSelect(
          'SELECT MIN(date) AS first FROM repayments '
          'WHERE debt_id = ? AND deleted_at IS NULL',
          variables: [Variable.withString(debtId)],
          readsFrom: {_db.repayments},
        )
        .getSingle();
    final first = row.readNullable<String>('first');
    return first == null ? null : LocalDate.parse(first);
  }

  /// Modifie la dette active [id] (D6 et D7 de la phase 2.6).
  ///
  /// Dans une transaction : si des remboursements existent, le montant doit
  /// rester au moins égal au déjà remboursé, la devise ne change pas et la
  /// date ne dépasse pas le premier remboursement. Sinon lève
  /// [DebtUpdateRefused] sans rien écrire. Lève [ArgumentError] si le
  /// montant n'est pas positif ou si l'échéance précède la date.
  Future<void> update({
    required String id,
    required DebtDirection direction,
    required String personId,
    required Money amount,
    required LocalDate date,
    LocalDate? dueDate,
    String? note,
  }) {
    final debt = Debt(
      id: id,
      direction: direction,
      personId: personId,
      amount: amount,
      date: date,
      dueDate: dueDate,
      note: normalizeNote(note),
    );
    return _db.transaction(() async {
      final current = await findById(id);
      if (current == null) {
        throw const DebtUpdateRefused(DebtUpdateRefusal.debtGone);
      }
      if (current.repaid.isPositive) {
        if (amount.currency != current.debt.amount.currency) {
          throw const DebtUpdateRefused(DebtUpdateRefusal.currencyLocked);
        }
        if (amount < current.repaid) {
          throw const DebtUpdateRefused(DebtUpdateRefusal.belowRepaid);
        }
        final first = await firstRepaymentDate(id);
        if (first != null && date.isAfter(first)) {
          throw const DebtUpdateRefused(
            DebtUpdateRefusal.dateAfterFirstRepayment,
          );
        }
      }
      final row = await (_db.select(
        _db.debts,
      )..where((t) => t.id.equals(id))).getSingle();
      final updatedAt = _after([row.updatedAt]);
      await (_db.update(_db.debts)..where((t) => t.id.equals(id))).write(
        DebtsCompanion(
          updatedAt: Value(updatedAt),
          deviceId: Value(await _db.deviceId()),
          direction: Value(debt.direction),
          personId: Value(debt.personId),
          amountMinor: Value(debt.amount.minorUnits),
          currency: Value(debt.amount.currency.code),
          date: Value(debt.date),
          dueDate: Value(debt.dueDate),
          note: Value(debt.note),
        ),
      );
    });
  }

  /// Supprime logiquement la dette active [id] **et ses remboursements
  /// actifs**, avec le même `deleted_at` (D8 de la phase 2.6) ; `false` si
  /// elle n'existe pas ou plus.
  Future<bool> delete(String id) {
    return _db.transaction(() async {
      final debt =
          await (_db.select(_db.debts)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
              .getSingleOrNull();
      if (debt == null) return false;
      // Tous ses remboursements, supprimés compris : le `deleted_at` commun
      // doit être plus récent que chacun, pour ne jamais se confondre avec
      // celui d'un remboursement supprimé avant (D8).
      final repayments = await (_db.select(
        _db.repayments,
      )..where((t) => t.debtId.equals(id))).get();
      final stamp = _after([
        debt.updatedAt,
        for (final r in repayments) r.updatedAt,
      ]);
      final deviceId = await _db.deviceId();
      await (_db.update(_db.debts)..where((t) => t.id.equals(id))).write(
        DebtsCompanion(
          updatedAt: Value(stamp),
          deviceId: Value(deviceId),
          deletedAt: Value(stamp),
        ),
      );
      await (_db.update(
        _db.repayments,
      )..where((t) => t.debtId.equals(id) & t.deletedAt.isNull())).write(
        RepaymentsCompanion(
          updatedAt: Value(stamp),
          deviceId: Value(deviceId),
          deletedAt: Value(stamp),
        ),
      );
      return true;
    });
  }

  /// Annule la suppression de la dette [id] : la restaure avec les
  /// remboursements supprimés **en même temps qu'elle** (même `deleted_at`),
  /// pas ceux supprimés avant (D8) ; `false` si elle n'est pas supprimée.
  Future<bool> restore(String id) {
    return _db.transaction(() async {
      final debt =
          await (_db.select(_db.debts)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNotNull()))
              .getSingleOrNull();
      if (debt == null) return false;
      final deletedAt = debt.deletedAt!;
      final cascade =
          await (_db.select(_db.repayments)..where(
                (t) => t.debtId.equals(id) & t.deletedAt.equals(deletedAt),
              ))
              .get();
      final stamp = _after([
        debt.updatedAt,
        for (final r in cascade) r.updatedAt,
      ]);
      final deviceId = await _db.deviceId();
      await (_db.update(_db.debts)..where((t) => t.id.equals(id))).write(
        DebtsCompanion(
          updatedAt: Value(stamp),
          deviceId: Value(deviceId),
          deletedAt: const Value(null),
        ),
      );
      await (_db.update(_db.repayments)
            ..where((t) => t.debtId.equals(id) & t.deletedAt.equals(deletedAt)))
          .write(
            RepaymentsCompanion(
              updatedAt: Value(stamp),
              deviceId: Value(deviceId),
              deletedAt: const Value(null),
            ),
          );
      return true;
    });
  }

  /// Horodatage strictement plus récent que tous les [previous] (D9).
  DateTime _after(Iterable<DateTime> previous) {
    final latest = previous.reduce((a, b) => a.isAfter(b) ? a : b);
    final now = _now().toUtc();
    return now.isAfter(latest)
        ? now
        : latest.add(const Duration(milliseconds: 1));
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

/// Une dette en direct, pour son détail (`null` si absente ou supprimée).
final debtByIdProvider = StreamProvider.family<DebtWithPerson?, String>(
  (ref, id) => ref.watch(debtRepositoryProvider).watchById(id),
);

/// Toutes les dettes d'un sens, soldées comprises, dans l'ordre de
/// [debtsProvider] (D5 de la phase 2.3).
final allDebtsByDirectionProvider =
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

/// Dettes d'un sens à afficher : soldées masquées ou non, triées selon le
/// réglage (D1, D3 à D5 de la phase 2.8). En chargement tant que les
/// réglages ne sont pas lus, pour ne pas afficher un instant le mauvais
/// ordre.
final debtsByDirectionProvider =
    Provider.family<AsyncValue<List<DebtWithPerson>>, DebtDirection>((
      ref,
      direction,
    ) {
      final debts = ref.watch(allDebtsByDirectionProvider(direction));
      final showSettled = ref.watch(debtsShowSettledProvider);
      final sort = ref.watch(debtsSortProvider);
      final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
      for (final setting in [showSettled, sort]) {
        if (setting case AsyncError(:final error, :final stackTrace)) {
          return AsyncError(error, stackTrace);
        }
      }
      if ((showSettled.value, sort.value) case (final show?, final order?)) {
        return debts.whenData(
          (entries) => arrangeDebts(
            entries,
            debtOf: (e) => e.debt,
            repaidOf: (e) => e.repaid,
            sort: order,
            showSettled: show,
            today: today,
          ),
        );
      }
      return const AsyncLoading();
    });

/// Soldes nets de toutes les personnes par `personId`, en direct (D5 et D8
/// de la phase 2.7). Une personne absente de la table est quitte.
final personBalancesProvider = Provider<AsyncValue<Map<String, List<Money>>>>(
  (ref) => ref
      .watch(debtsProvider)
      .whenData((debts) => balancesByPerson(debts.map((e) => e.asDebtRest))),
);

/// Dettes non supprimées d'une personne, dans l'ordre de [debtsProvider]
/// (D6 de la phase 2.7).
final debtsForPersonProvider =
    Provider.family<AsyncValue<List<DebtWithPerson>>, String>(
      (ref, personId) => ref
          .watch(debtsProvider)
          .whenData(
            (debts) => [
              for (final entry in debts)
                if (entry.debt.personId == personId) entry,
            ],
          ),
    );

/// Solde net d'une personne, en direct ; vide si elle est quitte (D1–D4 de
/// la phase 2.7).
final personBalanceProvider = Provider.family<AsyncValue<List<Money>>, String>(
  (ref, personId) => ref
      .watch(debtsForPersonProvider(personId))
      .whenData((debts) => personBalance(debts.map((e) => e.asDebtRest))),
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
