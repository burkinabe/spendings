import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/router.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/transactions_screen.dart';

import '../../helpers.dart';

const _amountField = Key('amountField');
const _noteField = Key('noteField');

final today = LocalDate(2026, 11, 28);

String xof(int signedMinor) =>
    formatSigned(Money(signedMinor, Currency.xof), 'fr');

/// Ajoute une transaction en base et renvoie son id.
Future<String> insert(
  AppDatabase db,
  int amount, {
  String category = 'food',
  String? categoryId,
  String? note,
  TransactionType type = TransactionType.expense,
}) async {
  final created = await TransactionRepository(db, () => testNow).addTransaction(
    type: type,
    amount: Money(amount, Currency.xof),
    date: today,
    categoryId: categoryId ?? defaultCategoryId(category),
    note: note,
  );
  return created.id;
}

Future<TransactionRow> rowOf(AppDatabase db, String id) =>
    (db.select(db.transactions)..where((t) => t.id.equals(id))).getSingle();

/// L'application sur l'onglet Transactions, avec [seed] en base.
Future<AppDatabase> openList(
  WidgetTester tester,
  Future<void> Function(AppDatabase db) seed, {
  Locale locale = const Locale('fr'),
}) async {
  final db = await pumpApp(tester, locale: locale);
  await seed(db);
  await tapTab(tester, Icons.receipt_long_outlined);
  return db;
}

Future<void> tapRow(WidgetTester tester, String amount) async {
  await tester.tap(find.widgetWithText(ListTile, amount));
  await tester.pumpAndSettle();
}

Future<void> swipe(WidgetTester tester, String amount) async {
  await tester.drag(
    find.widgetWithText(ListTile, amount),
    const Offset(-600, 0),
  );
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  await tester.tap(find.text('Enregistrer'));
  await tester.pumpAndSettle();
}

String amountText(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(_amountField)).controller!.text;

void main() {
  group('modifier', () {
    testWidgets('toucher une ligne ouvre le formulaire pré-rempli', (
      tester,
    ) async {
      await openList(tester, (db) => insert(db, 2500, note: 'pain'));

      await tapRow(tester, xof(-2500));

      expect(appBarTitle('Modifier la dépense'), findsOneWidget);
      expect(
        Money.tryParse(amountText(tester), Currency.xof),
        Money(2500, Currency.xof),
      );
      expect(find.text('pain'), findsOneWidget);
      expect(find.byTooltip('Supprimer'), findsOneWidget);
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(_amountField),
          matching: find.byType(EditableText),
        ),
      );
      expect(editable.focusNode.hasFocus, isFalse);
    });

    testWidgets('montant et catégorie modifiés, liste à jour', (tester) async {
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500),
      );
      final before = (await rowOf(db, id)).updatedAt;

      await tapRow(tester, xof(-2500));
      await tester.enterText(find.byKey(_amountField), '3 000');
      await tester.tap(find.text('Transport'));
      await tester.pumpAndSettle();
      await save(tester);

      expect(find.text('Modifications enregistrées'), findsOneWidget);
      expect(find.widgetWithText(ListTile, xof(-3000)), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Transport'), findsOneWidget);
      final row = await rowOf(db, id);
      expect(row.amountMinor, 3000);
      expect(row.categoryId, defaultCategoryId('transport'));
      expect(row.updatedAt.isAfter(before), isTrue);
    });

    testWidgets('une dépense devient un revenu', (tester) async {
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500),
      );

      await tapRow(tester, xof(-2500));
      await tester.tap(find.text('Revenu'));
      await tester.pumpAndSettle();
      expect(appBarTitle('Modifier le revenu'), findsOneWidget);
      await tester.tap(find.text('Salaire'));
      await tester.pumpAndSettle();
      await save(tester);

      expect(find.widgetWithText(ListTile, xof(2500)), findsOneWidget);
      expect((await rowOf(db, id)).type, TransactionType.income);
    });

    testWidgets('enregistrer sans changement n\'écrit rien', (tester) async {
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500, note: 'pain'),
      );
      final before = await rowOf(db, id);

      await tapRow(tester, xof(-2500));
      await save(tester);

      expect(appBarTitle('Transactions'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect((await rowOf(db, id)).updatedAt, before.updatedAt);
    });

    testWidgets('une catégorie introuvable est conservée', (tester) async {
      const unknown = 'ffffffff-ffff-4fff-8fff-ffffffffffff';
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500, categoryId: unknown),
      );

      await tapRow(tester, xof(-2500));
      expect(find.text('Catégorie inconnue'), findsOneWidget);
      await tester.enterText(find.byKey(_amountField), '2 600');
      await save(tester);

      final row = await rowOf(db, id);
      expect(row.amountMinor, 2600);
      expect(row.categoryId, unknown);
    });

    testWidgets('une note effacée devient absente', (tester) async {
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500, note: 'pain'),
      );

      await tapRow(tester, xof(-2500));
      await tester.enterText(find.byKey(_noteField), '   ');
      await save(tester);

      expect((await rowOf(db, id)).note, isNull);
    });
  });

  group('supprimer', () {
    testWidgets('glisser supprime, met à jour le total, « Annuler » restaure', (
      tester,
    ) async {
      late String id;
      final db = await openList(tester, (db) async {
        id = await insert(db, 2500);
        await insert(db, 500);
      });
      expect(find.text(xof(-3000)), findsOneWidget);

      await swipe(tester, xof(-2500));

      expect(find.widgetWithText(ListTile, xof(-2500)), findsNothing);
      expect(find.text(xof(-500)), findsNWidgets(2));
      expect(find.text('Transaction supprimée'), findsOneWidget);
      expect((await rowOf(db, id)).deletedAt, isNotNull);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ListTile, xof(-2500)), findsOneWidget);
      expect(find.text(xof(-3000)), findsOneWidget);
      expect((await rowOf(db, id)).deletedAt, isNull);
    });

    testWidgets('le message disparaît après 5 secondes', (tester) async {
      await openList(tester, (db) => insert(db, 2500));

      await swipe(tester, xof(-2500));
      expect(find.text('Transaction supprimée'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Transaction supprimée'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Transaction supprimée'), findsNothing);
    });

    testWidgets('deux suppressions : « Annuler » restaure la dernière', (
      tester,
    ) async {
      late String first;
      late String second;
      final db = await openList(tester, (db) async {
        first = await insert(db, 2500);
        second = await insert(db, 500);
      });

      await swipe(tester, xof(-2500));
      await swipe(tester, xof(-500));
      expect(find.text('Transaction supprimée'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect((await rowOf(db, first)).deletedAt, isNotNull);
      expect((await rowOf(db, second)).deletedAt, isNull);
      expect(find.widgetWithText(ListTile, xof(-500)), findsOneWidget);
      expect(find.widgetWithText(ListTile, xof(-2500)), findsNothing);
    });

    testWidgets('supprimer depuis le formulaire, puis « Annuler »', (
      tester,
    ) async {
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500),
      );

      await tapRow(tester, xof(-2500));
      await tester.tap(find.byTooltip('Supprimer'));
      await tester.pumpAndSettle();

      expect(appBarTitle('Transactions'), findsOneWidget);
      expect(find.text('Transaction supprimée'), findsOneWidget);
      expect(
        find.text('Aucune dépense ni rentrée d\'argent pour le moment.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, xof(-2500)), findsOneWidget);
      expect((await rowOf(db, id)).deletedAt, isNull);
    });

    testWidgets('le message ne recouvre pas le bouton « + »', (tester) async {
      await openList(tester, (db) => insert(db, 2500));

      await swipe(tester, xof(-2500));

      final fab = tester.getRect(find.byType(FloatingActionButton));
      final snackBar = tester.getRect(find.byType(SnackBar));
      expect(fab.bottom, lessThanOrEqualTo(snackBar.top));
    });
  });

  group('transaction disparue', () {
    testWidgets('supprimée pendant la modification : rien n\'est recréé', (
      tester,
    ) async {
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500),
      );

      await tapRow(tester, xof(-2500));
      await TransactionRepository(db, () => testNow).delete(id);
      await tester.enterText(find.byKey(_amountField), '9 000');
      await save(tester);

      expect(find.text('Cette transaction n\'existe plus.'), findsOneWidget);
      expect(appBarTitle('Transactions'), findsOneWidget);
      final rows = await db.select(db.transactions).get();
      expect(rows, hasLength(1));
      expect(rows.single.amountMinor, 2500);
      expect(rows.single.deletedAt, isNotNull);
    });

    testWidgets('supprimée avant de toucher Supprimer', (tester) async {
      late String id;
      final db = await openList(
        tester,
        (db) async => id = await insert(db, 2500),
      );

      await tapRow(tester, xof(-2500));
      await TransactionRepository(db, () => testNow).delete(id);
      await tester.tap(find.byTooltip('Supprimer'));
      await tester.pumpAndSettle();

      expect(find.text('Cette transaction n\'existe plus.'), findsOneWidget);
      expect(find.text('Annuler'), findsNothing);
    });

    testWidgets('identifiant inconnu dans l\'adresse', (tester) async {
      await openList(tester, (db) async {});

      unawaited(
        GoRouter.of(tester.element(find.byType(NavigationBar)))
            .push(AppRoutes.editTransaction('inconnu')),
      );
      await tester.pumpAndSettle();

      // Le message s'affiche à la place des champs, sans action possible.
      expect(find.text('Cette transaction n\'existe plus.'), findsOneWidget);
      expect(find.byKey(_amountField), findsNothing);
      expect(find.text('Enregistrer'), findsNothing);
      expect(find.byTooltip('Supprimer'), findsNothing);
    });
  });

  testWidgets('modification et suppression en anglais', (tester) async {
    await openList(
      tester,
      (db) => insert(db, 2500),
      locale: const Locale('en'),
    );
    final amount = formatSigned(Money(-2500, Currency.xof), 'en');

    await tester.tap(find.widgetWithText(ListTile, amount));
    await tester.pumpAndSettle();
    expect(appBarTitle('Edit expense'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Transaction deleted'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
  });
}
