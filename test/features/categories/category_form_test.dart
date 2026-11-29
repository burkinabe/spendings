import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/router.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/presentation/categories_screen.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/l10n/app_localizations.dart';

import '../../helpers.dart';

const _nameField = Key('categoryNameField');

CategoryRepository repositoryOf(AppDatabase db) =>
    CategoryRepository(db, () => testNow);

Future<CategoryRow> rowOf(AppDatabase db, String id) =>
    (db.select(db.categories)..where((t) => t.id.equals(id))).getSingle();

Future<CategoryRow> rowNamed(AppDatabase db, String name) =>
    (db.select(db.categories)..where((t) => t.name.equals(name))).getSingle();

/// L'écran Réglages › Catégories.
Future<AppDatabase> openCategories(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
}) async {
  final db = await pumpApp(tester, locale: locale);
  if (seed != null) await seed(db);
  await tapTab(tester, Icons.settings_outlined);
  await tester.tap(find.byIcon(Icons.category_outlined));
  await tester.pumpAndSettle();
  return db;
}

Finder get categoriesList => find.descendant(
  of: find.byType(CategoriesScreen),
  matching: find.byType(Scrollable),
);

/// Fait défiler la liste des catégories jusqu'à [finder].
Future<void> scrollTo(WidgetTester tester, Finder finder) =>
    tester.scrollUntilVisible(finder, 50, scrollable: categoriesList);

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openTile(WidgetTester tester, String name) async {
  final tile = find.widgetWithText(CategoryTile, name);
  await scrollTo(tester, tile);
  // Au milieu de l'écran : ni sous le bouton « + » ni sous les onglets.
  await Scrollable.ensureVisible(tester.element(tile), alignment: 0.5);
  await tester.pumpAndSettle();
  await tap(tester, tile);
}

Future<void> save(WidgetTester tester) => tap(tester, find.text('Enregistrer'));

/// Choisit une icône ou une couleur de la grille (défile si besoin).
Future<void> pick(WidgetTester tester, String key) async {
  final swatch = find.byKey(Key(key));
  await tester.ensureVisible(swatch);
  await tester.pumpAndSettle();
  await tap(tester, swatch);
}

String nameText(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_nameField)).controller!.text;

void main() {
  testWidgets('créer une catégorie de revenu', (tester) async {
    final db = await openCategories(tester);

    await tap(tester, find.byTooltip('Nouvelle catégorie'));
    expect(appBarTitle('Nouvelle catégorie'), findsOneWidget);
    await tap(tester, find.text('Revenu'));
    await tester.enterText(find.byKey(_nameField), '  Tontine ');
    await pick(tester, 'icon:savings');
    await pick(tester, 'color:ff00695c');
    await save(tester);

    expect(find.text('Catégorie créée'), findsOneWidget);
    await scrollTo(tester, find.text('Tontine'));
    final row = await rowNamed(db, 'Tontine');
    expect(row.type.name, 'income');
    expect(row.icon, 'savings');
    expect(row.color, 0xFF00695C);
    expect(row.key, isNull);
    // En fin de liste des revenus.
    final tiles = tester
        .widgetList<CategoryTile>(find.byType(CategoryTile))
        .map(
          (t) => t.category.displayName(
            lookupAppLocalizations(const Locale('fr')),
          ),
        )
        .toList();
    expect(tiles.last, 'Tontine');
  });

  testWidgets('nom vide ou déjà pris : refusé, rien n\'est écrit', (
    tester,
  ) async {
    final db = await openCategories(tester);
    final before = await db.select(db.categories).get();

    await tap(tester, find.byTooltip('Nouvelle catégorie'));
    await save(tester);
    expect(find.text('Saisissez un nom.'), findsOneWidget);

    await tester.enterText(find.byKey(_nameField), ' TRANSPORT ');
    await save(tester);
    expect(find.text('Une catégorie porte déjà ce nom.'), findsOneWidget);
    expect(await db.select(db.categories).get(), hasLength(before.length));

    // Le même nom est permis dans l'autre type.
    await tap(tester, find.text('Revenu'));
    expect(find.text('Une catégorie porte déjà ce nom.'), findsNothing);
    await save(tester);
    expect(find.text('Catégorie créée'), findsOneWidget);
  });

  testWidgets('modifier une catégorie par défaut ; type figé', (tester) async {
    final db = await openCategories(tester);

    await openTile(tester, 'Transport');
    expect(appBarTitle('Modifier la catégorie'), findsOneWidget);
    expect(nameText(tester), 'Transport');
    expect(find.text('Le type ne peut plus être changé.'), findsOneWidget);
    final selector = tester.widget<SegmentedButton<Object>>(
      find.byKey(const Key('categoryTypeSelector')),
    );
    expect(selector.onSelectionChanged, isNull);

    await tester.enterText(find.byKey(_nameField), 'Moto');
    await pick(tester, 'icon:motorcycle');
    await save(tester);

    expect(find.text('Catégorie modifiée'), findsOneWidget);
    expect(find.widgetWithText(CategoryTile, 'Moto'), findsOneWidget);
    final row = await rowOf(db, defaultCategoryId('transport'));
    expect(row.name, 'Moto');
    expect(row.icon, 'motorcycle');
    expect(row.key, 'transport');
  });

  testWidgets('nom d\'origine gardé : il suit la langue (D8)', (tester) async {
    final db = await openCategories(tester);
    await repositoryOf(db).update(
      id: defaultCategoryId('food'),
      name: 'Courses',
      icon: 'restaurant',
      color: 0xFFE65100,
    );
    await tester.pumpAndSettle();

    await openTile(tester, 'Courses');
    await tester.enterText(find.byKey(_nameField), 'Alimentation');
    await save(tester);

    expect((await rowOf(db, defaultCategoryId('food'))).name, isNull);
  });

  testWidgets('enregistrer sans changement : rien n\'est écrit', (
    tester,
  ) async {
    final db = await openCategories(tester);
    final before = await rowOf(db, defaultCategoryId('food'));

    await openTile(tester, 'Alimentation');
    await save(tester);

    expect(find.byType(CategoriesScreen), findsOneWidget);
    expect(find.text('Catégorie modifiée'), findsNothing);
    expect(await rowOf(db, defaultCategoryId('food')), before);
  });

  testWidgets('archiver avec « Annuler », puis restaurer depuis la liste', (
    tester,
  ) async {
    final db = await openCategories(tester);
    final id = defaultCategoryId('transport');

    await openTile(tester, 'Transport');
    await tap(tester, find.byTooltip('Archiver'));

    expect(find.text('« Transport » archivée'), findsOneWidget);
    expect((await rowOf(db, id)).archivedAt, isNotNull);
    await scrollTo(tester, find.text('archivée'));
    expect(find.text('Archivées'), findsOneWidget);

    await tap(tester, find.text('Annuler'));
    expect((await rowOf(db, id)).archivedAt, isNull);
    expect(find.text('Archivées'), findsNothing);

    // Archivée de nouveau, puis « Restaurer » dans la section Archivées.
    await repositoryOf(db).archive(id);
    await tester.pumpAndSettle();
    final restore = find.widgetWithText(TextButton, 'Restaurer');
    await scrollTo(tester, restore);
    await tap(tester, restore);

    expect(find.text('« Transport » restaurée'), findsOneWidget);
    expect((await rowOf(db, id)).archivedAt, isNull);
    expect(find.text('Archivées'), findsNothing);
  });

  testWidgets('formulaire d\'une catégorie archivée : bandeau, Restaurer', (
    tester,
  ) async {
    final db = await openCategories(tester);
    await repositoryOf(db).archive(defaultCategoryId('salary'));
    await tester.pumpAndSettle();

    await openTile(tester, 'Salaire');
    expect(
      find.text(
        'Cette catégorie est archivée : elle n\'est plus proposée à la saisie.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.byTooltip('Restaurer'));

    expect(find.text('« Salaire » restaurée'), findsOneWidget);
    expect((await rowOf(db, defaultCategoryId('salary'))).archivedAt, isNull);
  });

  testWidgets('catégorie introuvable : état vide', (tester) async {
    await openCategories(tester);

    unawaited(
      GoRouter.of(tester.element(find.byType(CategoriesScreen)))
          .push(AppRoutes.editCategory('00000000-0000-4000-8000-000000000000')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cette catégorie n\'existe plus.'), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
    expect(find.byTooltip('Archiver'), findsNothing);
  });

  group('catégorie archivée et transactions', () {
    late String transactionId;

    Future<AppDatabase> seed(WidgetTester tester) async {
      final db = await pumpApp(tester);
      final created = await TransactionRepository(db, () => testNow)
          .addTransaction(
            type: TransactionType.expense,
            amount: Money(1500, Currency.xof),
            date: LocalDate(2026, 11, 28),
            categoryId: defaultCategoryId('transport'),
          );
      transactionId = created.id;
      await repositoryOf(db).archive(defaultCategoryId('transport'));
      await tapTab(tester, Icons.receipt_long_outlined);
      return db;
    }

    testWidgets('reste affichée dans la liste, absente de la saisie et des '
        'filtres', (tester) async {
      await seed(tester);

      expect(find.widgetWithText(ListTile, 'Transport'), findsOneWidget);

      await tap(tester, find.byKey(const Key('categoryFilter')));
      expect(find.widgetWithText(CheckboxListTile, 'Alimentation'), findsOne);
      expect(find.widgetWithText(CheckboxListTile, 'Transport'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Ajouter une transaction'));
      expect(find.text('Alimentation'), findsOneWidget);
      expect(find.text('Transport'), findsNothing);
      expect(find.text('Transport (archivée)'), findsNothing);
    });

    testWidgets('modifier la transaction garde sa catégorie archivée', (
      tester,
    ) async {
      final db = await seed(tester);

      await tap(tester, find.widgetWithText(ListTile, 'Transport'));
      expect(find.text('Transport (archivée)'), findsOneWidget);
      expect(find.text('Catégorie inconnue'), findsNothing);
      await tester.enterText(find.byKey(const Key('amountField')), '2000');
      await save(tester);

      final row = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(transactionId))).getSingle();
      expect(row.amountMinor, 2000);
      expect(row.categoryId, defaultCategoryId('transport'));
    });
  });

  testWidgets('formulaire en anglais', (tester) async {
    await openCategories(tester, locale: const Locale('en'));

    await tap(tester, find.byTooltip('New category'));
    expect(appBarTitle('New category'), findsOneWidget);
    await tap(tester, find.text('Save'));
    expect(find.text('Enter a name.'), findsOneWidget);
    await tester.enterText(find.byKey(_nameField), 'food');
    await tap(tester, find.text('Save'));
    expect(find.text('A category already has this name.'), findsOneWidget);
  });
}
