import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/router.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/presentation/debts_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/transactions/presentation/amount_format.dart';

import '../../helpers.dart';

const _amountField = Key('amountField');

Money xof(int minor) => Money(minor, Currency.xof);

String fr(int signedMinor, Currency currency) =>
    formatSigned(Money(signedMinor, currency), 'fr');

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Une créance de 15 000 CFA envers Ali (le 20 novembre, échéance le
/// 15 décembre, note « Moto »), remboursée de 5 000 (le 22) et 2 000 (le
/// 25) ; l'onglet « On me doit » est affiché.
Future<(AppDatabase, Debt)> openWithLoan(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  bool repaid = true,
}) async {
  final db = await pumpApp(tester, locale: locale);
  final ali = await PersonRepository(db, () => testNow).add(name: 'Ali');
  await PersonRepository(db, () => testNow).add(name: 'Awa');
  final debt = await DebtRepository(db, () => testNow).add(
    direction: DebtDirection.owedToMe,
    personId: ali.id,
    amount: xof(15000),
    date: LocalDate(2026, 11, 20),
    dueDate: LocalDate(2026, 12, 15),
    note: 'Moto',
  );
  if (repaid) {
    final repayments = RepaymentRepository(db, () => testNow);
    await repayments.add(
      debtId: debt.id,
      amount: xof(5000),
      date: LocalDate(2026, 11, 22),
    );
    await repayments.add(
      debtId: debt.id,
      amount: xof(2000),
      date: LocalDate(2026, 11, 25),
      note: 'Espèces',
    );
  }
  await tapTab(tester, Icons.handshake_outlined);
  await tap(
    tester,
    find.widgetWithText(
      Tab,
      locale.languageCode == 'en' ? 'Owed to me' : 'On me doit',
    ),
  );
  return (db, debt);
}

Future<void> openDetail(WidgetTester tester) =>
    tap(tester, find.byType(DebtTile));

Future<void> save(WidgetTester tester) => tap(tester, find.text('Enregistrer'));

/// Fait défiler le détail jusqu'en bas (historique).
Future<void> scrollToHistory(WidgetTester tester) async {
  await tester.drag(find.byType(ListView).last, const Offset(0, -600));
  await tester.pumpAndSettle();
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

Future<DebtRow> debtRow(AppDatabase db, String id) =>
    (db.select(db.debts)..where((t) => t.id.equals(id))).getSingle();

void main() {
  testWidgets('détail : résumé, statut, historique dans l\'ordre', (
    tester,
  ) async {
    await openWithLoan(tester);
    await openDetail(tester);

    expect(appBarTitle('Créance'), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Partiel'), findsOneWidget);
    expect(textOf(tester, 'detailRepaid'), xof(7000).format('fr'));
    expect(textOf(tester, 'detailRest'), xof(8000).format('fr'));
    expect(find.text('15 déc. 2026'), findsOneWidget);
    expect(find.text('Moto'), findsOneWidget);

    await scrollToHistory(tester);
    final amounts = tester
        .widgetList<ListTile>(
          find.byWidgetPredicate(
            (w) =>
                w is ListTile &&
                (w.key?.toString().contains('repayment:') ?? false),
          ),
        )
        .map((t) => (t.title! as Text).data)
        .toList();
    expect(amounts, [xof(2000).format('fr'), xof(5000).format('fr')]);
    expect(find.text('25 nov. 2026 · Espèces'), findsOneWidget);
  });

  testWidgets('sans remboursement : historique vide, sans échéance', (
    tester,
  ) async {
    final (db, debt) = await openWithLoan(tester, repaid: false);
    await DebtRepository(db, () => testNow).update(
      id: debt.id,
      direction: DebtDirection.owedToMe,
      personId: debt.personId,
      amount: debt.amount,
      date: debt.date,
    );
    await tester.pumpAndSettle();
    await openDetail(tester);

    await scrollToHistory(tester);
    expect(find.text('Aucun remboursement pour le moment.'), findsOneWidget);
    expect(find.text('Sans échéance'), findsOneWidget);
    expect(find.text('En cours'), findsOneWidget);
  });

  testWidgets('supprimer un remboursement, puis « Annuler »', (tester) async {
    await openWithLoan(tester);
    await openDetail(tester);

    await scrollToHistory(tester);
    await tap(tester, find.byTooltip('Supprimer le remboursement').first);
    expect(find.text('Remboursement supprimé'), findsOneWidget);
    expect(textOf(tester, 'detailRest'), xof(10000).format('fr'));

    await tap(tester, find.text('Annuler'));
    expect(textOf(tester, 'detailRest'), xof(8000).format('fr'));
  });

  testWidgets('modifier : échéance, note, personne ; message', (tester) async {
    final (db, debt) = await openWithLoan(tester);
    await openDetail(tester);

    await tap(tester, find.byTooltip('Modifier'));
    expect(appBarTitle('Modifier la créance'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(_amountField)).controller!.text,
      Money(15000, Currency.xof).format('fr', withSymbol: false),
    );
    // Devise figée : des remboursements existent.
    expect(
      tester
          .widget<TextButton>(find.byKey(const Key('currencyButton')))
          .onPressed,
      isNull,
    );

    await tap(tester, find.byKey(const Key('personField')));
    await tap(
      tester,
      find.descendant(of: find.byType(BottomSheet), matching: find.text('Awa')),
    );
    await tester.enterText(find.byKey(const Key('noteField')), 'Moto rouge');
    await save(tester);

    expect(find.text('Créance modifiée'), findsOneWidget);
    expect(find.text('Awa'), findsOneWidget);
    expect(find.text('Moto rouge'), findsOneWidget);
    final row = await debtRow(db, debt.id);
    expect(row.note, 'Moto rouge');
    expect(row.amountMinor, 15000);
  });

  testWidgets('modifier : montant sous le remboursé et date refusés', (
    tester,
  ) async {
    final (db, debt) = await openWithLoan(tester);
    await openDetail(tester);
    await tap(tester, find.byTooltip('Modifier'));

    await tester.enterText(find.byKey(_amountField), '6 000');
    await save(tester);
    expect(
      find.text(
        'Déjà remboursé : ${xof(7000).format('fr')}. '
        'Le montant ne peut pas être inférieur.',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(_amountField), '15 000');
    await tap(tester, find.text('20 nov. 2026'));
    await tap(tester, find.text('23'));
    await tap(tester, find.text('OK'));
    await save(tester);
    expect(
      find.text(
        'La date doit être au plus tard le jour du premier remboursement.',
      ),
      findsOneWidget,
    );
    expect((await debtRow(db, debt.id)).date, LocalDate(2026, 11, 20));
  });

  testWidgets('modifier sans changement : rien n\'est écrit', (tester) async {
    final (db, debt) = await openWithLoan(tester);
    final before = await debtRow(db, debt.id);
    await openDetail(tester);

    await tap(tester, find.byTooltip('Modifier'));
    await save(tester);

    expect(find.text('Créance modifiée'), findsNothing);
    expect(await debtRow(db, debt.id), before);
  });

  testWidgets('supprimer la dette, puis « Annuler » : tout revient', (
    tester,
  ) async {
    final (db, debt) = await openWithLoan(tester);
    await openDetail(tester);

    await tap(tester, find.byTooltip('Supprimer'));

    expect(find.text('Créance supprimée'), findsOneWidget);
    expect(find.byType(DebtTile), findsNothing);
    expect((await debtRow(db, debt.id)).deletedAt, isNotNull);

    await tap(tester, find.text('Annuler'));
    expect(find.byType(DebtTile), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DebtTile),
        matching: find.text(fr(8000, Currency.xof)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('dette introuvable : état vide', (tester) async {
    await openWithLoan(tester);

    unawaited(
      GoRouter.of(tester.element(find.byType(DebtsScreen)))
          .push(AppRoutes.debtDetail('00000000-0000-4000-8000-000000000000')),
    );
    await tester.pumpAndSettle();

    expect(find.text("Cette dette n'existe plus."), findsOneWidget);
    expect(find.byTooltip('Modifier'), findsNothing);
  });

  testWidgets('en anglais', (tester) async {
    await openWithLoan(tester, locale: const Locale('en'));
    await openDetail(tester);

    expect(appBarTitle('Loan'), findsOneWidget);
    expect(find.text('Repaid'), findsOneWidget);
    expect(find.text('Repayments'), findsOneWidget);
    expect(find.text('Add a repayment'), findsOneWidget);
    await tap(tester, find.byTooltip('Edit'));
    expect(appBarTitle('Edit loan'), findsOneWidget);
  });
}
