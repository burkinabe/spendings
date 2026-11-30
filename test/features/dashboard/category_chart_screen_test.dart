import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/dashboard/presentation/dashboard_screen.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/transactions/data/transaction_list.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';

import '../../helpers.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String money(int minor, [Currency currency = Currency.xof]) =>
    Money(minor, currency).format('fr');

String percent(int value, [String locale = 'fr']) =>
    NumberFormat.percentPattern(locale).format(value / 100);

/// Identifiant de la catégorie par défaut [key].
Future<String> categoryId(AppDatabase db, String key) async =>
    (await (db.select(
      db.categories,
    )..where((c) => c.key.equals(key))).getSingle()).id;

/// Une transaction de [minor] le [day] du mois [month] 2026.
Future<void> add(
  AppDatabase db,
  String categoryKeyOrId,
  int minor, {
  int month = 11,
  int day = 10,
  Currency currency = Currency.xof,
  TransactionType type = TransactionType.expense,
  bool byId = false,
}) async {
  await TransactionRepository(db, () => testNow).addTransaction(
    type: type,
    amount: Money(minor, currency),
    date: LocalDate(2026, month, day),
    categoryId: byId ? categoryKeyOrId : await categoryId(db, categoryKeyOrId),
  );
}

/// Novembre : alimentation 6 000, transport 3 000, logement 1 000 ;
/// octobre : santé 700.
Future<void> seedNovember(AppDatabase db) async {
  await add(db, 'food', 6000);
  await add(db, 'transport', 3000);
  await add(db, 'housing', 1000);
  await add(db, 'health', 700, month: 10);
}

/// L'application sur l'Accueil, assez haute pour toutes les cartes.
Future<AppDatabase> openDashboard(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
  Size size = const Size(800, 2400),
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

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

final chartCard = find.byKey(const Key('categoryChart'));

/// Clés des lignes de la légende, dans l'ordre affiché.
List<String> rowKeys(WidgetTester tester) => [
  for (final element
      in find
          .descendant(of: chartCard, matching: find.byType(InkWell))
          .evaluate())
    if (element.widget.key case ValueKey<String>(:final value)) value,
];

void main() {
  testWidgets('entre le mois et les dettes : ordre, montants, %', (
    tester,
  ) async {
    late String food;
    late String transport;
    late String housing;
    await openDashboard(
      tester,
      seed: (db) async {
        await seedNovember(db);
        food = await categoryId(db, 'food');
        transport = await categoryId(db, 'transport');
        housing = await categoryId(db, 'housing');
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

    expect(find.text('Dépenses par catégorie'), findsOneWidget);
    final top = tester.getTopLeft(chartCard).dy;
    expect(
      top,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.byType(MonthSummaryCard)).dy,
      ),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('debtSummary'))).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(chartCard).dy),
    );

    expect(textOf(tester, 'categoryChartTotal'), money(10000));
    expect(rowKeys(tester), [
      'categorySlice:$food',
      'categorySlice:$transport',
      'categorySlice:$housing',
    ]);
    expect(find.text('Alimentation'), findsOneWidget);
    expect(textOf(tester, 'categoryAmount:$food'), money(6000));
    expect(textOf(tester, 'categoryPercent:$food'), percent(60));
    expect(textOf(tester, 'categoryPercent:$transport'), percent(30));
    expect(textOf(tester, 'categoryPercent:$housing'), percent(10));
    expect(find.text('Autres'), findsNothing);
    expect(find.byKey(const Key('categoryOtherCurrencies')), findsNothing);
    expect(
      find.bySemanticsLabel('Dépenses par catégorie, total ${money(10000)}'),
      findsOneWidget,
    );
  });

  testWidgets('7 catégories : « Autres » ; toucher ouvre le filtre groupé', (
    tester,
  ) async {
    final keys = [
      'food',
      'transport',
      'housing',
      'utilities',
      'phone_internet',
      'health',
      'education',
    ];
    late List<String> ids;
    await openDashboard(
      tester,
      seed: (db) async {
        ids = [for (final key in keys) await categoryId(db, key)];
        for (final (i, key) in keys.indexed) {
          await add(db, key, 7000 - 1000 * i);
        }
      },
    );

    expect(rowKeys(tester), [
      for (final id in ids.take(5)) 'categorySlice:$id',
      'categorySlice:others',
    ]);
    expect(find.text('Autres'), findsOneWidget);
    expect(textOf(tester, 'categoryAmount:others'), money(3000));

    await tap(tester, find.byKey(const Key('categorySlice:others')));

    expect(appBarTitle('Transactions'), findsOneWidget);
    expect(
      containerOf(tester).read(transactionFilterProvider),
      TransactionFilter(
        month: YearMonth(2026, 11),
        type: TransactionType.expense,
        categoryIds: {ids[5], ids[6]},
      ),
    );
  });

  testWidgets('toucher une catégorie ouvre Transactions filtré', (
    tester,
  ) async {
    late String transport;
    await openDashboard(
      tester,
      seed: (db) async {
        await seedNovember(db);
        transport = await categoryId(db, 'transport');
      },
    );
    // Un filtre existant est remplacé.
    containerOf(tester)
        .read(transactionFilterProvider.notifier)
        .setType(TransactionType.income, []);

    await tap(tester, find.byKey(Key('categorySlice:$transport')));

    expect(appBarTitle('Transactions'), findsOneWidget);
    expect(
      containerOf(tester).read(transactionFilterProvider),
      TransactionFilter(
        month: YearMonth(2026, 11),
        type: TransactionType.expense,
        categoryIds: {transport},
      ),
    );
  });

  testWidgets('autre devise : mention, jamais additionnée', (tester) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await add(db, 'food', 5000);
        await add(db, 'food', 1500, currency: Currency.usd);
        await add(db, 'transport', 2500, currency: Currency.eur);
      },
    );

    expect(textOf(tester, 'categoryChartTotal'), money(5000));
    expect(
      textOf(tester, 'categoryOtherCurrencies'),
      'Dépenses en EUR, USD non incluses',
    );
  });

  testWidgets('suit le mois ; masquée sans dépense', (tester) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await seedNovember(db);
        // Septembre : un revenu seulement.
        await add(db, 'salary', 90000, month: 9, type: TransactionType.income);
      },
    );

    await tap(tester, find.byTooltip('Mois précédent'));
    expect(find.text('octobre 2026'), findsOneWidget);
    expect(textOf(tester, 'categoryChartTotal'), money(700));
    expect(find.text('Santé'), findsOneWidget);
    expect(textOf(tester, 'categoryPercent:${_only(tester)}'), percent(100));

    // Revenus seulement : pas de graphique.
    await tap(tester, find.byTooltip('Mois précédent'));
    expect(find.byType(MonthSummaryCard), findsOneWidget);
    expect(chartCard, findsNothing);

    // Aucune transaction.
    await tap(tester, find.byTooltip('Mois précédent'));
    expect(find.text('Aucune transaction en août 2026.'), findsOneWidget);
    expect(chartCard, findsNothing);
  });

  testWidgets('catégorie archivée et part minuscule', (tester) async {
    late String housing;
    await openDashboard(
      tester,
      seed: (db) async {
        await add(db, 'food', 100000);
        await add(db, 'housing', 300);
        housing = await categoryId(db, 'housing');
        await CategoryRepository(db, () => testNow).archive(housing);
      },
    );

    expect(find.text('Logement'), findsOneWidget);
    expect(textOf(tester, 'categoryPercent:$housing'), '< 1 %');
  });

  testWidgets('mise à jour en direct après un ajout', (tester) async {
    final db = await openDashboard(tester, seed: seedNovember);

    await add(db, 'housing', 9000);
    await tester.pumpAndSettle();

    final housing = await tester.runAsync(() => categoryId(db, 'housing'));
    expect(textOf(tester, 'categoryChartTotal'), money(19000));
    expect(rowKeys(tester).first, 'categorySlice:$housing');
    expect(textOf(tester, 'categoryAmount:$housing'), money(10000));
  });

  testWidgets('en anglais', (tester) async {
    await openDashboard(
      tester,
      locale: const Locale('en'),
      seed: (db) async {
        final keys = [
          'food',
          'transport',
          'housing',
          'utilities',
          'phone_internet',
          'health',
          'education',
        ];
        for (final (i, key) in keys.indexed) {
          await add(db, key, 700000 - 100000 * i);
        }
        await add(db, 'leisure', 1);
        await add(db, 'food', 100, currency: Currency.eur);
      },
    );

    expect(find.text('Spending by category'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('Expenses in EUR not included'), findsOneWidget);
    expect(find.text(percent(25, 'en')), findsOneWidget);
  });

  // Écran étroit (360 dp) : la police des tests est environ deux fois plus
  // large que Roboto (voir debt_tile_narrow_test.dart).
  for (final locale in ['fr', 'en']) {
    testWidgets('360 dp, $locale, noms longs et grands montants', (
      tester,
    ) async {
      await openDashboard(
        tester,
        locale: Locale(locale),
        size: const Size(360, 2400),
        seed: (db) async {
          final long = await CategoryRepository(db, () => testNow).create(
            name: 'Cotisations tontine du quartier et frais divers',
            type: CategoryType.expense,
            icon: 'groups',
            color: 0xFF6A1B9A,
          );
          await add(db, long.id, 999999999, byId: true);
          await add(db, 'utilities', 150000000);
          await add(db, 'phone_internet', 75000000);
          for (final key in ['food', 'transport', 'housing', 'health']) {
            await add(db, key, 1234567);
          }
          await add(db, 'leisure', 1);
          await add(db, 'food', 99999, currency: Currency.eur);
        },
      );

      expect(chartCard, findsOneWidget);
      expect(find.byKey(const Key('categorySlice:others')), findsOneWidget);
      // Un débordement de mise en page fait échouer le test.
      expect(tester.takeException(), isNull);
    });
  }
}

/// Identifiant de la seule catégorie affichée.
String _only(WidgetTester tester) =>
    rowKeys(tester).single.substring('categorySlice:'.length);
