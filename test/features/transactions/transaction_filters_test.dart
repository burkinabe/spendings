import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/transactions_screen.dart';

import '../../helpers.dart';

String xof(int signedMinor, [String locale = 'fr']) =>
    formatSigned(Money(signedMinor, Currency.xof), locale);

/// Novembre : alimentation 1 000 et transport 500 le 28, salaire 10 000 le
/// 27 ; octobre : alimentation 2 000 le 15.
Future<void> seed(AppDatabase db) async {
  final repository = TransactionRepository(db, () => testNow);
  Future<void> add(
    int amount,
    LocalDate date,
    String category, [
    TransactionType type = TransactionType.expense,
  ]) => repository.addTransaction(
    type: type,
    amount: Money(amount, Currency.xof),
    date: date,
    categoryId: defaultCategoryId(category),
  );
  await add(2000, LocalDate(2026, 10, 15), 'food');
  await add(10000, LocalDate(2026, 11, 27), 'salary', TransactionType.income);
  await add(1000, LocalDate(2026, 11, 28), 'food');
  await add(500, LocalDate(2026, 11, 28), 'transport');
}

Future<AppDatabase> openList(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
}) async {
  final db = await pumpApp(tester, locale: locale);
  await seed(db);
  await tapTab(tester, Icons.receipt_long_outlined);
  return db;
}

Finder get rows => find.byType(TransactionTile);

Finder chip(String key) => find.byKey(Key(key));

String chipLabel(WidgetTester tester, String key) =>
    (tester.widget<FilterChip>(chip(key)).label as Text).data!;

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> chooseType(WidgetTester tester, String label) async {
  await tap(tester, chip('typeFilter'));
  await tap(tester, find.widgetWithText(MenuItemButton, label));
}

Future<void> chooseCategories(WidgetTester tester, List<String> names) async {
  await tap(tester, chip('categoryFilter'));
  for (final name in names) {
    final tile = find.widgetWithText(CheckboxListTile, name);
    // La feuille ne construit que les lignes visibles.
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tap(tester, tile);
  }
  await tap(tester, find.text('Appliquer'));
}

Finder inSummary(String text) => find.descendant(
  of: find.byKey(const Key('selectionSummary')),
  matching: find.text(text),
);

void main() {
  testWidgets('sans filtre : liste complète, ni total ni Effacer', (
    tester,
  ) async {
    await openList(tester);

    expect(rows, findsNWidgets(4));
    expect(chip('clearFilters'), findsNothing);
    expect(find.byKey(const Key('selectionSummary')), findsNothing);
  });

  testWidgets('mois : mois en cours, navigation, › inactive', (tester) async {
    await openList(tester);

    await tap(tester, chip('monthFilter'));
    expect(find.text('novembre 2026'), findsOneWidget);
    expect(rows, findsNWidgets(3));
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(next.onPressed, isNull);

    await tap(tester, find.byTooltip('Mois précédent'));
    expect(find.text('octobre 2026'), findsOneWidget);
    expect(rows, findsOneWidget);
    expect(find.widgetWithText(ListTile, xof(-2000)), findsOneWidget);

    await tap(tester, find.byTooltip('Mois suivant'));
    expect(find.text('novembre 2026'), findsOneWidget);

    await tap(tester, chip('monthFilter'));
    expect(find.text('novembre 2026'), findsNothing);
    expect(rows, findsNWidgets(4));
  });

  testWidgets('type : revenus seulement, libellé de la puce', (tester) async {
    await openList(tester);

    await chooseType(tester, 'Revenus');

    expect(chipLabel(tester, 'typeFilter'), 'Revenus');
    expect(rows, findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Salaire'), findsOneWidget);

    await chooseType(tester, 'Tout');
    expect(chipLabel(tester, 'typeFilter'), 'Type');
    expect(rows, findsNWidgets(4));
  });

  testWidgets('catégories : une, puis deux ; total du jour filtré', (
    tester,
  ) async {
    await openList(tester);

    await chooseCategories(tester, ['Alimentation']);
    expect(chipLabel(tester, 'categoryFilter'), 'Alimentation');
    expect(rows, findsNWidgets(2));
    // En-tête du 28 : seulement l'alimentation (D4).
    expect(find.text(xof(-1000)), findsNWidgets(2));
    expect(find.text(xof(-1500)), findsNothing);

    await chooseCategories(tester, ['Transport']);
    expect(chipLabel(tester, 'categoryFilter'), '2 catégories');
    expect(rows, findsNWidgets(3));
  });

  testWidgets('un type choisi limite et nettoie les catégories', (
    tester,
  ) async {
    await openList(tester);
    await chooseCategories(tester, ['Alimentation', 'Salaire']);
    expect(chipLabel(tester, 'categoryFilter'), '2 catégories');

    await chooseType(tester, 'Revenus');
    expect(chipLabel(tester, 'categoryFilter'), 'Salaire');

    await tap(tester, chip('categoryFilter'));
    expect(find.widgetWithText(CheckboxListTile, 'Alimentation'), findsNothing);
    expect(find.widgetWithText(CheckboxListTile, 'Salaire'), findsOneWidget);
    await tap(tester, find.text('Tout effacer'));
    await tap(tester, find.text('Appliquer'));
    expect(chipLabel(tester, 'categoryFilter'), 'Catégories');
  });

  testWidgets('total de la sélection : revenus, dépenses, solde', (
    tester,
  ) async {
    await openList(tester);

    await tap(tester, chip('monthFilter'));

    expect(inSummary(xof(10000)), findsOneWidget);
    expect(inSummary(xof(-1500)), findsOneWidget);
    expect(inSummary(xof(8500)), findsOneWidget);
    expect(inSummary('Solde'), findsOneWidget);
  });

  testWidgets('Effacer retire tous les filtres', (tester) async {
    await openList(tester);
    await tap(tester, chip('monthFilter'));
    await chooseType(tester, 'Dépenses');
    expect(rows, findsNWidgets(2));

    await tap(tester, chip('clearFilters'));

    expect(rows, findsNWidgets(4));
    expect(chip('clearFilters'), findsNothing);
    expect(find.byKey(const Key('selectionSummary')), findsNothing);
  });

  testWidgets('aucun résultat : message et « Effacer les filtres »', (
    tester,
  ) async {
    await openList(tester);
    await tap(tester, chip('monthFilter'));
    await tap(tester, find.byTooltip('Mois précédent'));
    await chooseCategories(tester, ['Transport']);

    expect(
      find.text('Aucune transaction ne correspond à ces filtres.'),
      findsOneWidget,
    );
    expect(rows, findsNothing);

    await tap(tester, find.text('Effacer les filtres'));
    expect(rows, findsNWidgets(4));
  });

  testWidgets('les filtres tiennent en changeant d\'onglet', (tester) async {
    await openList(tester);
    await chooseType(tester, 'Revenus');

    await tapTab(tester, Icons.settings_outlined);
    await tapTab(tester, Icons.receipt_long_outlined);

    expect(chipLabel(tester, 'typeFilter'), 'Revenus');
    expect(rows, findsOneWidget);
  });

  testWidgets('filtres en anglais', (tester) async {
    await openList(tester, locale: const Locale('en'));

    await tap(tester, chip('monthFilter'));
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('selectionSummary')),
        matching: find.text('Balance'),
      ),
      findsOneWidget,
    );
  });
}
