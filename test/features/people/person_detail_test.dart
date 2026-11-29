import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/router.dart';
import 'package:spendings/app/theme.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/presentation/debts_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/people/presentation/people_screen.dart';

import '../../helpers.dart';

const _balance = Key('personBalance');

PersonRepository peopleOf(AppDatabase db) =>
    PersonRepository(db, () => testNow);

Future<String> person(AppDatabase db, String name, {String? phone}) async =>
    (await peopleOf(db).add(name: name, phone: phone)).id;

Future<Debt> addDebt(
  AppDatabase db,
  String personId,
  DebtDirection direction,
  int minor, {
  Currency currency = Currency.xof,
  int day = 20,
}) => DebtRepository(db, () => testNow).add(
  direction: direction,
  personId: personId,
  amount: Money(minor, currency),
  date: LocalDate(2026, 11, day),
);

String fr(int minor, [Currency currency = Currency.xof]) =>
    Money(minor, currency).format('fr');

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// L'écran Personnes avec [seed] en base, depuis l'onglet Dettes.
Future<AppDatabase> openPeople(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
}) async {
  final db = await pumpApp(tester, locale: locale);
  if (seed != null) await seed(db);
  await tapTab(tester, Icons.handshake_outlined);
  await tap(
    tester,
    find.descendant(
      of: find.byType(AppBar),
      matching: find.byIcon(Icons.people_outline),
    ),
  );
  return db;
}

/// Le sous-titre de la ligne de [name] dans l'écran Personnes.
Finder inRow(String name, String text) => find.descendant(
  of: find.widgetWithText(PersonTile, name),
  matching: find.text(text),
);

Color? colorOf(WidgetTester tester, Finder finder) =>
    tester.widget<Text>(finder).style?.color;

/// Titres de section du détail, dans l'ordre d'affichage.
List<String> sections(WidgetTester tester) =>
    [
      for (final label in ['Je dois', 'On me doit'])
        if (find.text(label).evaluate().isNotEmpty) label,
    ]..sort(
      (a, b) => tester
          .getTopLeft(find.text(a))
          .dy
          .compareTo(tester.getTopLeft(find.text(b)).dy),
    );

void main() {
  testWidgets('liste : solde de chaque personne, couleur et devises', (
    tester,
  ) async {
    await openPeople(
      tester,
      seed: (db) async {
        final ali = await person(db, 'Ali');
        await addDebt(db, ali, DebtDirection.owedToMe, 15000);
        await addDebt(db, ali, DebtDirection.iOwe, 5000);
        final awa = await person(db, 'Awa', phone: '700000');
        await addDebt(db, awa, DebtDirection.iOwe, 2000);
        await person(db, 'Binta');
        final moussa = await person(db, 'Moussa');
        await addDebt(db, moussa, DebtDirection.iOwe, 1000, day: 1);
        await addDebt(
          db,
          moussa,
          DebtDirection.owedToMe,
          300,
          currency: Currency.eur,
          day: 2,
        );
      },
    );

    final aliRow = inRow('Ali', 'Te doit ${fr(10000)}');
    expect(aliRow, findsOneWidget);
    expect(colorOf(tester, aliRow), AppColors.light.income);

    final awaRow = inRow('Awa', 'Tu lui dois ${fr(2000)}');
    expect(awaRow, findsOneWidget);
    expect(colorOf(tester, awaRow), isNot(AppColors.light.income));
    // Le solde remplace le téléphone (D5).
    expect(find.text('700000'), findsNothing);

    expect(inRow('Binta', 'Quitte'), findsOneWidget);

    // Une phrase par devise, la dette la plus récente d'abord.
    final euro = inRow('Moussa', 'Te doit ${fr(300, Currency.eur)}');
    final xof = inRow('Moussa', 'Tu lui dois ${fr(1000)}');
    expect(euro, findsOneWidget);
    expect(xof, findsOneWidget);
    expect(tester.getTopLeft(euro).dy, lessThan(tester.getTopLeft(xof).dy));
  });

  testWidgets('détail : en-tête, solde, sections dans l\'ordre', (
    tester,
  ) async {
    await openPeople(
      tester,
      seed: (db) async {
        final ali = await person(db, 'Ali', phone: '+226 70 12 34 56');
        await addDebt(db, ali, DebtDirection.owedToMe, 15000, day: 10);
        await addDebt(db, ali, DebtDirection.iOwe, 5000, day: 12);
        await addDebt(db, ali, DebtDirection.iOwe, 1000, day: 14);
        final awa = await person(db, 'Awa');
        await addDebt(db, awa, DebtDirection.iOwe, 9999);
      },
    );

    await tap(tester, find.text('Ali'));

    expect(appBarTitle('Personne'), findsOneWidget);
    expect(find.text('+226 70 12 34 56'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_balance),
        matching: find.text('Te doit ${fr(9000)}'),
      ),
      findsOneWidget,
    );
    expect(sections(tester), ['Je dois', 'On me doit']);
    // Seules les dettes d'Ali.
    expect(find.byType(DebtTile), findsNWidgets(3));
    expect(find.textContaining('99'), findsNothing);
  });

  testWidgets('détail : section vide masquée ; aucune dette', (tester) async {
    await openPeople(
      tester,
      seed: (db) async {
        final ali = await person(db, 'Ali');
        await addDebt(db, ali, DebtDirection.owedToMe, 1000);
        await person(db, 'Binta');
      },
    );

    await tap(tester, find.text('Ali'));
    expect(sections(tester), ['On me doit']);

    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Binta'));
    expect(find.text('Aucune dette avec cette personne.'), findsOneWidget);
    expect(find.text('Quitte'), findsOneWidget);
    expect(find.byType(DebtTile), findsNothing);
  });

  testWidgets('rembourser depuis le détail : solde à jour, puis quitte', (
    tester,
  ) async {
    await openPeople(
      tester,
      seed: (db) async {
        final ali = await person(db, 'Ali');
        await addDebt(db, ali, DebtDirection.owedToMe, 15000);
      },
    );
    await tap(tester, find.text('Ali'));

    // Toucher une dette ouvre son détail.
    await tap(tester, find.byType(DebtTile));
    expect(appBarTitle('Créance'), findsOneWidget);
    await tap(tester, find.byKey(const Key('addRepayment')));
    await tap(tester, find.byKey(const Key('payAll')));
    await tap(tester, find.text('Enregistrer'));
    await tap(tester, find.byType(BackButton));

    expect(appBarTitle('Personne'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(_balance), matching: find.text('Quitte')),
      findsOneWidget,
    );

    await tap(tester, find.byType(BackButton));
    expect(inRow('Ali', 'Quitte'), findsOneWidget);
  });

  testWidgets('supprimer une dette depuis le détail, puis « Annuler »', (
    tester,
  ) async {
    await openPeople(
      tester,
      seed: (db) async {
        final ali = await person(db, 'Ali');
        await addDebt(db, ali, DebtDirection.iOwe, 4000);
      },
    );
    await tap(tester, find.text('Ali'));
    await tap(tester, find.byType(DebtTile));
    await tap(tester, find.byTooltip('Supprimer'));

    expect(appBarTitle('Personne'), findsOneWidget);
    expect(find.text('Dette supprimée'), findsOneWidget);
    expect(find.text('Aucune dette avec cette personne.'), findsOneWidget);

    await tap(tester, find.text('Annuler'));
    expect(find.byType(DebtTile), findsOneWidget);
    expect(find.text('Tu lui dois ${fr(4000)}'), findsOneWidget);
  });

  testWidgets('modifier la personne : nom à jour dans le détail', (
    tester,
  ) async {
    await openPeople(tester, seed: (db) async => person(db, 'Ali'));
    await tap(tester, find.text('Ali'));
    await tap(tester, find.byTooltip('Modifier'));
    await tester.enterText(
      find.byKey(const Key('personNameField')),
      'Ali Kaboré',
    );
    await tap(tester, find.text('Enregistrer'));

    expect(appBarTitle('Personne'), findsOneWidget);
    expect(find.text('Personne modifiée'), findsOneWidget);
    expect(find.text('Ali Kaboré'), findsOneWidget);
  });

  testWidgets('personne introuvable : état vide', (tester) async {
    await openPeople(tester);

    unawaited(
      GoRouter.of(tester.element(find.byType(PeopleScreen)))
          .push(AppRoutes.personDetail('00000000-0000-4000-8000-000000000000')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cette personne n\'existe plus.'), findsOneWidget);
    expect(find.byTooltip('Modifier'), findsNothing);
  });

  testWidgets('en anglais', (tester) async {
    await openPeople(
      tester,
      locale: const Locale('en'),
      seed: (db) async {
        final ali = await person(db, 'Ali');
        await addDebt(db, ali, DebtDirection.owedToMe, 1000);
        final awa = await person(db, 'Awa');
        await addDebt(db, awa, DebtDirection.iOwe, 2000);
        await person(db, 'Binta');
      },
    );
    String en(int minor) => Money(minor, Currency.xof).format('en');

    expect(inRow('Ali', 'Owes you ${en(1000)}'), findsOneWidget);
    expect(inRow('Awa', 'You owe ${en(2000)}'), findsOneWidget);
    expect(inRow('Binta', 'All square'), findsOneWidget);

    await tap(tester, find.text('Ali'));
    expect(appBarTitle('Person'), findsOneWidget);
    expect(find.text('Owed to me'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Binta'));
    expect(find.text('No debts with this person.'), findsOneWidget);
  });
}
