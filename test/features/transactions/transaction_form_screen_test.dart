import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/router.dart';
import 'package:spendings/app/theme.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/transaction_form_screen.dart';

import '../../helpers.dart';

const _amountField = Key('amountField');
const _noteField = Key('noteField');

Finder segment(String label) => find.descendant(
  of: find.byKey(const Key('typeSelector')),
  matching: find.text(label),
);

Set<TransactionType> selectedType(WidgetTester tester) => tester
    .widget<SegmentedButton<TransactionType>>(
      find.byKey(const Key('typeSelector')),
    )
    .selected;

Future<void> openForm(WidgetTester tester) async {
  await tapTab(tester, Icons.receipt_long_outlined);
  await tester.tap(find.byType(FloatingActionButton));
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  await tester.tap(find.text('Enregistrer'));
  await tester.pumpAndSettle();
}

Future<List<TransactionRow>> rows(AppDatabase db) =>
    db.select(db.transactions).get();

void main() {
  group('parseAmount', () {
    AmountError? errorOf(String text) => parseAmount(text, Currency.xof).error;

    test('accepte un montant valide', () {
      expect(parseAmount('2 500', Currency.xof).amount?.minorUnits, 2500);
      expect(errorOf('1.500'), isNull);
    });

    test('refuse les montants vides, invalides, nuls ou trop grands', () {
      expect(errorOf(''), AmountError.required);
      expect(errorOf('   '), AmountError.required);
      expect(errorOf('abc'), AmountError.invalid);
      expect(errorOf('12,5'), AmountError.invalid);
      expect(errorOf('0'), AmountError.notPositive);
      expect(errorOf('-3'), AmountError.notPositive);
      expect(errorOf('1000000000000'), AmountError.tooLarge);
    });
  });

  testWidgets('le bouton + ouvre le formulaire plein écran, montant actif', (
    tester,
  ) async {
    await pumpApp(tester);
    await openForm(tester);

    expect(appBarTitle('Nouvelle dépense'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(_amountField),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(find.text('Aujourd\'hui'), findsOneWidget);
  });

  testWidgets('saisie en 3 interactions : montant, catégorie, Enregistrer', (
    tester,
  ) async {
    final db = await pumpApp(tester);
    await openForm(tester);

    await tester.enterText(find.byKey(_amountField), '2 500');
    await tester.tap(find.text('Alimentation'));
    await tester.pumpAndSettle();
    await save(tester);

    final saved = (await rows(db)).single;
    expect(saved.amountMinor, 2500);
    expect(saved.currency, 'XOF');
    expect(saved.categoryId, defaultCategoryId('food'));
    expect(saved.date, LocalDate(2026, 11, 28));
    expect(saved.note, isNull);
    expect(saved.type, TransactionType.expense);

    expect(find.text('Dépense enregistrée'), findsOneWidget);
    expect(appBarTitle('Transactions'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    final amount = '−${Money(2500, Currency.xof).format('fr')}';
    // Sous l'en-tête « Aujourd'hui », dont le total est le même montant.
    expect(find.text("Aujourd'hui"), findsOneWidget);
    expect(find.widgetWithText(ListTile, amount), findsOneWidget);
    expect(find.text(amount), findsNWidgets(2));
    expect(find.widgetWithText(ListTile, 'Alimentation'), findsOneWidget);
  });

  testWidgets('erreurs de saisie : rien n\'est enregistré', (tester) async {
    final db = await pumpApp(tester);
    await openForm(tester);

    await save(tester);
    expect(find.text('Saisissez un montant.'), findsOneWidget);
    expect(find.text('Choisissez une catégorie.'), findsOneWidget);

    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();
    expect(find.text('Choisissez une catégorie.'), findsNothing);

    for (final (input, message) in [
      ('abc', 'Montant invalide.'),
      ('0', 'Le montant doit être supérieur à zéro.'),
      ('1000000000000', 'Montant trop élevé.'),
    ]) {
      await tester.enterText(find.byKey(_amountField), input);
      await save(tester);
      expect(find.text(message), findsOneWidget, reason: input);
    }

    expect(await rows(db), isEmpty);
    expect(appBarTitle('Nouvelle dépense'), findsOneWidget);
  });

  testWidgets('date passée et note sont enregistrées', (tester) async {
    final db = await pumpApp(tester);
    await openForm(tester);

    await tester.enterText(find.byKey(_amountField), '700');
    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();

    await tapVisible(tester, find.text('Date'));
    await tester.tap(find.text('20'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Aujourd\'hui'), findsNothing);

    await tester.ensureVisible(find.byKey(_noteField));
    await tester.enterText(find.byKey(_noteField), '  taxi moto  ');
    await save(tester);

    final saved = (await rows(db)).single;
    expect(saved.date, LocalDate(2026, 11, 20));
    expect(saved.note, 'taxi moto');
    expect(find.textContaining('taxi moto'), findsOneWidget);
  });

  testWidgets('la dernière dépense apparaît en tête de liste', (tester) async {
    // L'horloge avance entre les deux saisies, comme dans la réalité.
    var now = testNow;
    await pumpApp(tester, clock: () => now);
    await tapTab(tester, Icons.receipt_long_outlined);

    for (final (amount, category) in [('100', 'Transport'), ('200', 'Santé')]) {
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_amountField), amount);
      await tapVisible(tester, find.text(category));
      await save(tester);
      now = now.add(const Duration(minutes: 1));
    }

    // Le message « Dépense enregistrée » ne recouvre pas le bouton « + ».
    final fab = tester.getRect(find.byType(FloatingActionButton));
    final snackBar = tester.getRect(find.byType(SnackBar));
    expect(fab.bottom, lessThanOrEqualTo(snackBar.top));

    // Le titre est une ligne (nom, puis badge « SMS » éventuel, étape
    // 4.1) : on lit son premier texte.
    final titles = [
      for (final tile in find.byType(ListTile).evaluate())
        tester
            .widget<Text>(
              find
                  .descendant(
                    of: find.byWidget((tile.widget as ListTile).title!),
                    matching: find.byType(Text),
                  )
                  .first,
            )
            .data,
    ];
    expect(titles, ['Santé', 'Transport']);
  });

  testWidgets('le formulaire est traduit en anglais', (tester) async {
    await pumpApp(tester, locale: const Locale('en'));
    await openForm(tester);

    expect(appBarTitle('New expense'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount.'), findsOneWidget);
    expect(find.text('Choose a category.'), findsOneWidget);
  });

  group('revenus', () {
    testWidgets("le formulaire s'ouvre sur Dépense", (tester) async {
      await pumpApp(tester);
      await openForm(tester);

      expect(selectedType(tester), {TransactionType.expense});
      expect(find.text('Alimentation'), findsOneWidget);
      expect(find.text('Salaire'), findsNothing);
    });

    testWidgets('passer à Revenu garde le montant et efface la catégorie', (
      tester,
    ) async {
      await pumpApp(tester);
      await openForm(tester);
      await tester.enterText(find.byKey(_amountField), '5 000');
      await tester.tap(find.text('Alimentation'));
      await tester.pumpAndSettle();

      await tester.tap(segment('Revenu'));
      await tester.pumpAndSettle();

      expect(appBarTitle('Nouveau revenu'), findsOneWidget);
      expect(selectedType(tester), {TransactionType.income});
      expect(find.text('5 000'), findsOneWidget);
      for (final name in [
        'Salaire',
        'Ventes et activité',
        'Cadeaux reçus',
        'Autres revenus',
      ]) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(find.text('Alimentation'), findsNothing);

      // La catégorie de dépense choisie avant a été effacée.
      await save(tester);
      expect(find.text('Choisissez une catégorie.'), findsOneWidget);

      await tester.tap(segment('Dépense'));
      await tester.pumpAndSettle();
      expect(appBarTitle('Nouvelle dépense'), findsOneWidget);
      expect(find.text('Choisissez une catégorie.'), findsNothing);
    });

    testWidgets('un revenu enregistré apparaît en vert avec « + »', (
      tester,
    ) async {
      final db = await pumpApp(tester);
      await openForm(tester);
      await tester.tap(segment('Revenu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_amountField), '250 000');
      await tester.tap(find.text('Salaire'));
      await tester.pumpAndSettle();
      await save(tester);

      final saved = (await rows(db)).single;
      expect(saved.type, TransactionType.income);
      expect(saved.amountMinor, 250000);
      expect(saved.categoryId, defaultCategoryId('salary'));

      expect(find.text('Revenu enregistré'), findsOneWidget);
      final amount = '+${Money(250000, Currency.xof).format('fr')}';
      final tile = find.widgetWithText(ListTile, amount);
      expect(tile, findsOneWidget);
      final text = tester.widget<Text>(
        find.descendant(of: tile, matching: find.text(amount)),
      );
      expect(text.style?.color, AppColors.light.income);
    });

    testWidgets('« ?type=income » ouvre le formulaire sur Revenu', (
      tester,
    ) async {
      await pumpApp(tester);
      unawaited(
        GoRouter.of(tester.element(find.byType(NavigationBar)))
            .push(AppRoutes.newIncome),
      );
      await tester.pumpAndSettle();

      expect(appBarTitle('Nouveau revenu'), findsOneWidget);
      expect(selectedType(tester), {TransactionType.income});
    });

    testWidgets('un type inconnu revient à Dépense', (tester) async {
      await pumpApp(tester);
      unawaited(
        GoRouter.of(tester.element(find.byType(NavigationBar)))
            .push('${AppRoutes.newTransaction}?type=xyz'),
      );
      await tester.pumpAndSettle();

      expect(selectedType(tester), {TransactionType.expense});
    });

    testWidgets('revenu en anglais', (tester) async {
      await pumpApp(tester, locale: const Locale('en'));
      await openForm(tester);
      await tester.tap(segment('Income'));
      await tester.pumpAndSettle();
      expect(appBarTitle('New income'), findsOneWidget);

      await tester.enterText(find.byKey(_amountField), '1000');
      await tester.tap(find.text('Salary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Income saved'), findsOneWidget);
    });
  });
}
