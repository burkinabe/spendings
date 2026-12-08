import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/dashboard/data/chart_currency.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

CategoryTotal _expense(Money total) => (categoryId: 'c', total: total);

MonthlyTotal _month(Money income, Money expense) =>
    (month: YearMonth(2026, 11), income: income, expense: expense);

Money _xof(int n) => Money(n, Currency.xof);
Money _eur(int n) => Money(n, Currency.eur);
Money _usd(int n) => Money(n, Currency.usd);

void main() {
  group('chartCurrencies', () {
    test('aucune donnée : aucune devise', () {
      expect(chartCurrencies([], [], Currency.xof), isEmpty);
    });

    test('devise par défaut d’abord, puis les autres par code', () {
      final result = chartCurrencies(
        [_expense(_usd(100)), _expense(_xof(500)), _expense(_eur(10))],
        [],
        Currency.xof,
      );
      expect(result, [Currency.xof, Currency.eur, Currency.usd]);
    });

    test('devise par défaut absente : les autres par code', () {
      expect(
        chartCurrencies(
          [_expense(_usd(100)), _expense(_eur(10))],
          [],
          Currency.xof,
        ),
        [Currency.eur, Currency.usd],
      );
    });

    test('l’union du mois et de la fenêtre, sans doublon', () {
      final result = chartCurrencies(
        [_expense(_xof(500))],
        [_month(_eur(1000), _eur(0)), _month(_xof(0), _xof(200))],
        Currency.xof,
      );
      expect(result, [Currency.xof, Currency.eur]);
    });

    test('un mois à zéro ne compte pas', () {
      expect(
        chartCurrencies(
          [_expense(_xof(0))],
          [_month(_eur(0), _eur(0))],
          Currency.xof,
        ),
        isEmpty,
      );
    });

    test('revenus seuls ou dépenses seules comptent', () {
      expect(chartCurrencies([], [_month(_eur(0), _eur(5))], Currency.xof), [
        Currency.eur,
      ]);
      expect(chartCurrencies([], [_month(_usd(5), _usd(0))], Currency.xof), [
        Currency.usd,
      ]);
    });

    test('non modifiable', () {
      final result = chartCurrencies([_expense(_xof(1))], [], Currency.xof);
      expect(() => result.clear(), throwsUnsupportedError);
    });
  });

  group('effectiveChartCurrency', () {
    const available = [Currency.xof, Currency.eur];

    test('choix proposé : conservé', () {
      expect(
        effectiveChartCurrency(Currency.eur, available, Currency.xof),
        Currency.eur,
      );
    });

    test('aucun choix : devise par défaut', () {
      expect(
        effectiveChartCurrency(null, available, Currency.xof),
        Currency.xof,
      );
    });

    test('choix disparu : devise par défaut', () {
      expect(
        effectiveChartCurrency(Currency.usd, available, Currency.xof),
        Currency.xof,
      );
    });

    test('devise par défaut absente : première proposée', () {
      expect(
        effectiveChartCurrency(null, const [
          Currency.eur,
          Currency.usd,
        ], Currency.xof),
        Currency.eur,
      );
      expect(
        effectiveChartCurrency(Currency.gbp, const [
          Currency.usd,
        ], Currency.xof),
        Currency.usd,
      );
    });

    test('rien de proposé : devise par défaut', () {
      expect(
        effectiveChartCurrency(null, const [], Currency.xof),
        Currency.xof,
      );
      expect(
        effectiveChartCurrency(Currency.eur, const [], Currency.xof),
        Currency.xof,
      );
    });
  });
}
