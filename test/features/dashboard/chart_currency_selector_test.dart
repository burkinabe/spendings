import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/dashboard/data/chart_providers.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import 'category_chart_screen_test.dart' as cat;
import 'monthly_trend_screen_test.dart' as trend;

void main() {
  Future<void> open(
    WidgetTester tester, {
    Locale locale = const Locale('fr'),
    Future<void> Function(AppDatabase db)? seed,
  }) async {
    await trend.openDashboard(tester, locale: locale, seed: seed);
  }

  Future<void> twoCurrencies(AppDatabase db) async {
    await trend.add(db, TransactionType.expense, 5000);
    await trend.add(db, TransactionType.income, 90000);
    await trend.add(db, TransactionType.expense, 1250, currency: Currency.eur);
    await trend.add(db, TransactionType.income, 9900, currency: Currency.eur);
  }

  final selector = find.byKey(const Key('chartCurrencySelector'));

  testWidgets('une seule devise : ni sélecteur ni code dans les titres', (
    tester,
  ) async {
    await open(tester, seed: (db) => trend.add(db, TransactionType.expense, 5));
    expect(selector, findsNothing);
    expect(find.text('Dépenses par catégorie'), findsOneWidget);
    expect(find.text('Évolution sur 6 mois'), findsOneWidget);
  });

  testWidgets('deux devises : puces et titres avec le code', (tester) async {
    await open(tester, seed: twoCurrencies);

    expect(selector, findsOneWidget);
    expect(find.byKey(const Key('chartCurrency-XOF')), findsOneWidget);
    expect(find.byKey(const Key('chartCurrency-EUR')), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('chartCurrency-XOF')))
          .selected,
      isTrue,
    );
    expect(find.text('Dépenses par catégorie · XOF'), findsOneWidget);
    expect(find.text('Évolution sur 6 mois · XOF'), findsOneWidget);
    expect(
      cat.textOf(tester, 'categoryChartTotal'),
      Money(5000, Currency.xof).format('fr'),
    );
  });

  testWidgets('choisir l’euro bascule les deux graphiques', (tester) async {
    await open(tester, seed: twoCurrencies);

    await trend.tap(tester, find.byKey(const Key('chartCurrency-EUR')));

    expect(find.text('Dépenses par catégorie · EUR'), findsOneWidget);
    expect(find.text('Évolution sur 6 mois · EUR'), findsOneWidget);
    expect(
      cat.textOf(tester, 'categoryChartTotal'),
      Money(1250, Currency.eur).format('fr'),
    );
    expect(
      cat.containerOf(tester).read(effectiveChartCurrencyProvider),
      Currency.eur,
    );
  });

  testWidgets('le choix est gardé en changeant de mois', (tester) async {
    await open(
      tester,
      seed: (db) async {
        await twoCurrencies(db);
        await trend.add(db, TransactionType.expense, 300, month: 10);
        await trend.add(
          db,
          TransactionType.expense,
          700,
          month: 10,
          currency: Currency.eur,
        );
      },
    );
    await trend.tap(tester, find.byKey(const Key('chartCurrency-EUR')));
    await trend.tap(tester, find.byTooltip('Mois précédent'));

    expect(find.text('Dépenses par catégorie · EUR'), findsOneWidget);
    expect(
      cat.textOf(tester, 'categoryChartTotal'),
      Money(700, Currency.eur).format('fr'),
    );
  });

  testWidgets('mois en euros seulement : graphique affiché en euros', (
    tester,
  ) async {
    await open(
      tester,
      seed: (db) async {
        await trend.add(db, TransactionType.expense, 5000, month: 10);
        await trend.add(
          db,
          TransactionType.expense,
          1250,
          currency: Currency.eur,
        );
      },
    );
    await trend.tap(tester, find.byKey(const Key('chartCurrency-EUR')));
    expect(
      cat.textOf(tester, 'categoryChartTotal'),
      Money(1250, Currency.eur).format('fr'),
    );
  });

  testWidgets('anglais', (tester) async {
    await open(tester, locale: const Locale('en'), seed: twoCurrencies);

    expect(find.text('Spending by category · XOF'), findsOneWidget);
    expect(find.text('Last 6 months · XOF'), findsOneWidget);
  });
}
