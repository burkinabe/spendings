import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/domain/person.dart';
import 'package:spendings/features/reminders/domain/due_reminders.dart';

typedef _Entry = ({Debt debt, Person? person, Money repaid});

final _now = DateTime(2026, 12, 10, 8);

_Entry _debt(
  String id, {
  LocalDate? due,
  int amount = 5000,
  int repaid = 0,
  DebtDirection direction = DebtDirection.owedToMe,
  Person? person = const Person(id: 'p', name: 'Awa'),
}) => (
  debt: Debt(
    id: id,
    direction: direction,
    personId: 'p',
    amount: Money(amount, Currency.xof),
    date: LocalDate(2026, 11, 1),
    dueDate: due,
  ),
  person: person,
  repaid: Money(repaid, Currency.xof),
);

List<DueReminder> _run(List<_Entry> debts, {DateTime? now, int? limit}) =>
    computeDueReminders(
      debts,
      now ?? _now,
      limit: limit ?? maxPendingReminders,
    );

void main() {
  group('computeDueReminders', () {
    test('échéance dans 10 jours : J-3 et J à 9 h', () {
      final result = _run([_debt('a', due: LocalDate(2026, 12, 20))]);
      expect(result.map((r) => r.kind), [
        ReminderKind.soon,
        ReminderKind.today,
      ]);
      expect(result.map((r) => r.at), [
        DateTime(2026, 12, 17, 9),
        DateTime(2026, 12, 20, 9),
      ]);
    });

    test('J-3 le mois précédent', () {
      final result = _run([_debt('a', due: LocalDate(2027, 1, 2))]);
      expect(result.first.at, DateTime(2026, 12, 30, 9));
    });

    test('échéance dans 2 jours : seul le rappel du jour', () {
      final result = _run([_debt('a', due: LocalDate(2026, 12, 12))]);
      expect(result.map((r) => r.kind), [ReminderKind.today]);
    });

    test('échéance aujourd’hui avant 9 h : rappel du jour', () {
      final result = _run([_debt('a', due: LocalDate(2026, 12, 10))]);
      expect(result.map((r) => r.kind), [ReminderKind.today]);
      expect(result.single.at, DateTime(2026, 12, 10, 9));
    });

    test('échéance aujourd’hui après 9 h, ou passée : rien', () {
      final late = DateTime(2026, 12, 10, 9, 30);
      expect(
        _run([_debt('a', due: LocalDate(2026, 12, 10))], now: late),
        isEmpty,
      );
      expect(_run([_debt('a', due: LocalDate(2026, 12, 9))]), isEmpty);
    });

    test('9 h pile : le rappel n’est plus à venir', () {
      final nine = DateTime(2026, 12, 10, 9);
      expect(
        _run([_debt('a', due: LocalDate(2026, 12, 10))], now: nine),
        isEmpty,
      );
    });

    test('dette soldée, sans échéance : rien', () {
      expect(
        _run([
          _debt('a', due: LocalDate(2026, 12, 20), repaid: 5000),
          _debt('b', due: LocalDate(2026, 12, 20), repaid: 6000),
          _debt('c'),
        ]),
        isEmpty,
      );
    });

    test('remboursement partiel : rappelée', () {
      expect(
        _run([_debt('a', due: LocalDate(2026, 12, 20), repaid: 4999)]),
        hasLength(2),
      );
    });

    test('contenu : sens et personne, pas de montant', () {
      final result = _run([
        _debt('a', due: LocalDate(2026, 12, 20), direction: DebtDirection.iOwe),
        _debt('b', due: LocalDate(2026, 12, 20), person: null),
      ]);
      expect(result.first.direction, DebtDirection.iOwe);
      expect(result.first.personName, 'Awa');
      expect(result.firstWhere((r) => r.debtId == 'b').personName, isNull);
    });

    test('tri chronologique, puis par dette', () {
      final result = _run([
        _debt('b', due: LocalDate(2026, 12, 20)),
        _debt('a', due: LocalDate(2026, 12, 14)),
        _debt('c', due: LocalDate(2026, 12, 20)),
      ]);
      final times = result.map((r) => r.at).toList();
      expect([...times]..sort(), times);
      // a (14) : J-3 le 11 ; b et c (20) : J-3 le 17 ; puis les jours J.
      expect(result.map((r) => '${r.debtId}${r.kind.name}'), [
        'asoon',
        'atoday',
        'bsoon',
        'csoon',
        'btoday',
        'ctoday',
      ]);
    });

    test('plafond : les plus proches d’abord', () {
      final debts = [
        for (var i = 0; i < 40; i++)
          _debt(
            'd${i.toString().padLeft(2, '0')}',
            due: LocalDate(2026, 12, 11 + i % 5),
          ),
      ];
      final all = _run(debts, limit: 1000);
      final capped = _run(debts);
      expect(capped, hasLength(maxPendingReminders));
      expect(capped, all.sublist(0, maxPendingReminders));
    });

    test('idempotent', () {
      final debts = [_debt('a', due: LocalDate(2026, 12, 20))];
      expect(_run(debts), _run(debts));
    });
  });

  group('notificationIdFor', () {
    test('stable, 31 bits, distinct par type', () {
      const id = 'f47ac10b-58cc-4372-a567-0e02b2c3d479';
      final soon = notificationIdFor(id, ReminderKind.soon);
      final today = notificationIdFor(id, ReminderKind.today);
      expect(soon, notificationIdFor(id, ReminderKind.soon));
      expect(soon, isNot(today));
      expect(soon, inInclusiveRange(0, 0x7fffffff));
      expect(today, inInclusiveRange(0, 0x7fffffff));
      expect(soon.isEven, isTrue);
      expect(today.isOdd, isTrue);
    });

    test('pas de collision sur 2000 identifiants', () {
      final ids = <int>{};
      for (var i = 0; i < 2000; i++) {
        ids
          ..add(notificationIdFor('debt-$i', ReminderKind.soon))
          ..add(notificationIdFor('debt-$i', ReminderKind.today));
      }
      expect(ids, hasLength(4000));
    });
  });
}
