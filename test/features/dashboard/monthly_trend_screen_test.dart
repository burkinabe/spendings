import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/dashboard/data/month_summary.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

import '../../helpers.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Une transaction de [minor] le [day] du mois [month] de [year].
Future<void> add(
  AppDatabase db,
  TransactionType type,
  int minor, {
  int year = 2026,
  int month = 11,
  int day = 10,
  Currency currency = Currency.xof,
}) async {
  final categories = await db.select(db.categories).get();
  final category = categories.firstWhere(
    (c) =>
        c.type ==
        (type == TransactionType.expense
            ? CategoryType.expense
            : CategoryType.income),
  );
  await TransactionRepository(db, () => testNow).addTransaction(
    type: type,
    amount: Money(minor, currency),
    date: LocalDate(year, month, day),
    categoryId: category.id,
  );
}

/// Juin : 100 000 / 40 000 ; septembre : 0 / 25 000 ; novembre :
/// 250 000 / 5 000. Mai (hors fenêtre) : 0 / 9 999.
Future<void> seed(AppDatabase db) async {
  await add(db, TransactionType.income, 100000, month: 6);
  await add(db, TransactionType.expense, 40000, month: 6);
  await add(db, TransactionType.expense, 25000, month: 9);
  await add(db, TransactionType.income, 250000);
  await add(db, TransactionType.expense, 5000);
  await add(db, TransactionType.expense, 9999, month: 5);
}

/// L'application sur l'Accueil, assez haute pour toutes les cartes.
Future<AppDatabase> openDashboard(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
  Size size = const Size(800, 2600),
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final db = await pumpApp(tester, locale: locale);
  if (seed != null) {
    await seed(db);
    await tester.pumpAndSettle();
  }
  return db;
}

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

final trendCard = find.byKey(const Key('monthlyTrend'));

/// Revenus et dépenses tracés, mois par mois (unités principales).
List<(double, double)> bars(WidgetTester tester) => [
  for (final group
      in tester.widget<BarChart>(find.byType(BarChart)).data.barGroups)
    (group.barRods[0].toY, group.barRods[1].toY),
];

/// Libellés des mois sous le graphique.
List<String> labels(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: trendCard,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('trendLabel:'),
      ),
    ),
  ))
    text.data!,
];

FontWeight? weightOf(WidgetTester tester, String month) =>
    tester.widget<Text>(find.byKey(Key('trendLabel:$month'))).style?.fontWeight;

void main() {
  testWidgets('sous le graphique par catégorie, au-dessus des dettes', (
    tester,
  ) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await seed(db);
        final person = await PersonRepository(
          db,
          () => testNow,
        ).add(name: 'Awa');
        await DebtRepository(db, () => testNow).add(
          direction: DebtDirection.iOwe,
          personId: person.id,
          amount: Money(500, Currency.xof),
          date: LocalDate(2026, 11, 1),
        );
      },
    );

    expect(find.text('Évolution sur 6 mois'), findsOneWidget);
    expect(
      tester.getTopLeft(trendCard).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.byKey(const Key('categoryChart'))).dy,
      ),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('debtSummary'))).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(trendCard).dy),
    );
    expect(find.text('Revenus'), findsWidgets);
    expect(find.byKey(const Key('trendOtherCurrencies')), findsNothing);
  });

  testWidgets('6 mois, mois choisi en gras, barres justes', (tester) async {
    await openDashboard(tester, seed: seed);

    expect(labels(tester), ['juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.']);
    expect(weightOf(tester, '2026-11'), FontWeight.w700);
    expect(weightOf(tester, '2026-10'), isNot(FontWeight.w700));
    expect(bars(tester), [
      (100000, 40000),
      (0, 0),
      (0, 0),
      (0, 25000),
      (0, 0),
      (250000, 5000),
    ]);
    // Revenus en vert, dépenses dans une autre couleur.
    final rods = tester
        .widget<BarChart>(find.byType(BarChart))
        .data
        .barGroups
        .first
        .barRods;
    expect(rods[0].color, isNot(rods[1].color));
  });

  testWidgets('‹ › déplace la fenêtre ; toucher un mois le choisit', (
    tester,
  ) async {
    await openDashboard(tester, seed: seed);

    await tap(tester, find.byTooltip('Mois précédent'));
    expect(labels(tester).first, 'mai');
    expect(labels(tester).last, 'oct.');
    expect(bars(tester).first, (0, 9999));
    expect(weightOf(tester, '2026-10'), FontWeight.w700);

    await tap(tester, find.byKey(const Key('trendMonth:2026-06')));
    expect(
      containerOf(tester).read(dashboardMonthProvider),
      YearMonth(2026, 6),
    );
    expect(find.text('juin 2026'), findsOneWidget);
    expect(labels(tester).first, 'janv.');
    expect(labels(tester).last, 'juin');
  });

  testWidgets('passage d\'année : la fenêtre remonte en 2025', (tester) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await add(db, TransactionType.expense, 1200, year: 2025, month: 12);
        await add(db, TransactionType.income, 3400, month: 1);
        await add(db, TransactionType.expense, 99, year: 2025, month: 10);
      },
    );
    containerOf(tester)
        .read(dashboardMonthProvider.notifier)
        .select(YearMonth(2026, 2));
    await tester.pumpAndSettle();

    expect(labels(tester), ['sept.', 'oct.', 'nov.', 'déc.', 'janv.', 'févr.']);
    expect(bars(tester), [
      (0, 0),
      (0, 99),
      (0, 0),
      (0, 1200),
      (3400, 0),
      (0, 0),
    ]);
  });

  testWidgets('autre devise : mention, jamais additionnée', (tester) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await add(db, TransactionType.expense, 5000);
        await add(db, TransactionType.income, 9900, currency: Currency.eur);
      },
    );

    expect(bars(tester).last, (0, 5000));
    expect(
      tester.widget<Text>(find.byKey(const Key('trendOtherCurrencies'))).data,
      'Revenus et dépenses en EUR non inclus',
    );
  });

  testWidgets('masquée sans transaction dans la fenêtre', (tester) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await add(db, TransactionType.expense, 700, month: 3);
        await add(db, TransactionType.expense, 100, currency: Currency.eur);
      },
    );
    // Novembre : seulement de l'euro ; mars hors de juin–novembre.
    expect(trendCard, findsNothing);

    await tap(tester, find.byTooltip('Mois précédent'));
    await tap(tester, find.byTooltip('Mois précédent'));
    await tap(tester, find.byTooltip('Mois précédent'));
    // Août : la fenêtre mars–août contient mars.
    expect(trendCard, findsOneWidget);
  });

  testWidgets('lecteur d\'écran : chaque mois et ses montants', (tester) async {
    final handle = tester.ensureSemantics();
    await openDashboard(tester, seed: seed);

    String money(int minor) => Money(minor, Currency.xof).format('fr');
    final label = tester
        .getSemantics(find.byKey(const Key('monthlyTrendChart')))
        .label;
    expect(
      label,
      contains(
        'juin 2026 : revenus ${money(100000)}, dépenses ${money(40000)}',
      ),
    );
    expect(
      label,
      contains('août 2026 : revenus ${money(0)}, dépenses ${money(0)}'),
    );
    expect(
      label,
      contains(
        'novembre 2026 : revenus ${money(250000)}, dépenses ${money(5000)}',
      ),
    );
    expect(find.bySemanticsLabel('Choisir juin 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Choisir novembre 2026'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('mise à jour en direct après un ajout', (tester) async {
    final db = await openDashboard(tester, seed: seed);

    await add(db, TransactionType.expense, 45000, month: 7);
    await tester.pumpAndSettle();

    expect(bars(tester)[1], (0, 45000));
  });

  testWidgets('en anglais', (tester) async {
    await openDashboard(
      tester,
      locale: const Locale('en'),
      seed: (db) async {
        await seed(db);
        await add(db, TransactionType.expense, 100, currency: Currency.usd);
      },
    );

    expect(find.text('Last 6 months'), findsOneWidget);
    expect(labels(tester), ['Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov']);
    expect(
      find.text('Income and expenses in USD not included'),
      findsOneWidget,
    );
  });

  // Écran étroit (360 dp) : la police des tests est environ deux fois plus
  // large que Roboto (voir debt_tile_narrow_test.dart).
  for (final locale in ['fr', 'en']) {
    testWidgets('360 dp, $locale, très grands montants', (tester) async {
      await openDashboard(
        tester,
        locale: Locale(locale),
        size: const Size(360, 2600),
        seed: (db) async {
          for (var month = 6; month <= 11; month++) {
            await add(db, TransactionType.income, 999999999, month: month);
            await add(db, TransactionType.expense, 750000000, month: month);
          }
          await add(db, TransactionType.expense, 1, currency: Currency.eur);
        },
      );

      expect(trendCard, findsOneWidget);
      // Un débordement de mise en page fait échouer le test.
      expect(tester.takeException(), isNull);
    });
  }
}
