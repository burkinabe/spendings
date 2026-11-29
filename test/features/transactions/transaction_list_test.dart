import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/data/transaction_list.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 28, 10)),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// Insère [count] dépenses de 100, réparties sur des jours passés.
  Future<void> seed(int count) async {
    final repository = container.read(transactionRepositoryProvider);
    for (var i = 0; i < count; i++) {
      await repository.addTransaction(
        type: TransactionType.expense,
        amount: Money(100, Currency.xof),
        date: LocalDate(2026, 11, 28 - i % 20),
        categoryId: defaultCategoryId('food'),
      );
    }
  }

  /// Attend un état de liste qui satisfait [test].
  Future<TransactionList> waitFor(bool Function(TransactionList) test) {
    final completer = Completer<TransactionList>();
    final subscription = container.listen(transactionListProvider, (_, next) {
      final value = next.value;
      if (value != null && test(value) && !completer.isCompleted) {
        completer.complete(value);
      }
    }, fireImmediately: true);
    return completer.future
        .timeout(const Duration(seconds: 5))
        .whenComplete(subscription.close);
  }

  int count(TransactionList list) =>
      list.groups.fold(0, (sum, group) => sum + group.items.length);

  test('liste vide', () async {
    final list = await waitFor((_) => true);
    expect(list.isEmpty, isTrue);
    expect(list.hasMore, isFalse);
  });

  test('première page de 100, puis +100, puis fin des données', () async {
    await seed(250);

    final first = await waitFor((l) => count(l) == 100);
    expect(first.hasMore, isTrue);

    container.read(transactionListProvider.notifier).loadMore();
    final second = await waitFor((l) => count(l) == 200);
    expect(second.hasMore, isTrue);

    container.read(transactionListProvider.notifier).loadMore();
    final last = await waitFor((l) => count(l) == 250);
    expect(last.hasMore, isFalse);

    container.read(transactionListProvider.notifier).loadMore();
    expect(container.read(transactionListProvider.notifier).limit, 300);
  });

  test('les totaux couvrent les jours coupés par la page', () async {
    // 250 dépenses sur 20 jours : du 28 au 19, 13 par jour (−1 300).
    // La première page (100) s'arrête au milieu du 21 (9 lignes sur 13).
    await seed(250);
    final first = await waitFor(
      (l) =>
          count(l) == 100 &&
          l.groups.last.totals.single == Money(-1300, Currency.xof),
    );

    expect(first.groups.map((g) => g.date.day), [
      28,
      27,
      26,
      25,
      24,
      23,
      22,
      21,
    ]);
    expect(first.groups.last.items, hasLength(9));
    for (final group in first.groups) {
      expect(group.totals, [Money(-1300, Currency.xof)]);
    }
  });

  test('un ajout réémet sans réinitialiser la limite', () async {
    await seed(150);
    await waitFor((l) => count(l) == 100);
    container.read(transactionListProvider.notifier).loadMore();
    await waitFor((l) => count(l) == 150);

    await seed(1);
    final updated = await waitFor((l) => count(l) == 151);
    expect(container.read(transactionListProvider.notifier).limit, 200);
    expect(updated.hasMore, isFalse);
  });

  group('filtres', () {
    TransactionFilterNotifier filters() =>
        container.read(transactionFilterProvider.notifier);

    test('changer de filtre remet la pagination à 100', () async {
      await seed(250);
      await waitFor((l) => count(l) == 100);
      container.read(transactionListProvider.notifier).loadMore();
      await waitFor((l) => count(l) == 200);

      filters().setCategories({defaultCategoryId('food')});

      final filtered = await waitFor((l) => count(l) == 100);
      expect(filtered.hasMore, isTrue);
      expect(container.read(transactionListProvider.notifier).limit, 100);
    });

    test('la liste ne montre que ce qui passe le filtre', () async {
      await seed(5);
      final repository = container.read(transactionRepositoryProvider);
      await repository.addTransaction(
        type: TransactionType.income,
        amount: Money(9000, Currency.xof),
        date: LocalDate(2026, 11, 28),
        categoryId: defaultCategoryId('salary'),
      );
      await waitFor((l) => count(l) == 6);

      filters().setType(TransactionType.income, defaultCategories);
      final incomes = await waitFor((l) => count(l) == 1);
      expect(
        incomes.groups.single.items.single.transaction.type,
        TransactionType.income,
      );
      expect(incomes.groups.single.totals, [Money(9000, Currency.xof)]);

      // Une dépense ajoutée hors filtre n'apparaît pas (D11).
      await repository.addTransaction(
        type: TransactionType.expense,
        amount: Money(100, Currency.xof),
        date: LocalDate(2026, 11, 28),
        categoryId: defaultCategoryId('food'),
      );
      await pumpEventQueue();
      expect(count(container.read(transactionListProvider).value!), 1);

      filters().clear();
      await waitFor((l) => count(l) == 7);
    });

    test('le filtre se conserve et le résumé le suit', () async {
      await seed(20);
      filters().setMonth(YearMonth(2026, 11));
      expect(
        container.read(transactionFilterProvider),
        TransactionFilter(month: YearMonth(2026, 11)),
      );

      // Écouté, comme par l'écran : sans auditeur, Riverpod met le flux
      // en pause.
      final sub = container.listen(transactionSummaryProvider, (_, _) {});
      addTearDown(sub.close);
      final summary = await container.read(transactionSummaryProvider.future);
      expect(summary.single.expense, Money(2000, Currency.xof));

      filters().setMonth(YearMonth(2026, 10));
      final october = await container.read(transactionSummaryProvider.future);
      expect(october, isEmpty);
    });
  });
}
