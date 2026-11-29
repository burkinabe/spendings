import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/router.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/presentation/debts_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/transactions/presentation/amount_format.dart';

import '../../helpers.dart';

const _amountField = Key('amountField');

String fr(int signedMinor, Currency currency) =>
    formatSigned(Money(signedMinor, currency), 'fr');

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// L'onglet Dettes avec une dette de [minor] envers Ali (le 20 novembre),
/// affichée dans sa liste ; renvoie la base et la dette.
Future<(AppDatabase, Debt)> openWithDebt(
  WidgetTester tester, {
  DebtDirection direction = DebtDirection.owedToMe,
  int minor = 15000,
  Currency currency = Currency.xof,
  Locale locale = const Locale('fr'),
}) async {
  final db = await pumpApp(tester, locale: locale);
  final ali = await PersonRepository(db, () => testNow).add(name: 'Ali');
  final debt = await DebtRepository(db, () => testNow).add(
    direction: direction,
    personId: ali.id,
    amount: Money(minor, currency),
    date: LocalDate(2026, 11, 20),
  );
  await tapTab(tester, Icons.handshake_outlined);
  if (direction == DebtDirection.owedToMe) {
    await tap(
      tester,
      find.widgetWithText(
        Tab,
        locale.languageCode == 'en' ? 'Owed to me' : 'On me doit',
      ),
    );
  }
  return (db, debt);
}

/// Ouvre le détail de la dette, puis son formulaire de remboursement
/// (D1 et D3 de la phase 2.6).
Future<void> openRepayment(WidgetTester tester) async {
  await tap(tester, find.byType(DebtTile));
  await tap(tester, find.byKey(const Key('addRepayment')));
}

/// Revient du détail à la liste.
Future<void> backToList(WidgetTester tester) =>
    tap(tester, find.byType(BackButton));

Future<void> save(WidgetTester tester) => tap(tester, find.text('Enregistrer'));

Finder inTiles(String text) =>
    find.descendant(of: find.byType(DebtTile), matching: find.text(text));

Future<List<RepaymentRow>> rows(AppDatabase db) =>
    db.select(db.repayments).get();

void main() {
  testWidgets('rappel de la dette, remboursement partiel', (tester) async {
    final (db, debt) = await openWithDebt(tester);

    await openRepayment(tester);
    expect(appBarTitle('Remboursement reçu'), findsOneWidget);
    final reminder = find.byKey(const Key('debtReminder'));
    expect(
      find.descendant(of: reminder, matching: find.text('Ali')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: reminder, matching: find.text('Reste à recevoir')),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('debtRemaining'))).data,
      Money(15000, Currency.xof).format('fr'),
    );

    await tester.enterText(find.byKey(_amountField), '5 000');
    await save(tester);

    expect(find.text('Remboursement enregistré'), findsOneWidget);
    await backToList(tester);
    expect(inTiles(fr(10000, Currency.xof)), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('debtTotals:owed_to_me')),
        matching: find.text(fr(10000, Currency.xof)),
      ),
      findsOneWidget,
    );
    final saved = (await rows(db)).single;
    expect(saved.debtId, debt.id);
    expect(saved.amountMinor, 5000);
    expect(saved.currency, 'XOF');
    expect(saved.date, LocalDate(2026, 11, 28));
  });

  testWidgets('au-delà du reste : refusé avec le reste', (tester) async {
    final (db, _) = await openWithDebt(tester);
    await openRepayment(tester);

    await tester.enterText(find.byKey(_amountField), '20 000');
    await save(tester);

    expect(
      find.text(
        'Le reste à payer est de ${Money(15000, Currency.xof).format('fr')}.',
      ),
      findsOneWidget,
    );
    expect(await rows(db), isEmpty);
  });

  testWidgets('« Tout rembourser », puis dette soldée', (tester) async {
    final (db, _) = await openWithDebt(tester, direction: DebtDirection.iOwe);

    await openRepayment(tester);
    expect(appBarTitle('Remboursement versé'), findsOneWidget);
    await tap(tester, find.byKey(const Key('payAll')));
    await save(tester);

    expect((await rows(db)).single.amountMinor, 15000);
    // Dette soldée : le détail remplace le bouton (D3 de la phase 2.6).
    expect(find.byKey(const Key('settledLabel')), findsOneWidget);
    expect(find.byKey(const Key('addRepayment')), findsNothing);
    await backToList(tester);
    // Soldée : masquée de la liste par défaut (D1 et D7 de la phase 2.8).
    expect(find.byType(DebtTile), findsNothing);
  });

  testWidgets('« Annuler » supprime le remboursement', (tester) async {
    final (db, _) = await openWithDebt(tester);
    await openRepayment(tester);
    await tester.enterText(find.byKey(_amountField), '5000');
    await save(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('detailRest'))).data,
      Money(10000, Currency.xof).format('fr'),
    );

    await tap(tester, find.text('Annuler'));

    expect(
      tester.widget<Text>(find.byKey(const Key('detailRest'))).data,
      Money(15000, Currency.xof).format('fr'),
    );
    await backToList(tester);
    expect(inTiles(fr(15000, Currency.xof)), findsOneWidget);
    expect((await rows(db)).single.deletedAt, isNotNull);
  });

  testWidgets('dette en EUR : centimes justes', (tester) async {
    final (db, _) = await openWithDebt(
      tester,
      direction: DebtDirection.iOwe,
      minor: 2000,
      currency: Currency.eur,
    );
    await openRepayment(tester);

    await tester.enterText(find.byKey(_amountField), '12,50');
    await save(tester);

    expect((await rows(db)).single.amountMinor, 1250);
    await backToList(tester);
    expect(inTiles(fr(-750, Currency.eur)), findsOneWidget);
  });

  testWidgets('dette introuvable : état vide', (tester) async {
    await openWithDebt(tester);

    unawaited(
      GoRouter.of(tester.element(find.byType(DebtsScreen)))
          .push(AppRoutes.repayDebt('00000000-0000-4000-8000-000000000000')),
    );
    await tester.pumpAndSettle();

    expect(find.text("Cette dette n'existe plus."), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
  });

  testWidgets('en anglais', (tester) async {
    await openWithDebt(tester, locale: const Locale('en'));
    await openRepayment(tester);

    expect(appBarTitle('Repayment received'), findsOneWidget);
    expect(find.text('Original amount'), findsOneWidget);
    expect(find.text('Repay in full'), findsOneWidget);
    await tester.enterText(find.byKey(_amountField), '20000');
    await tap(tester, find.text('Save'));
    expect(find.textContaining('The amount left is'), findsOneWidget);
  });
}
