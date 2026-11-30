import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/dashboard/data/month_summary.dart';
import 'package:spendings/features/dashboard/data/monthly_trend.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

Money xof(int minor) => Money(minor, Currency.xof);
Money eur(int minor) => Money(minor, Currency.eur);

MonthlyTotal total(YearMonth month, Money income, Money expense) =>
    (month: month, income: income, expense: expense);

TrendMonth point(int year, int month, int income, int expense) => TrendMonth(
  month: YearMonth(year, month),
  income: xof(income),
  expense: xof(expense),
);

void main() {
  group('monthlyTrend', () {
    test('6 mois se terminant au mois choisi, mois vides à 0', () {
      final trend = monthlyTrend(
        [
          total(YearMonth(2026, 6), xof(1000), xof(400)),
          total(YearMonth(2026, 11), xof(0), xof(2500)),
        ],
        YearMonth(2026, 11),
        Currency.xof,
      );

      expect(trend.months, [
        point(2026, 6, 1000, 400),
        point(2026, 7, 0, 0),
        point(2026, 8, 0, 0),
        point(2026, 9, 0, 0),
        point(2026, 10, 0, 0),
        point(2026, 11, 0, 2500),
      ]);
      expect(trend.max, xof(2500));
      expect(trend.otherCurrencies, isEmpty);
      expect(trend.isEmpty, isFalse);
    });

    test('passage d\'année : septembre 2026 à février 2027', () {
      final trend = monthlyTrend(
        [
          total(YearMonth(2026, 8), xof(99), xof(99)),
          total(YearMonth(2026, 9), xof(100), xof(0)),
          total(YearMonth(2026, 12), xof(0), xof(300)),
          total(YearMonth(2027, 1), xof(500), xof(200)),
          total(YearMonth(2027, 2), xof(10), xof(20)),
          total(YearMonth(2027, 3), xof(77), xof(77)),
        ],
        YearMonth(2027, 2),
        Currency.xof,
      );

      expect(trend.months, [
        point(2026, 9, 100, 0),
        point(2026, 10, 0, 0),
        point(2026, 11, 0, 0),
        point(2026, 12, 0, 300),
        point(2027, 1, 500, 200),
        point(2027, 2, 10, 20),
      ]);
      expect(trendStart(YearMonth(2027, 2)), YearMonth(2026, 9));
      expect(trend.max, xof(500));
    });

    test('devise par défaut seule ; autres devises listées', () {
      final trend = monthlyTrend(
        [
          total(YearMonth(2026, 11), xof(1000), xof(500)),
          total(YearMonth(2026, 11), eur(9999), eur(0)),
          total(
            YearMonth(2026, 10),
            Money(0, Currency.usd),
            Money(5, Currency.usd),
          ),
          // Hors fenêtre : pas de mention.
          total(
            YearMonth(2026, 1),
            Money(1, Currency.gbp),
            Money(0, Currency.gbp),
          ),
        ],
        YearMonth(2026, 11),
        Currency.xof,
      );

      expect(trend.months.last, point(2026, 11, 1000, 500));
      expect(trend.max, xof(1000));
      expect(trend.otherCurrencies, [Currency.eur, Currency.usd]);
    });

    test('vide : rien dans la devise par défaut', () {
      final none = monthlyTrend([], YearMonth(2026, 11), Currency.xof);
      expect(none.isEmpty, isTrue);
      expect(none.months, hasLength(6));
      expect(none.max, xof(0));

      final euros = monthlyTrend(
        [total(YearMonth(2026, 11), eur(10), eur(0))],
        YearMonth(2026, 11),
        Currency.xof,
      );
      expect(euros.isEmpty, isTrue);
      expect(euros.otherCurrencies, [Currency.eur]);
    });

    test('non modifiable', () {
      final trend = monthlyTrend([], YearMonth(2026, 11), Currency.xof);
      expect(() => trend.months.clear(), throwsUnsupportedError);
    });
  });

  group('données de l\'Accueil', () {
    late AppDatabase db;
    late ProviderContainer container;
    final now = DateTime(2026, 11, 30, 10);
    late String expenseCategory;
    late String incomeCategory;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      final categories = await db.select(db.categories).get();
      expenseCategory = categories
          .firstWhere((c) => c.type == CategoryType.expense)
          .id;
      incomeCategory = categories
          .firstWhere((c) => c.type == CategoryType.income)
          .id;
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    Future<Transaction> add(
      TransactionType type,
      Money amount,
      LocalDate date,
    ) => container
        .read(transactionRepositoryProvider)
        .addTransaction(
          type: type,
          amount: amount,
          date: date,
          categoryId: type == TransactionType.expense
              ? expenseCategory
              : incomeCategory,
        );

    Future<MonthlyTrend> current() async {
      // Un provider sans abonné est mis en pause : on l'écoute.
      container.listen(monthlyTrendProvider, (_, _) {});
      await pumpEventQueue();
      return container.read(monthlyTrendProvider).requireValue;
    }

    test('SQL : bornes de la fenêtre, supprimées exclues', () async {
      await add(TransactionType.income, xof(250000), LocalDate(2026, 11, 1));
      await add(TransactionType.expense, xof(3000), LocalDate(2026, 11, 30));
      await add(TransactionType.expense, xof(2000), LocalDate(2026, 11, 15));
      await add(TransactionType.expense, xof(700), LocalDate(2026, 6, 1));
      // Hors fenêtre (mai et décembre).
      await add(TransactionType.expense, xof(99), LocalDate(2026, 5, 31));
      await add(TransactionType.income, xof(77), LocalDate(2026, 12, 1));
      final deleted = await add(
        TransactionType.expense,
        xof(1000000),
        LocalDate(2026, 8, 10),
      );
      await container.read(transactionRepositoryProvider).delete(deleted.id);

      final totals = await container
          .read(transactionRepositoryProvider)
          .watchMonthlyTotals(YearMonth(2026, 6), YearMonth(2026, 11))
          .first;
      expect(totals, [
        total(YearMonth(2026, 6), xof(0), xof(700)),
        total(YearMonth(2026, 11), xof(250000), xof(5000)),
      ]);

      final trend = await current();
      expect(trend.months.first, point(2026, 6, 0, 700));
      expect(trend.months[2], point(2026, 8, 0, 0));
      expect(trend.months.last, point(2026, 11, 250000, 5000));
    });

    test('SQL : passage d\'année, devises séparées', () async {
      await add(TransactionType.expense, xof(300), LocalDate(2026, 12, 31));
      await add(TransactionType.income, xof(500), LocalDate(2027, 1, 1));
      await add(TransactionType.expense, eur(40), LocalDate(2027, 1, 2));

      final totals = await container
          .read(transactionRepositoryProvider)
          .watchMonthlyTotals(YearMonth(2026, 9), YearMonth(2027, 2))
          .first;
      expect(totals, [
        total(YearMonth(2026, 12), xof(0), xof(300)),
        total(YearMonth(2027, 1), eur(0), eur(40)),
        total(YearMonth(2027, 1), xof(500), xof(0)),
      ]);
    });

    test('suit le mois choisi et les changements, en direct', () async {
      await add(TransactionType.expense, xof(700), LocalDate(2026, 5, 5));
      // Mai est hors de juin–novembre.
      expect((await current()).isEmpty, isTrue);

      container.read(dashboardMonthProvider.notifier).previous();
      final october = await current();
      expect(october.months.first.month, YearMonth(2026, 5));
      expect(october.months.first, point(2026, 5, 0, 700));

      await add(TransactionType.income, xof(2000), LocalDate(2026, 10, 6));
      expect((await current()).months.last, point(2026, 10, 2000, 0));
    });

    test('select : choisit un mois, jamais après le mois en cours', () {
      final notifier = container.read(dashboardMonthProvider.notifier);

      notifier.select(YearMonth(2026, 7));
      expect(container.read(dashboardMonthProvider), YearMonth(2026, 7));
      expect(notifier.isCurrent, isFalse);

      notifier.select(YearMonth(2027, 3));
      expect(container.read(dashboardMonthProvider), YearMonth(2026, 11));
      expect(notifier.isCurrent, isTrue);
    });
  });
}
