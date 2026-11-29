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

/// Une dette et sa personne (`null` si absente ou supprimée).
typedef DebtWithPerson = ({Debt debt, Person? person});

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

  /// Dettes non supprimées avec leur personne, la plus récente d'abord
  /// (date, dernière modification, `id`) (D2).
  Stream<List<DebtWithPerson>> watchAll() {
    final d = _db.debts;
    final p = _db.people;
    final query =
        _db.select(d).join([
            leftOuterJoin(p, p.id.equalsExp(d.personId) & p.deletedAt.isNull()),
          ])
          ..where(d.deletedAt.isNull())
          ..orderBy([
            OrderingTerm.desc(d.date),
            OrderingTerm.desc(d.updatedAt),
            OrderingTerm.desc(d.id),
          ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            debt: toDomain(row.readTable(d)),
            person: switch (row.readTableOrNull(p)) {
              final person? => PersonRepository.toDomain(person),
              null => null,
            },
          ),
      ],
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
