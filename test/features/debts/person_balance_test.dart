import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/domain/debt_totals.dart';
import 'package:spendings/features/debts/domain/person_balance.dart';

const ali = 'ali';
const awa = 'awa';

var _seq = 0;

/// Une dette de [minor] avec ses [repaid], et son reste calculé comme dans
/// l'application.
DebtRest entry(
  DebtDirection direction,
  int minor, {
  String person = ali,
  Currency currency = Currency.xof,
  List<int> repaid = const [],
}) {
  final debt = Debt(
    id: 'd${_seq++}',
    direction: direction,
    personId: person,
    amount: Money(minor, currency),
    date: LocalDate(2026, 11, 20),
  );
  return (
    debt: debt,
    rest: remaining(debt, [for (final r in repaid) Money(r, currency)]),
  );
}

DebtRest owedToMe(
  int minor, {
  String person = ali,
  Currency currency = Currency.xof,
  List<int> repaid = const [],
}) => entry(
  DebtDirection.owedToMe,
  minor,
  person: person,
  currency: currency,
  repaid: repaid,
);

DebtRest iOwe(
  int minor, {
  String person = ali,
  Currency currency = Currency.xof,
  List<int> repaid = const [],
}) => entry(
  DebtDirection.iOwe,
  minor,
  person: person,
  currency: currency,
  repaid: repaid,
);

Money xof(int minor) => Money(minor, Currency.xof);

void main() {
  group('solde net d\'une personne', () {
    test('aucune dette : quitte', () {
      expect(personBalance([]), isEmpty);
    });

    test('créance seule : la personne me doit (positif)', () {
      expect(personBalance([owedToMe(15000)]), [xof(15000)]);
    });

    test('dette seule : je lui dois (négatif)', () {
      expect(personBalance([iOwe(5000)]), [xof(-5000)]);
    });

    test('dette et créance : différence des restes', () {
      expect(personBalance([owedToMe(15000), iOwe(5000)]), [xof(10000)]);
    });

    test('dette et créance qui s\'annulent : quitte', () {
      expect(personBalance([owedToMe(5000), iOwe(5000)]), isEmpty);
    });

    test('remboursements partiels : seul le reste compte', () {
      expect(
        personBalance([
          owedToMe(15000, repaid: [5000, 2500]),
          iOwe(4000, repaid: [1000]),
        ]),
        [xof(7500 - 3000)],
      );
    });

    test('dette soldée : compte pour 0', () {
      expect(
        personBalance([
          owedToMe(15000, repaid: [15000]),
        ]),
        isEmpty,
      );
      expect(
        personBalance([
          iOwe(3000, repaid: [3000]),
          owedToMe(2000),
        ]),
        [xof(2000)],
      );
    });

    test('trop-perçu plafonné à 0, dans les deux sens', () {
      expect(
        personBalance([
          owedToMe(1000, repaid: [1500]),
        ]),
        isEmpty,
      );
      expect(
        personBalance([
          iOwe(1000, repaid: [1500]),
          owedToMe(2000),
        ]),
        [xof(2000)],
      );
      expect(
        personBalance([
          owedToMe(1000, repaid: [1500]),
          iOwe(2000),
        ]),
        [xof(-2000)],
      );
    });

    test('devises jamais additionnées, ordre de première apparition', () {
      expect(
        personBalance([
          iOwe(2050, currency: Currency.eur),
          owedToMe(10000),
          owedToMe(500, currency: Currency.eur),
          iOwe(4000),
        ]),
        [Money(-1550, Currency.eur), xof(6000)],
      );
    });

    test('une devise à 0 est omise, les autres restent', () {
      expect(
        personBalance([
          owedToMe(1000),
          iOwe(1000),
          owedToMe(300, currency: Currency.usd),
        ]),
        [Money(300, Currency.usd)],
      );
    });

    test('résultat non modifiable', () {
      final balance = personBalance([owedToMe(1000)]);
      expect(() => balance.add(xof(1)), throwsUnsupportedError);
    });
  });

  group('soldes par personne', () {
    test('aucune dette : aucune personne', () {
      expect(balancesByPerson([]), isEmpty);
    });

    test('chaque personne a son propre solde', () {
      final balances = balancesByPerson([
        owedToMe(15000, person: ali),
        iOwe(5000, person: awa),
        iOwe(2000, person: ali),
        owedToMe(1000, person: awa, currency: Currency.eur),
      ]);

      expect(balances.keys, unorderedEquals([ali, awa]));
      expect(balances[ali], [xof(13000)]);
      expect(balances[awa], [xof(-5000), Money(1000, Currency.eur)]);
    });

    test('personne quitte : présente avec un solde vide', () {
      final balances = balancesByPerson([
        owedToMe(5000, person: ali, repaid: [5000]),
        iOwe(1000, person: awa),
      ]);

      expect(balances[ali], isEmpty);
      expect(balances[awa], [xof(-1000)]);
    });
  });
}
