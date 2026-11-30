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
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';
import 'package:spendings/features/transactions/domain/transaction_summary.dart';

Money xof(int minor) => Money(minor, Currency.xof);
Money eur(int minor) => Money(minor, Currency.eur);

CurrencySummary summary(Money income, Money expense) =>
    CurrencySummary(income: income, expense: expense);

void main() {
  group('ordre des cartes', () {
    final usd = summary(Money(1, Currency.usd), Money(0, Currency.usd));
    final euro = summary(eur(1), eur(0));
    final cfa = summary(xof(1), xof(0));

    test('devise par défaut d\'abord, puis par code', () {
      expect(orderSummaries([usd, euro, cfa], Currency.xof), [cfa, euro, usd]);
      expect(orderSummaries([cfa, euro, usd], Currency.usd), [usd, euro, cfa]);
    });

    test('devise par défaut absente : ordre des codes', () {
      expect(orderSummaries([usd, cfa], Currency.eur), [usd, cfa]);
    });

    test('vide et non modifiable', () {
      expect(orderSummaries([], Currency.xof), isEmpty);
      expect(
        () => orderSummaries([cfa], Currency.xof).add(euro),
        throwsUnsupportedError,
      );
    });
  });

  group('données de l\'Accueil', () {
    late AppDatabase db;
    late ProviderContainer container;
    // Le 30 novembre 2026, à 10 h.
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

    Future<T> current<T>(StreamProvider<T> provider) async {
      // Un provider sans abonné est mis en pause : on l'écoute.
      container.listen(provider, (_, _) {});
      await pumpEventQueue();
      return container.read(provider.future);
    }

    test('mois en cours au départ ; › bloqué sur le mois en cours', () {
      final notifier = container.read(dashboardMonthProvider.notifier);
      expect(container.read(dashboardMonthProvider), YearMonth(2026, 11));
      expect(notifier.isCurrent, isTrue);

      notifier.next();
      expect(container.read(dashboardMonthProvider), YearMonth(2026, 11));

      notifier
        ..previous()
        ..previous();
      expect(container.read(dashboardMonthProvider), YearMonth(2026, 9));
      expect(notifier.isCurrent, isFalse);

      notifier.next();
      expect(container.read(dashboardMonthProvider), YearMonth(2026, 10));
    });

    test('à cheval sur l\'année : décembre → janvier', () {
      final notifier = container.read(dashboardMonthProvider.notifier);
      for (var i = 0; i < 11; i++) {
        notifier.previous();
      }
      expect(container.read(dashboardMonthProvider), YearMonth(2025, 12));
      notifier.next();
      expect(container.read(dashboardMonthProvider), YearMonth(2026, 1));
    });

    test('totaux du mois, voisins et supprimées exclus', () async {
      await add(TransactionType.income, xof(250000), LocalDate(2026, 11, 1));
      await add(TransactionType.expense, xof(3500), LocalDate(2026, 11, 30));
      await add(TransactionType.expense, xof(1500), LocalDate(2026, 11, 15));
      // Mois voisins.
      await add(TransactionType.expense, xof(99), LocalDate(2026, 10, 31));
      await add(TransactionType.income, xof(77), LocalDate(2026, 12, 1));
      // Supprimée.
      final deleted = await add(
        TransactionType.expense,
        xof(1000000),
        LocalDate(2026, 11, 10),
      );
      await container.read(transactionRepositoryProvider).delete(deleted.id);

      final summaries = await current(monthSummaryProvider);

      expect(summaries, [summary(xof(250000), xof(5000))]);
      expect(summaries.single.balance, xof(245000));
    });

    test('plusieurs devises, jamais additionnées', () async {
      await add(TransactionType.expense, xof(5000), LocalDate(2026, 11, 2));
      await add(TransactionType.expense, eur(1250), LocalDate(2026, 11, 3));
      await add(TransactionType.income, eur(10000), LocalDate(2026, 11, 4));

      final summaries = await current(monthSummaryProvider);

      expect(summaries, [
        summary(eur(10000), eur(1250)),
        summary(xof(0), xof(5000)),
      ]);
      expect(summaries.last.balance, xof(-5000));
    });

    test('suit le mois choisi et les changements, en direct', () async {
      await add(TransactionType.expense, xof(700), LocalDate(2026, 10, 5));
      expect(await current(monthSummaryProvider), isEmpty);

      container.read(dashboardMonthProvider.notifier).previous();
      expect(await current(monthSummaryProvider), [summary(xof(0), xof(700))]);

      await add(TransactionType.income, xof(2000), LocalDate(2026, 10, 6));
      expect(await current(monthSummaryProvider), [
        summary(xof(2000), xof(700)),
      ]);
    });

    test('au moins une transaction, en direct', () async {
      expect(await current(hasAnyTransactionProvider), isFalse);

      final transaction = await add(
        TransactionType.expense,
        xof(100),
        LocalDate(2026, 11, 1),
      );
      expect(await current(hasAnyTransactionProvider), isTrue);

      await container
          .read(transactionRepositoryProvider)
          .delete(transaction.id);
      expect(await current(hasAnyTransactionProvider), isFalse);
    });

    test('filtre « ce mois uniquement »', () {
      final filter = monthOnly(YearMonth(2026, 11));
      expect(filter.month, YearMonth(2026, 11));
      expect(filter.type, isNull);
      expect(filter.categoryIds, isEmpty);
    });
  });
}
