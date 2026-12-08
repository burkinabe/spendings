import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/theme.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/dashboard/presentation/dashboard_screen.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';
import 'package:spendings/features/transactions/data/transaction_list.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';
import 'package:spendings/features/transactions/presentation/amount_format.dart';

import '../../helpers.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String fr(int minor, [Currency currency = Currency.xof]) =>
    formatSigned(Money(minor, currency), 'fr');

/// Ajoute une transaction de [minor] le [day] du mois [month] 2026, dans
/// une catégorie par défaut du bon sens.
Future<void> add(
  AppDatabase db,
  TransactionType type,
  int minor, {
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
    date: LocalDate(2026, month, day),
    categoryId: category.id,
  );
}

/// Novembre 2026 : 250 000 de revenus, 5 000 de dépenses ; octobre : une
/// dépense de 700.
Future<void> seedNovember(AppDatabase db) async {
  await add(db, TransactionType.income, 250000, day: 1);
  await add(db, TransactionType.expense, 3500, day: 20);
  await add(db, TransactionType.expense, 1500, day: 28);
  await add(db, TransactionType.expense, 700, month: 10);
}

/// L'application ouverte sur l'Accueil, avec [seed] en base.
Future<AppDatabase> openDashboard(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
}) async {
  final db = await pumpApp(tester, locale: locale);
  if (seed != null) {
    await seed(db);
    await tester.pumpAndSettle();
  }
  return db;
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

Color? colorOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).style?.color;

bool nextEnabled(WidgetTester tester) =>
    tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.chevron_right),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed !=
    null;

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

void main() {
  testWidgets('aucune transaction : « première dépense » et son bouton', (
    tester,
  ) async {
    await openDashboard(tester);

    expect(appBarTitle('Accueil'), findsOneWidget);
    expect(find.text('Ajoutez votre première dépense.'), findsOneWidget);
    expect(find.byType(MonthSummaryCard), findsNothing);

    await tap(tester, find.text('Ajouter une dépense'));
    expect(appBarTitle('Nouvelle dépense'), findsOneWidget);
  });

  testWidgets('mois en cours : totaux, couleurs, › inactif', (tester) async {
    await openDashboard(tester, seed: seedNovember);

    expect(find.text('novembre 2026'), findsOneWidget);
    expect(nextEnabled(tester), isFalse);
    expect(find.byType(MonthSummaryCard), findsOneWidget);
    // Une seule devise : pas de code en titre (D3).
    expect(find.text('XOF'), findsNothing);

    expect(textOf(tester, 'income:XOF'), fr(250000));
    expect(textOf(tester, 'expense:XOF'), fr(-5000));
    expect(textOf(tester, 'balance:XOF'), fr(245000));
    final green = AppColors.light.income;
    expect(colorOf(tester, 'income:XOF'), green);
    expect(colorOf(tester, 'expense:XOF'), isNot(green));
    expect(colorOf(tester, 'balance:XOF'), green);
  });

  testWidgets('‹ et › changent de mois ; mois sans transaction', (
    tester,
  ) async {
    await openDashboard(tester, seed: seedNovember);

    await tap(tester, find.byTooltip('Mois précédent'));
    expect(find.text('octobre 2026'), findsOneWidget);
    expect(nextEnabled(tester), isTrue);
    expect(textOf(tester, 'expense:XOF'), fr(-700));
    expect(textOf(tester, 'balance:XOF'), fr(-700));
    // Solde négatif : couleur du texte, pas le vert.
    expect(colorOf(tester, 'balance:XOF'), isNot(AppColors.light.income));

    await tap(tester, find.byTooltip('Mois précédent'));
    expect(find.text('Aucune transaction en septembre 2026.'), findsOneWidget);
    expect(find.byType(MonthSummaryCard), findsNothing);

    await tap(tester, find.byTooltip('Mois suivant'));
    await tap(tester, find.byTooltip('Mois suivant'));
    expect(find.text('novembre 2026'), findsOneWidget);
    expect(nextEnabled(tester), isFalse);
  });

  testWidgets('deux devises : une carte chacune, devise par défaut d\'abord', (
    tester,
  ) async {
    final db = await openDashboard(
      tester,
      seed: (db) async {
        await add(db, TransactionType.expense, 5000);
        await add(db, TransactionType.income, 10000, currency: Currency.eur);
      },
    );

    List<String> cardCodes() => tester
        .widgetList<MonthSummaryCard>(find.byType(MonthSummaryCard))
        .map((c) => c.summary.currency.code)
        .toList();

    expect(cardCodes(), ['XOF', 'EUR']);
    // Une fois sur la carte, une fois sur la puce du sélecteur de devise.
    expect(find.text('XOF'), findsNWidgets(2));
    expect(find.text('EUR'), findsNWidgets(2));
    expect(textOf(tester, 'balance:XOF'), fr(-5000));
    expect(textOf(tester, 'balance:EUR'), fr(10000, Currency.eur));

    await SettingsRepository(db).setDefaultCurrency(Currency.eur);
    await tester.pumpAndSettle();
    expect(cardCodes(), ['EUR', 'XOF']);
  });

  testWidgets('toucher une carte ouvre Transactions filtré sur le mois', (
    tester,
  ) async {
    await openDashboard(tester, seed: seedNovember);
    // Un filtre de type existant est remplacé (D5).
    containerOf(tester)
        .read(transactionFilterProvider.notifier)
        .setType(TransactionType.income, []);

    await tap(tester, find.byTooltip('Mois précédent'));
    await tap(tester, find.byType(MonthSummaryCard));

    expect(appBarTitle('Transactions'), findsOneWidget);
    expect(
      containerOf(tester).read(transactionFilterProvider),
      TransactionFilter(month: YearMonth(2026, 10)),
    );
    expect(find.text('octobre 2026'), findsOneWidget);
  });

  testWidgets('mise à jour en direct après un ajout', (tester) async {
    final db = await openDashboard(tester, seed: seedNovember);

    await add(db, TransactionType.expense, 45000, day: 27);
    await tester.pumpAndSettle();

    expect(textOf(tester, 'expense:XOF'), fr(-50000));
    expect(textOf(tester, 'balance:XOF'), fr(200000));
  });

  testWidgets('en anglais', (tester) async {
    await openDashboard(tester, locale: const Locale('en'));
    expect(appBarTitle('Home'), findsOneWidget);
    expect(find.text('Add your first expense.'), findsOneWidget);
    expect(find.text('Add an expense'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('en anglais, avec des transactions', (tester) async {
    await openDashboard(tester, locale: const Locale('en'), seed: seedNovember);

    for (final label in ['Income', 'Expenses', 'Balance']) {
      expect(find.text(label), findsOneWidget);
    }
    await tap(tester, find.byTooltip('Previous month'));
    await tap(tester, find.byTooltip('Previous month'));
    expect(find.text('No transactions in September 2026.'), findsOneWidget);
  });
}
