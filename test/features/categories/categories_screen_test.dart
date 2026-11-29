import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/features/categories/presentation/categories_screen.dart';

import '../../helpers.dart';

Future<void> openCategories(WidgetTester tester) async {
  await tapTab(tester, Icons.settings_outlined);
  await tester.tap(find.byIcon(Icons.category_outlined));
  await tester.pumpAndSettle();
}

/// Fait défiler jusqu'au texte puis vérifie sa présence.
Future<void> expectVisible(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    // Petit pas : un grand saut peut dépasser la ligne en bout de liste.
    50,
    scrollable: find.descendant(
      of: find.byType(CategoriesScreen),
      matching: find.byType(Scrollable),
    ),
  );
  expect(find.text(text), findsOneWidget);
}

void main() {
  testWidgets('Réglages ouvre la liste des catégories', (tester) async {
    await pumpApp(tester);
    await openCategories(tester);

    expect(appBarTitle('Catégories'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Dépenses'), findsOneWidget);
    expect(find.text('Alimentation'), findsOneWidget);
  });

  testWidgets('affiche les 15 catégories en français, par section', (
    tester,
  ) async {
    await pumpApp(tester);
    await openCategories(tester);

    for (final name in [
      'Alimentation',
      'Transport',
      'Logement',
      'Factures (eau, électricité)',
      'Téléphone et Internet',
      'Santé',
      'Éducation',
      'Achats',
      'Loisirs',
      'Famille et dons',
      'Autres dépenses',
      'Revenus',
      'Salaire',
      'Ventes et activité',
      'Cadeaux reçus',
      'Autres revenus',
    ]) {
      await expectVisible(tester, name);
    }
  });

  testWidgets('les sections sont dans l\'ordre Dépenses puis Revenus', (
    tester,
  ) async {
    await pumpApp(tester);
    await openCategories(tester);
    await expectVisible(tester, 'Autres revenus');

    final tiles = tester.widgetList<CategoryTile>(
      find.byType(CategoryTile, skipOffstage: false),
    );
    expect(tiles.first.category.key, isNot('salary'));
    expect(tiles.last.category.key, 'other_income');
  });

  testWidgets('les noms suivent la langue (anglais)', (tester) async {
    await pumpApp(tester, locale: const Locale('en'));
    await openCategories(tester);

    expect(appBarTitle('Categories'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    await expectVisible(tester, 'Gifts received');
  });

  testWidgets('retour vers Réglages', (tester) async {
    await pumpApp(tester);
    await openCategories(tester);

    // tester.pageBack() cherche le BackButton de package:flutter/material,
    // pas celui de material_ui : on vise le bouton directement.
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(appBarTitle('Réglages'), findsOneWidget);
  });
}
