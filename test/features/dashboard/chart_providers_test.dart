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
import 'package:spendings/features/dashboard/data/chart_providers.dart';
import 'package:spendings/features/dashboard/data/month_summary.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

void main() {
  final now = DateTime(2026, 11, 28, 10);
  late AppDatabase db;
  late ProviderContainer container;
  late String food;
  late String salary;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    final categories = container.read(categoryRepositoryProvider);
    food = (await categories.watchByType(CategoryType.expense).first).first.id;
    salary = (await categories.watchByType(CategoryType.income).first).first.id;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> add(
    TransactionType type,
    int minor,
    Currency currency, {
    LocalDate? date,
  }) async {
    await container
        .read(transactionRepositoryProvider)
        .addTransaction(
          type: type,
          amount: Money(minor, currency),
          date: date ?? LocalDate(2026, 11, 10),
          categoryId: type == TransactionType.expense ? food : salary,
        );
  }

  /// Écoute les providers (sans abonné, ils sont en pause) et lit l'état.
  Future<void> settle() async {
    for (final provider in [
      effectiveChartCurrencyProvider,
      categoryBreakdownProvider,
      monthlyTrendProvider,
      chartCurrenciesProvider,
    ]) {
      container.listen(provider, (_, _) {});
    }
    await pumpEventQueue();
  }

  group('devises proposées', () {
    test('aucune donnée : liste vide, devise par défaut', () async {
      await settle();
      expect(container.read(chartCurrenciesProvider), isEmpty);
      expect(container.read(effectiveChartCurrencyProvider), Currency.xof);
    });

    test('devise par défaut d’abord, autres par code', () async {
      await add(TransactionType.expense, 100, Currency.usd);
      await add(TransactionType.expense, 200, Currency.eur);
      await add(TransactionType.expense, 5000, Currency.xof);
      await settle();

      expect(container.read(chartCurrenciesProvider), [
        Currency.xof,
        Currency.eur,
        Currency.usd,
      ]);
    });

    test('la fenêtre de 6 mois compte, pas seulement le mois', () async {
      await add(TransactionType.expense, 5000, Currency.xof);
      await add(
        TransactionType.income,
        900,
        Currency.eur,
        date: LocalDate(2026, 8, 5),
      );
      await settle();

      expect(container.read(chartCurrenciesProvider), [
        Currency.xof,
        Currency.eur,
      ]);
      // Hors fenêtre (avant juin) : n'apparaît pas.
      await add(
        TransactionType.income,
        1,
        Currency.usd,
        date: LocalDate(2026, 5, 31),
      );
      await pumpEventQueue();
      expect(container.read(chartCurrenciesProvider), [
        Currency.xof,
        Currency.eur,
      ]);
    });
  });

  group('choix de la devise', () {
    setUp(() async {
      await add(TransactionType.expense, 5000, Currency.xof);
      await add(TransactionType.expense, 1250, Currency.eur);
      await add(TransactionType.income, 9900, Currency.eur);
      await settle();
    });

    test('par défaut : la devise par défaut', () {
      expect(container.read(effectiveChartCurrencyProvider), Currency.xof);
      expect(
        container.read(categoryBreakdownProvider).value!.total,
        Money(5000, Currency.xof),
      );
    });

    test('bascule les deux graphiques sans jamais les additionner', () async {
      container.read(chartCurrencyProvider.notifier).select(Currency.eur);
      await pumpEventQueue();

      expect(container.read(effectiveChartCurrencyProvider), Currency.eur);
      expect(
        container.read(categoryBreakdownProvider).value!.total,
        Money(1250, Currency.eur),
      );
      final trend = container.read(monthlyTrendProvider).value!;
      expect(trend.months.last.income, Money(9900, Currency.eur));
      expect(trend.months.last.expense, Money(1250, Currency.eur));
    });

    test(
      'choix conservé en changeant de mois tant qu’il est proposé',
      () async {
        await add(
          TransactionType.income,
          300,
          Currency.eur,
          date: LocalDate(2026, 10, 5),
        );
        container.read(chartCurrencyProvider.notifier).select(Currency.eur);
        container.read(dashboardMonthProvider.notifier).previous();
        await pumpEventQueue();

        // Octobre : l'euro est toujours proposé, le choix est conservé.
        expect(container.read(chartCurrenciesProvider), [Currency.eur]);
        expect(container.read(effectiveChartCurrencyProvider), Currency.eur);
        expect(container.read(chartCurrencyProvider), Currency.eur);
      },
    );

    test('devise choisie disparue de la fenêtre : repli sur la devise par '
        'défaut', () async {
      container.read(chartCurrencyProvider.notifier).select(Currency.eur);
      // Reculer au-delà de la fenêtre qui contient les données de novembre.
      final month = container.read(dashboardMonthProvider.notifier);
      for (var i = 0; i < 6; i++) {
        month.previous();
      }
      await pumpEventQueue();

      expect(container.read(chartCurrenciesProvider), isEmpty);
      expect(container.read(effectiveChartCurrencyProvider), Currency.xof);
    });

    test('le choix n’écrit rien dans app_meta', () async {
      final before = await db.select(db.appMeta).get();
      container.read(chartCurrencyProvider.notifier).select(Currency.eur);
      await pumpEventQueue();
      final after = await db.select(db.appMeta).get();
      expect(after.map((e) => e.key), before.map((e) => e.key));
    });

    test('nouvelle session : devise par défaut', () async {
      container.read(chartCurrencyProvider.notifier).select(Currency.eur);
      final fresh = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(fresh.dispose);
      expect(fresh.read(chartCurrencyProvider), isNull);
    });
  });

  test('devise par défaut sans donnée : première devise présente', () async {
    await add(TransactionType.expense, 1250, Currency.eur);
    await settle();

    expect(container.read(effectiveChartCurrencyProvider), Currency.eur);
    expect(
      container.read(categoryBreakdownProvider).value!.total,
      Money(1250, Currency.eur),
    );
  });

  test('autre devise par défaut (réglage)', () async {
    await SettingsRepository(db).setDefaultCurrency(Currency.eur);
    await add(TransactionType.expense, 1250, Currency.eur);
    await add(TransactionType.expense, 5000, Currency.xof);
    await settle();

    expect(container.read(chartCurrenciesProvider), [
      Currency.eur,
      Currency.xof,
    ]);
    expect(container.read(effectiveChartCurrencyProvider), Currency.eur);
    expect(YearMonth(2026, 11), container.read(dashboardMonthProvider));
  });
}
