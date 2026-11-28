import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/money/money.dart';

/// Les formats français utilisent des espaces insécables (U+00A0, U+202F).
String plainSpaces(String text) => text.replaceAll(RegExp('[  ]'), ' ');

void main() {
  const xof = Currency.xof;
  const eur = Currency.eur;

  group('Currency', () {
    test('connaît le nombre de décimales', () {
      expect(xof.decimalDigits, 0);
      expect(xof.minorPerMajor, 1);
      expect(eur.decimalDigits, 2);
      expect(eur.minorPerMajor, 100);
    });

    test('fromCode est insensible à la casse et refuse les inconnues', () {
      expect(Currency.fromCode('xof'), xof);
      expect(() => Currency.fromCode('ABC'), throwsArgumentError);
    });
  });

  group('Arithmétique', () {
    test('addition, soustraction, négation, multiplication', () {
      final a = Money(1050, eur);
      final b = Money(250, eur);

      expect(a + b, Money(1300, eur));
      expect(a - b, Money(800, eur));
      expect(b - a, Money(-800, eur));
      expect(-a, Money(-1050, eur));
      expect(b * 3, Money(750, eur));
    });

    test('aucune erreur d\'arrondi (0,10 + 0,20 = 0,30)', () {
      expect(Money(10, eur) + Money(20, eur), Money(30, eur));
    });

    test('Money.major convertit en unités mineures', () {
      expect(Money.major(15, eur), Money(1500, eur));
      expect(Money.major(15, xof), Money(15, xof));
    });

    test('comparaisons et états', () {
      expect(Money(5, xof) > Money(3, xof), isTrue);
      expect(Money(3, xof) <= Money(3, xof), isTrue);
      expect(Money(-1, xof).isNegative, isTrue);
      expect(Money(-1, xof).abs(), Money(1, xof));
      expect(const Money.zero(xof).isZero, isTrue);
      expect(Money(1, xof).isPositive, isTrue);
    });

    test('sum additionne, et vaut zéro pour une liste vide', () {
      expect(
        Money.sum([Money(1000, xof), Money(2500, xof)], xof),
        Money(3500, xof),
      );
      expect(Money.sum(const [], xof), const Money.zero(xof));
    });

    test('refuse de mélanger les devises', () {
      expect(
        () => Money(1, eur) + Money(1, xof),
        throwsA(isA<CurrencyMismatchError>()),
      );
      expect(
        () => Money(1, eur) < Money(1, xof),
        throwsA(isA<CurrencyMismatchError>()),
      );
    });

    test('égalité par valeur', () {
      expect(Money(100, eur), Money(100, eur));
      expect(Money(100, eur), isNot(Money(100, Currency.usd)));
      expect(Money(100, eur).hashCode, Money(100, eur).hashCode);
    });
  });

  group('tryParse', () {
    final cases = <(String, Currency, Money?)>[
      ('1500', xof, Money(1500, xof)),
      ('1 500', xof, Money(1500, xof)),
      ('1 500', xof, Money(1500, xof)),
      ('1.500', xof, Money(1500, xof)),
      ('1,500,000', xof, Money(1500000, xof)),
      ('-250', xof, Money(-250, xof)),
      ('12,5', eur, Money(1250, eur)),
      ('12.50', eur, Money(1250, eur)),
      (',5', eur, Money(50, eur)),
      ('1.500,50', eur, Money(150050, eur)),
      ('1,500.50', eur, Money(150050, eur)),
      ('1 234,56', eur, Money(123456, eur)),
      ('1,234', eur, Money(123400, eur)),
      // Invalides
      ('', eur, null),
      ('-', eur, null),
      ('abc', eur, null),
      ('12€', eur, null),
      ('1,2345', eur, null),
      ('12,345,6', eur, null),
      ('1.5.6', eur, null),
      ('1.500,5,0', eur, null),
      ('1.5', xof, null),
    ];

    for (final (input, currency, expected) in cases) {
      test('« $input » en ${currency.code} → ${expected ?? 'invalide'}', () {
        expect(Money.tryParse(input, currency), expected);
      });
    }
  });

  group('format', () {
    test('en français', () {
      expect(plainSpaces(Money(150000, xof).format('fr')), '150 000 CFA');
      expect(plainSpaces(Money(1250, eur).format('fr')), '12,50 €');
      expect(
        plainSpaces(Money(-123456, Currency.usd).format('fr')),
        '-1 234,56 \$',
      );
    });

    test('en anglais', () {
      expect(Money(1250, eur).format('en'), '€12.50');
      expect(Money(-123456, Currency.usd).format('en'), '-\$1,234.56');
    });

    test('sans symbole', () {
      expect(
        plainSpaces(Money(150000, xof).format('fr', withSymbol: false)),
        '150 000',
      );
      expect(Money(1250, eur).format('en', withSymbol: false), '12.50');
    });
  });

  group('JSON', () {
    test('aller-retour', () {
      final money = Money(-123456, eur);
      expect(money.toJson(), {'minorUnits': -123456, 'currency': 'EUR'});
      expect(Money.fromJson(money.toJson()), money);
    });
  });
}
