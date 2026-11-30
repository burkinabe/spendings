import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/dashboard/data/category_breakdown.dart';
import 'package:spendings/features/dashboard/data/month_summary.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

Money xof(int minor) => Money(minor, Currency.xof);
Money eur(int minor) => Money(minor, Currency.eur);

Category category(String id, {int order = 0}) => Category(
  id: id,
  type: CategoryType.expense,
  icon: 'category',
  color: 0xFF000000,
  sortOrder: order,
  name: id,
);

CategoryTotal total(String id, Money amount) => (categoryId: id, total: amount);

void main() {
  group('percentages', () {
    test('plus fort reste : la somme fait 100', () {
      expect(percentages([1, 1, 1]), [34, 33, 33]);
      expect(percentages([2, 1]), [67, 33]);
      expect(percentages([50, 50]), [50, 50]);
      expect(percentages([1000]), [100]);
      expect(percentages([995, 3, 2]), [100, 0, 0]);
    });

    test('vide ou nul', () {
      expect(percentages([]), isEmpty);
      expect(percentages([0, 0]), [0, 0]);
    });

    test('somme de 100 sur de nombreux cas', () {
      // Générateur déterministe : mêmes cas à chaque exécution.
      var seed = 42;
      int next(int max) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        return seed % max;
      }

      for (var run = 0; run < 2000; run++) {
        final amounts = [
          for (var i = 0, n = 1 + next(7); i < n; i++)
            // Parts minuscules, égalités et grands montants.
            switch (next(4)) {
              0 => 1 + next(3),
              1 => 500,
              2 => 1 + next(100000),
              _ => 1 + next(999999999),
            },
        ];
        final result = percentages(amounts);
        expect(result.fold(0, (a, b) => a + b), 100, reason: '$amounts');
        expect(result.every((p) => p >= 0 && p <= 100), isTrue);
      }
    });
  });

  group('categoryBreakdown', () {
    final cats = {for (var i = 0; i < 9; i++) 'c$i': category('c$i', order: i)};

    List<String?> ids(CategoryBreakdown b) => [
      for (final s in b.slices) s.category?.id,
    ];

    test('tri décroissant ; total ; pourcentages', () {
      final b = categoryBreakdown(
        [
          total('c0', xof(1000)),
          total('c1', xof(3000)),
          total('c2', xof(6000)),
        ],
        cats,
        Currency.xof,
      );
      expect(ids(b), ['c2', 'c1', 'c0']);
      expect(b.total, xof(10000));
      expect([for (final s in b.slices) s.percent], [60, 30, 10]);
      expect(b.otherCurrencies, isEmpty);
      expect(b.isEmpty, isFalse);
    });

    test('égalité : ordre des catégories', () {
      final b = categoryBreakdown(
        [total('c3', xof(500)), total('c1', xof(500)), total('c2', xof(900))],
        cats,
        Currency.xof,
      );
      expect(ids(b), ['c2', 'c1', 'c3']);
    });

    test('6 catégories : toutes affichées, pas d\'« Autres »', () {
      final b = categoryBreakdown(
        [for (var i = 0; i < 6; i++) total('c$i', xof(100 + i))],
        cats,
        Currency.xof,
      );
      expect(b.slices, hasLength(6));
      expect(b.slices.any((s) => s.isOthers), isFalse);
    });

    test('7+ catégories : 5 premières puis « Autres »', () {
      final b = categoryBreakdown(
        [for (var i = 0; i < 8; i++) total('c$i', xof(100 * (i + 1)))],
        cats,
        Currency.xof,
      );
      expect(ids(b), ['c7', 'c6', 'c5', 'c4', 'c3', null]);
      final others = b.slices.last;
      expect(others.isOthers, isTrue);
      expect(others.categoryIds, {'c0', 'c1', 'c2'});
      expect(others.amount, xof(600));
      expect(b.total, xof(3600));
      expect(b.slices.fold(0, (sum, s) => sum + s.percent), 100);
    });

    test('catégorie introuvable : toujours dans « Autres »', () {
      final b = categoryBreakdown(
        [total('c0', xof(100)), total('gone', xof(5000))],
        cats,
        Currency.xof,
      );
      // « Autres » en dernier, même plus gros.
      expect(ids(b), ['c0', null]);
      expect(b.slices.last.categoryIds, {'gone'});
      expect(b.slices.last.amount, xof(5000));
    });

    test('devise par défaut seule ; autres devises listées', () {
      final b = categoryBreakdown(
        [
          total('c0', xof(1000)),
          total('c1', Money(300, Currency.usd)),
          total('c0', eur(200)),
        ],
        cats,
        Currency.xof,
      );
      expect(ids(b), ['c0']);
      expect(b.total, xof(1000));
      expect(b.otherCurrencies, [Currency.eur, Currency.usd]);

      final euros = categoryBreakdown(
        [total('c0', xof(1000)), total('c0', eur(200))],
        cats,
        Currency.eur,
      );
      expect(euros.total, eur(200));
      expect(euros.otherCurrencies, [Currency.xof]);
    });

    test('part arrondie à 0 % : « < 1 % »', () {
      final b = categoryBreakdown(
        [total('c0', xof(100000)), total('c1', xof(400))],
        cats,
        Currency.xof,
      );
      expect([for (final s in b.slices) s.percent], [100, 0]);
      expect(b.slices.last.isTiny, isTrue);
      expect(b.slices.first.isTiny, isFalse);
      // 1 % arrondi : affiché tel quel.
      final one = categoryBreakdown(
        [total('c0', xof(990)), total('c1', xof(10))],
        cats,
        Currency.xof,
      );
      expect(one.slices.last.percent, 1);
      expect(one.slices.last.isTiny, isFalse);
    });

    test('vide : aucune dépense dans la devise par défaut', () {
      expect(categoryBreakdown([], cats, Currency.xof).isEmpty, isTrue);
      final b = categoryBreakdown([total('c0', eur(10))], cats, Currency.xof);
      expect(b.isEmpty, isTrue);
      expect(b.otherCurrencies, [Currency.eur]);
    });

    test('non modifiable', () {
      final b = categoryBreakdown([total('c0', xof(1))], cats, Currency.xof);
      expect(() => b.slices.clear(), throwsUnsupportedError);
      expect(
        () => b.slices.single.categoryIds.add('x'),
        throwsUnsupportedError,
      );
    });
  });

  group('données de l\'Accueil', () {
    late AppDatabase db;
    late ProviderContainer container;
    final now = DateTime(2026, 11, 30, 10);
    late List<Category> expenses;
    late String incomeCategory;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      final all = await container
          .read(categoryRepositoryProvider)
          .watchByType(CategoryType.expense)
          .first;
      expenses = all;
      incomeCategory =
          (await container
                  .read(categoryRepositoryProvider)
                  .watchByType(CategoryType.income)
                  .first)
              .first
              .id;
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    Future<Transaction> add(
      TransactionType type,
      Money amount,
      LocalDate date, {
      String? categoryId,
    }) => container
        .read(transactionRepositoryProvider)
        .addTransaction(
          type: type,
          amount: amount,
          date: date,
          categoryId:
              categoryId ??
              (type == TransactionType.expense
                  ? expenses.first.id
                  : incomeCategory),
        );

    Future<CategoryBreakdown> current() async {
      // Un provider sans abonné est mis en pause : on l'écoute.
      container.listen(categoryBreakdownProvider, (_, _) {});
      await pumpEventQueue();
      return container.read(categoryBreakdownProvider).requireValue;
    }

    test('totaux SQL : mois voisins, revenus et supprimées exclus', () async {
      final food = expenses[0].id;
      final transport = expenses[1].id;
      await add(
        TransactionType.expense,
        xof(3000),
        LocalDate(2026, 11, 1),
        categoryId: food,
      );
      await add(
        TransactionType.expense,
        xof(2000),
        LocalDate(2026, 11, 30),
        categoryId: food,
      );
      await add(
        TransactionType.expense,
        xof(4000),
        LocalDate(2026, 11, 15),
        categoryId: transport,
      );
      await add(TransactionType.expense, xof(99), LocalDate(2026, 10, 31));
      await add(TransactionType.expense, xof(77), LocalDate(2026, 12, 1));
      await add(TransactionType.income, xof(50000), LocalDate(2026, 11, 2));
      final deleted = await add(
        TransactionType.expense,
        xof(100000),
        LocalDate(2026, 11, 3),
        categoryId: transport,
      );
      await container.read(transactionRepositoryProvider).delete(deleted.id);

      final totals = await container
          .read(transactionRepositoryProvider)
          .watchExpensesByCategory(YearMonth(2026, 11))
          .first;
      expect(totals.toSet(), {
        total(food, xof(5000)),
        total(transport, xof(4000)),
      });

      final b = await current();
      expect([for (final s in b.slices) s.category?.id], [food, transport]);
      expect(b.total, xof(9000));
    });

    test('catégorie archivée incluse', () async {
      final food = expenses[0];
      await add(
        TransactionType.expense,
        xof(1200),
        LocalDate(2026, 11, 5),
        categoryId: food.id,
      );
      await container.read(categoryRepositoryProvider).archive(food.id);

      final b = await current();
      expect(b.slices.single.category?.id, food.id);
      expect(b.slices.single.category?.isArchived, isTrue);
    });

    test('suit le mois choisi et les changements, en direct', () async {
      await add(TransactionType.expense, xof(700), LocalDate(2026, 10, 5));
      expect((await current()).isEmpty, isTrue);

      container.read(dashboardMonthProvider.notifier).previous();
      expect((await current()).total, xof(700));

      await add(TransactionType.expense, xof(300), LocalDate(2026, 10, 6));
      expect((await current()).total, xof(1000));
    });
  });
}
