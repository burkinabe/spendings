import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/domain/debt_totals.dart';

Debt debt(int minor, [Currency currency = Currency.xof]) => Debt(
  id: '$minor-${currency.code}',
  direction: DebtDirection.iOwe,
  personId: 'p' * 36,
  amount: Money(minor, currency),
  date: LocalDate(2026, 11, 20),
);

void main() {
  group('reste à payer', () {
    test('sans remboursement : le montant', () {
      expect(remaining(debt(15000)), Money(15000, Currency.xof));
    });

    test('partiel, exact, trop-perçu', () {
      final d = debt(15000);
      expect(
        remaining(d, [Money(5000, Currency.xof), Money(2500, Currency.xof)]),
        Money(7500, Currency.xof),
      );
      expect(remaining(d, [Money(15000, Currency.xof)]).isZero, isTrue);
      expect(
        remaining(d, [Money(16000, Currency.xof)]),
        Money(-1000, Currency.xof),
      );
    });

    test('remboursement dans une autre devise refusé', () {
      expect(
        () => remaining(debt(2000, Currency.eur), [Money(100, Currency.xof)]),
        throwsA(isA<CurrencyMismatchError>()),
      );
    });
  });

  group('totaux', () {
    test('par devise, jamais additionnées, dans l\'ordre d\'apparition', () {
      final totals = DebtTotals.of([
        (rest: remaining(debt(1000)), overdue: false),
        (rest: remaining(debt(2050, Currency.eur)), overdue: true),
        (rest: remaining(debt(3000)), overdue: true),
      ]);

      expect(totals.byCurrency, [
        Money(4000, Currency.xof),
        Money(2050, Currency.eur),
      ]);
      expect(totals.count, 3);
      expect(totals.overdue, 2);
      expect(totals.isEmpty, isFalse);
    });

    test('liste vide', () {
      final totals = DebtTotals.of(const []);
      expect(totals.byCurrency, isEmpty);
      expect(totals.overdue, 0);
      expect(totals.isEmpty, isTrue);
    });
  });
}
