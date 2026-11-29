import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/theme.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/presentation/debts_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';
import 'package:spendings/features/transactions/presentation/amount_format.dart';

import '../../helpers.dart';

const _amountField = Key('amountField');

String fr(int signedMinor, Currency currency) =>
    formatSigned(Money(signedMinor, currency), 'fr');

PersonRepository peopleOf(AppDatabase db) =>
    PersonRepository(db, () => testNow);

DebtRepository debtsOf(AppDatabase db) => DebtRepository(db, () => testNow);

Future<List<DebtRow>> rows(AppDatabase db) => db.select(db.debts).get();

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// L'onglet Dettes, avec [seed] en base.
Future<AppDatabase> openDebts(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
}) async {
  final db = await pumpApp(tester, locale: locale);
  if (seed != null) await seed(db);
  await tapTab(tester, Icons.handshake_outlined);
  return db;
}

/// Ajoute une dette de [minor] à [personId] le [day] novembre 2026.
Future<Debt> addDebt(
  AppDatabase db,
  String personId,
  DebtDirection direction,
  int minor, {
  Currency currency = Currency.xof,
  int day = 20,
  LocalDate? dueDate,
}) => debtsOf(db).add(
  direction: direction,
  personId: personId,
  amount: Money(minor, currency),
  date: LocalDate(2026, 11, day),
  dueDate: dueDate,
);

Future<void> openForm(WidgetTester tester) =>
    tap(tester, find.byTooltip('Ajouter une dette ou une créance'));

Finder subTab(String label) => find.widgetWithText(Tab, label);

Future<void> showOwedToMe(WidgetTester tester) =>
    tap(tester, subTab('On me doit'));

Future<void> choosePerson(WidgetTester tester, String name) async {
  await tap(tester, find.byKey(const Key('personField')));
  await tap(
    tester,
    find.descendant(of: find.byType(BottomSheet), matching: find.text(name)),
  );
}

/// Choisit le jour [day] du mois affiché dans le sélecteur de date ouvert.
Future<void> pickDay(WidgetTester tester, int day) async {
  await tap(tester, find.text('$day'));
  await tap(tester, find.text('OK'));
}

Future<void> save(WidgetTester tester) => tap(tester, find.text('Enregistrer'));

Finder inTiles(String text) =>
    find.descendant(of: find.byType(DebtTile), matching: find.text(text));

Finder totalsOf(DebtDirection direction) =>
    find.byKey(Key('debtTotals:${direction.sqlName}'));

Finder inTotals(DebtDirection direction, String text) =>
    find.descendant(of: totalsOf(direction), matching: find.text(text));

/// Montants des lignes affichées, dans l'ordre.
List<int> listedAmounts(WidgetTester tester) => tester
    .widgetList<DebtTile>(find.byType(DebtTile))
    .map((t) => t.entry.debt.amount.minorUnits)
    .toList();

DebtDirection selectedDirection(WidgetTester tester) => tester
    .widget<SegmentedButton<DebtDirection>>(
      find.byKey(const Key('directionSelector')),
    )
    .selected
    .single;

void main() {
  testWidgets('listes vides : message et bouton de chaque sens', (
    tester,
  ) async {
    await openDebts(tester);

    expect(find.text('Vous ne devez rien pour le moment.'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Ajouter une dette'));
    expect(appBarTitle('Nouvelle dette ou créance'), findsOneWidget);
    expect(selectedDirection(tester), DebtDirection.iOwe);
    await tap(tester, find.byType(BackButton));

    await showOwedToMe(tester);
    expect(
      find.text('Personne ne vous doit rien pour le moment.'),
      findsOneWidget,
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Ajouter une créance'));
    expect(selectedDirection(tester), DebtDirection.owedToMe);
  });

  testWidgets("séparation par sens, la plus récente d'abord", (tester) async {
    await openDebts(
      tester,
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        await addDebt(db, ali.id, DebtDirection.iOwe, 1000, day: 1);
        await addDebt(db, ali.id, DebtDirection.owedToMe, 5000, day: 10);
        await addDebt(db, ali.id, DebtDirection.iOwe, 2000, day: 15);
      },
    );

    expect(listedAmounts(tester), [2000, 1000]);
    expect(inTiles(fr(-2000, Currency.xof)), findsOneWidget);

    await showOwedToMe(tester);
    expect(listedAmounts(tester), [5000]);
    final amount = tester.widget<Text>(inTiles(fr(5000, Currency.xof)));
    expect(amount.style?.color, AppTheme.light.extension<AppColors>()!.income);
  });

  testWidgets('totaux par devise, jamais additionnés, et nombre', (
    tester,
  ) async {
    await openDebts(
      tester,
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        await addDebt(db, ali.id, DebtDirection.iOwe, 1000);
        await addDebt(db, ali.id, DebtDirection.iOwe, 2500);
        await addDebt(
          db,
          ali.id,
          DebtDirection.iOwe,
          2050,
          currency: Currency.eur,
        );
        await addDebt(db, ali.id, DebtDirection.owedToMe, 7000);
      },
    );

    expect(inTotals(DebtDirection.iOwe, 'Reste à payer'), findsOneWidget);
    expect(inTotals(DebtDirection.iOwe, '3 dettes'), findsOneWidget);
    expect(
      inTotals(DebtDirection.iOwe, fr(-3500, Currency.xof)),
      findsOneWidget,
    );
    expect(
      inTotals(DebtDirection.iOwe, fr(-2050, Currency.eur)),
      findsOneWidget,
    );

    await showOwedToMe(tester);
    expect(
      inTotals(DebtDirection.owedToMe, 'Reste à recevoir'),
      findsOneWidget,
    );
    expect(inTotals(DebtDirection.owedToMe, '1 créance'), findsOneWidget);
    expect(
      inTotals(DebtDirection.owedToMe, fr(7000, Currency.xof)),
      findsOneWidget,
    );
  });

  testWidgets('ligne : date et échéance ; personne inconnue', (tester) async {
    await openDebts(
      tester,
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        final gone = await peopleOf(db).add(name: 'Partie');
        await addDebt(
          db,
          ali.id,
          DebtDirection.iOwe,
          1000,
          dueDate: LocalDate(2026, 12, 15),
        );
        await addDebt(db, gone.id, DebtDirection.iOwe, 500, day: 2);
        // Supprimée hors de l'application (autre appareil, par exemple).
        await (db.update(db.people)..where((t) => t.id.equals(gone.id))).write(
          PeopleCompanion(deletedAt: Value(DateTime.utc(2026))),
        );
      },
    );

    expect(find.text('20 nov. 2026 · échéance 15 déc. 2026'), findsOneWidget);
    expect(find.text('2 nov. 2026'), findsOneWidget);
    expect(find.text('Personne inconnue'), findsOneWidget);
  });

  testWidgets('glisser change de liste ; le choix tient entre les onglets', (
    tester,
  ) async {
    await openDebts(
      tester,
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        await addDebt(db, ali.id, DebtDirection.owedToMe, 5000);
      },
    );

    await tester.fling(find.byType(TabBarView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(inTotals(DebtDirection.owedToMe, '1 créance'), findsOneWidget);

    await tapTab(tester, Icons.settings_outlined);
    await tapTab(tester, Icons.handshake_outlined);
    expect(inTotals(DebtDirection.owedToMe, '1 créance'), findsOneWidget);
  });

  testWidgets('« + » depuis On me doit : créance en XOF avec échéance', (
    tester,
  ) async {
    final db = await openDebts(
      tester,
      seed: (db) => peopleOf(db).add(name: 'Ali'),
    );
    await showOwedToMe(tester);
    await openForm(tester);
    expect(selectedDirection(tester), DebtDirection.owedToMe);

    await choosePerson(tester, 'Ali');
    await tester.enterText(find.byKey(_amountField), '15 000');
    await tap(tester, find.byKey(const Key('addDueDate')));
    await pickDay(tester, 30);
    await tester.enterText(find.byKey(const Key('noteField')), 'Moto');
    await save(tester);

    expect(find.text('Créance enregistrée'), findsOneWidget);
    final row = (await rows(db)).single;
    expect(row.direction, DebtDirection.owedToMe);
    expect(row.amountMinor, 15000);
    expect(row.currency, 'XOF');
    expect(row.date, LocalDate(2026, 11, 28));
    expect(row.dueDate, LocalDate(2026, 11, 30));
    expect(row.note, 'Moto');
    expect(inTiles(fr(15000, Currency.xof)), findsOneWidget);
    expect(find.text('28 nov. 2026 · échéance 30 nov. 2026'), findsOneWidget);
  });

  testWidgets('sens changé dans le formulaire : retour sur sa liste', (
    tester,
  ) async {
    await openDebts(tester, seed: (db) => peopleOf(db).add(name: 'Ali'));
    await showOwedToMe(tester);
    await openForm(tester);

    await tap(tester, find.text('Je dois'));
    await choosePerson(tester, 'Ali');
    await tester.enterText(find.byKey(_amountField), '500');
    await save(tester);

    expect(find.text('Dette enregistrée'), findsOneWidget);
    expect(inTotals(DebtDirection.iOwe, '1 dette'), findsOneWidget);
    expect(inTiles(fr(-500, Currency.xof)), findsOneWidget);
  });

  testWidgets('dette en EUR envers une personne créée sur place', (
    tester,
  ) async {
    final db = await openDebts(
      tester,
      seed: (db) => SettingsRepository(db).setDefaultCurrency(Currency.eur),
    );
    await openForm(tester);

    await tap(tester, find.byKey(const Key('personField')));
    await tap(tester, find.byKey(const Key('newPerson')));
    expect(appBarTitle('Nouvelle personne'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('personNameField')), 'Awa');
    await save(tester);

    // De retour sur la dette, Awa est choisie.
    expect(appBarTitle('Nouvelle dette ou créance'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('personField')),
        matching: find.text('Awa'),
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(_amountField), '20');
    await save(tester);

    expect(find.text('Dette enregistrée'), findsOneWidget);
    final row = (await rows(db)).single;
    expect(row.direction, DebtDirection.iOwe);
    expect(row.amountMinor, 2000);
    expect(row.currency, 'EUR');
    expect(row.dueDate, isNull);
    expect(inTiles(fr(-2000, Currency.eur)), findsOneWidget);
    expect(inTiles('Awa'), findsOneWidget);
  });

  testWidgets('personne manquante, montant invalide : refusés', (tester) async {
    final db = await openDebts(tester);
    await openForm(tester);

    await save(tester);
    expect(find.text('Choisissez une personne.'), findsOneWidget);
    expect(find.text('Saisissez un montant.'), findsOneWidget);
    expect(await rows(db), isEmpty);
  });

  testWidgets('échéance avant la date refusée, puis retirée', (tester) async {
    final db = await openDebts(
      tester,
      seed: (db) => peopleOf(db).add(name: 'Ali'),
    );
    await openForm(tester);
    await choosePerson(tester, 'Ali');
    await tester.enterText(find.byKey(_amountField), '500');

    await tap(tester, find.text("Aujourd'hui"));
    await pickDay(tester, 20);
    await tap(tester, find.byKey(const Key('addDueDate')));
    await pickDay(tester, 22);
    await tap(tester, find.text('20 nov. 2026'));
    await pickDay(tester, 25);
    await save(tester);

    expect(
      find.text("L'échéance doit être le même jour ou après la date."),
      findsOneWidget,
    );
    expect(await rows(db), isEmpty);

    await tap(tester, find.byTooltip("Retirer l'échéance"));
    await save(tester);
    final row = (await rows(db)).single;
    expect(row.date, LocalDate(2026, 11, 25));
    expect(row.dueDate, isNull);
  });

  testWidgets('une personne liée à une dette ne se supprime pas', (
    tester,
  ) async {
    final db = await openDebts(
      tester,
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        await peopleOf(db).add(name: 'Awa');
        await addDebt(db, ali.id, DebtDirection.iOwe, 1000, day: 1);
      },
    );
    await tap(tester, find.byTooltip('Personnes'));

    await tap(tester, find.text('Ali'));
    await tap(tester, find.byTooltip('Modifier'));
    await tap(tester, find.byTooltip('Supprimer'));
    expect(
      find.text(
        'Impossible de supprimer : cette personne a des dettes ou créances.',
      ),
      findsOneWidget,
    );
    expect(appBarTitle('Modifier la personne'), findsOneWidget);
    final people = await db.select(db.people).get();
    expect(people.every((p) => p.deletedAt == null), isTrue);

    // Awa, sans dette, se supprime toujours.
    await tap(tester, find.byType(BackButton)); // fiche → détail
    await tap(tester, find.byType(BackButton)); // détail → liste
    await tap(tester, find.text('Awa'));
    await tap(tester, find.byTooltip('Modifier'));
    await tap(tester, find.byTooltip('Supprimer'));
    expect(find.text('Personne supprimée'), findsOneWidget);
  });

  testWidgets('en anglais', (tester) async {
    await openDebts(
      tester,
      locale: const Locale('en'),
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        await addDebt(
          db,
          ali.id,
          DebtDirection.owedToMe,
          1000,
          day: 1,
          dueDate: LocalDate(2026, 12, 15),
        );
      },
    );

    expect(subTab('I owe'), findsOneWidget);
    expect(find.text("You don't owe anything right now."), findsOneWidget);
    await tap(tester, subTab('Owed to me'));
    expect(find.text('Nov 1, 2026 · due Dec 15, 2026'), findsOneWidget);
    expect(inTotals(DebtDirection.owedToMe, 'Left to receive'), findsOneWidget);
    expect(inTotals(DebtDirection.owedToMe, '1 loan'), findsOneWidget);
    await tap(tester, find.byTooltip('Add a debt or loan'));
    expect(appBarTitle('New debt or loan'), findsOneWidget);
  });
}
