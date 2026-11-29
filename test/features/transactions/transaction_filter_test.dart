import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

void main() {
  group('YearMonth', () {
    test('premier et dernier jour, y compris février et bissextile', () {
      expect(YearMonth(2026, 11).firstDay, LocalDate(2026, 11, 1));
      expect(YearMonth(2026, 11).lastDay, LocalDate(2026, 11, 30));
      expect(YearMonth(2026, 2).lastDay, LocalDate(2026, 2, 28));
      expect(YearMonth(2028, 2).lastDay, LocalDate(2028, 2, 29));
      expect(YearMonth(2026, 12).lastDay, LocalDate(2026, 12, 31));
    });

    test('mois précédent et suivant, passage d\'année', () {
      expect(YearMonth(2026, 1).previous, YearMonth(2025, 12));
      expect(YearMonth(2026, 12).next, YearMonth(2027, 1));
      expect(YearMonth(2026, 6).next, YearMonth(2026, 7));
    });

    test('comparaison et appartenance', () {
      expect(YearMonth(2025, 12).isBefore(YearMonth(2026, 1)), isTrue);
      expect(YearMonth(2026, 11).isAfter(YearMonth(2026, 10)), isTrue);
      expect(YearMonth.of(LocalDate(2026, 11, 28)), YearMonth(2026, 11));
      expect(YearMonth(2026, 11).contains(LocalDate(2026, 11, 30)), isTrue);
      expect(YearMonth(2026, 11).contains(LocalDate(2026, 12, 1)), isFalse);
      expect(() => YearMonth(2026, 13), throwsArgumentError);
    });
  });

  group('TransactionFilter', () {
    final food = defaultCategoryId('food');
    final salary = defaultCategoryId('salary');

    test('inactif sans critère, égalité indépendante de l\'ordre', () {
      expect(TransactionFilter.none.isActive, isFalse);
      expect(
        TransactionFilter.none.withMonth(YearMonth(2026, 11)).isActive,
        isTrue,
      );
      expect(
        TransactionFilter(categoryIds: {food, salary}),
        TransactionFilter(categoryIds: {salary, food}),
      );
      expect(
        TransactionFilter(categoryIds: {food}),
        isNot(TransactionFilter(categoryIds: {salary})),
      );
    });

    test('choisir un type retire les catégories de l\'autre sens', () {
      final filter = TransactionFilter(
        month: YearMonth(2026, 11),
        categoryIds: {food, salary, 'inconnue'},
      );

      final incomes = filter.withType(
        TransactionType.income,
        defaultCategories,
      );
      expect(incomes.type, TransactionType.income);
      expect(incomes.categoryIds, {salary});
      expect(incomes.month, YearMonth(2026, 11));

      final all = filter.withType(null, defaultCategories);
      expect(all.type, isNull);
      expect(all.categoryIds, filter.categoryIds);
    });

    test('matches applique chaque critère', () {
      Transaction tx(LocalDate date, TransactionType type, String category) =>
          Transaction(
            id: 'x',
            type: type,
            amount: Money(100, Currency.xof),
            date: date,
            categoryId: category,
          );
      final nov = LocalDate(2026, 11, 3);
      final filter = TransactionFilter(
        month: YearMonth(2026, 11),
        type: TransactionType.expense,
        categoryIds: {food},
      );

      expect(filter.matches(tx(nov, TransactionType.expense, food)), isTrue);
      expect(
        filter.matches(
          tx(LocalDate(2026, 10, 31), TransactionType.expense, food),
        ),
        isFalse,
      );
      expect(filter.matches(tx(nov, TransactionType.income, food)), isFalse);
      expect(
        filter.matches(
          tx(nov, TransactionType.expense, defaultCategoryId('transport')),
        ),
        isFalse,
      );
      expect(
        TransactionFilter.none.matches(tx(nov, TransactionType.income, salary)),
        isTrue,
      );
    });
  });
}
