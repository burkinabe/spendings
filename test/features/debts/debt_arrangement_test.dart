import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/domain/debt_arrangement.dart';

typedef Entry = ({Debt debt, Money repaid});

final today = LocalDate(2026, 11, 29);

/// Une dette de 1 000 XOF nommée [id], datée du 1er novembre, avec
/// l'échéance [due] (jour de novembre ou de décembre) et [repaid] remboursé.
Entry debt(String id, {LocalDate? due, int repaid = 0}) => (
  debt: Debt(
    id: id,
    direction: DebtDirection.iOwe,
    personId: 'p',
    amount: Money(1000, Currency.xof),
    date: LocalDate(2026, 11, 1),
    dueDate: due,
  ),
  repaid: Money(repaid, Currency.xof),
);

LocalDate nov(int day) => LocalDate(2026, 11, day);
LocalDate dec(int day) => LocalDate(2026, 12, day);

List<String> ids(
  List<Entry> entries, {
  DebtSort sort = DebtSort.recent,
  bool showSettled = false,
}) => arrangeDebts(
  entries,
  debtOf: (e) => e.debt,
  repaidOf: (e) => e.repaid,
  sort: sort,
  showSettled: showSettled,
  today: today,
).map((e) => e.debt.id).toList();

void main() {
  group('tri stocké', () {
    test('noms stockés et relecture', () {
      expect(DebtSort.recent.storedName, 'recent');
      expect(DebtSort.dueDate.storedName, 'due_date');
      for (final sort in DebtSort.values) {
        expect(DebtSort.fromStored(sort.storedName), sort);
      }
    });

    test('absent ou inconnu : null', () {
      expect(DebtSort.fromStored(null), isNull);
      expect(DebtSort.fromStored('amount'), isNull);
    });
  });

  group('masquage des soldées', () {
    final entries = [
      debt('a'),
      debt('soldée', repaid: 1000),
      debt('partielle', repaid: 400),
    ];

    test('masquées par défaut, l\'ordre reçu est gardé', () {
      expect(ids(entries), ['a', 'partielle']);
    });

    test('affichées sur demande, à leur place', () {
      expect(ids(entries, showSettled: true), ['a', 'soldée', 'partielle']);
    });

    test('liste vide, ou entièrement soldée', () {
      expect(ids([]), isEmpty);
      expect(ids([debt('x', repaid: 1000)]), isEmpty);
    });
  });

  group('tri par échéance', () {
    test('« Plus récentes » garde l\'ordre reçu', () {
      final entries = [
        debt('sans'),
        debt('dec', due: dec(5)),
        debt('nov', due: nov(2)),
      ];
      expect(ids(entries), ['sans', 'dec', 'nov']);
    });

    test('en retard, à venir, sans échéance, soldées', () {
      final entries = [
        debt('sans-1'),
        debt('soldée', due: nov(10), repaid: 1000),
        debt('à-venir-loin', due: dec(20)),
        debt('retard-récent', due: nov(20)),
        debt('sans-2'),
        debt('à-venir-proche', due: dec(1)),
        debt('retard-ancien', due: nov(5)),
      ];

      expect(ids(entries, sort: DebtSort.dueDate, showSettled: true), [
        'retard-ancien',
        'retard-récent',
        'à-venir-proche',
        'à-venir-loin',
        'sans-1',
        'sans-2',
        'soldée',
      ]);
      expect(ids(entries, sort: DebtSort.dueDate), isNot(contains('soldée')));
    });

    test('échéance aujourd\'hui : à venir ; hier : en retard', () {
      final entries = [
        debt('sans'),
        debt('aujourdhui', due: today),
        debt('demain', due: nov(30)),
        debt('hier', due: nov(28)),
      ];
      expect(ids(entries, sort: DebtSort.dueDate), [
        'hier',
        'aujourdhui',
        'demain',
        'sans',
      ]);
    });

    test('remboursée en partie : classée selon son échéance', () {
      final entries = [
        debt('sans'),
        debt('partielle-retard', due: nov(3), repaid: 500),
      ];
      expect(ids(entries, sort: DebtSort.dueDate), [
        'partielle-retard',
        'sans',
      ]);
    });

    test('égalités : l\'ordre reçu départage (tri stable)', () {
      final entries = [
        for (var i = 0; i < 20; i++) debt('même-$i', due: dec(3)),
        for (var i = 0; i < 20; i++) debt('soldée-$i', repaid: 1000),
      ];
      expect(ids(entries, sort: DebtSort.dueDate, showSettled: true), [
        for (var i = 0; i < 20; i++) 'même-$i',
        for (var i = 0; i < 20; i++) 'soldée-$i',
      ]);
    });

    test('résultat non modifiable', () {
      final arranged = arrangeDebts(
        [debt('a')],
        debtOf: (e) => e.debt,
        repaidOf: (e) => e.repaid,
        sort: DebtSort.dueDate,
        showSettled: false,
        today: today,
      );
      expect(() => arranged.add(debt('b')), throwsUnsupportedError);
    });
  });
}
