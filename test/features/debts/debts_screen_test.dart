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

Future<void> openForm(WidgetTester tester) =>
    tap(tester, find.byTooltip('Ajouter une dette ou une créance'));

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

void main() {
  testWidgets('onglet vide : ajouter et Personnes', (tester) async {
    await openDebts(tester);

    expect(
      find.text("Ce que vous devez et ce qu'on vous doit apparaîtra ici."),
      findsOneWidget,
    );
    await tap(
      tester,
      find.widgetWithText(FilledButton, 'Ajouter une dette ou une créance'),
    );
    expect(appBarTitle('Nouvelle dette ou créance'), findsOneWidget);
  });

  testWidgets('créance en XOF avec échéance', (tester) async {
    final db = await openDebts(
      tester,
      seed: (db) => peopleOf(db).add(name: 'Ali'),
    );
    await openForm(tester);

    await tap(tester, find.text('On me doit'));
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

    final amount = tester.widget<Text>(find.text(fr(15000, Currency.xof)));
    expect(amount.style?.color, AppTheme.light.extension<AppColors>()!.income);
    expect(find.text('On me doit · échéance 30 nov. 2026'), findsOneWidget);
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
    expect(find.text(fr(-2000, Currency.eur)), findsOneWidget);
    expect(find.text('Awa'), findsOneWidget);
    expect(find.text('Je dois'), findsOneWidget);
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

  testWidgets('liste : la plus récente d\'abord, personne inconnue', (
    tester,
  ) async {
    await openDebts(
      tester,
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        final gone = await peopleOf(db).add(name: 'Partie');
        await debtsOf(db).add(
          direction: DebtDirection.iOwe,
          personId: ali.id,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, 1),
        );
        await debtsOf(db).add(
          direction: DebtDirection.owedToMe,
          personId: gone.id,
          amount: Money(3000, Currency.xof),
          date: LocalDate(2026, 11, 20),
        );
        // Supprimée hors de l'application (autre appareil, par exemple).
        await (db.update(db.people)..where((t) => t.id.equals(gone.id))).write(
          PeopleCompanion(deletedAt: Value(DateTime.utc(2026))),
        );
      },
    );

    final tiles = tester
        .widgetList<DebtTile>(find.byType(DebtTile))
        .map((t) => t.entry.debt.amount.minorUnits)
        .toList();
    expect(tiles, [3000, 1000]);
    expect(find.text('Personne inconnue'), findsOneWidget);
    expect(find.text(fr(-1000, Currency.xof)), findsOneWidget);
  });

  testWidgets('une personne liée à une dette ne se supprime pas', (
    tester,
  ) async {
    final db = await openDebts(
      tester,
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        await peopleOf(db).add(name: 'Awa');
        await debtsOf(db).add(
          direction: DebtDirection.iOwe,
          personId: ali.id,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, 1),
        );
      },
    );
    await tap(tester, find.byTooltip('Personnes'));

    await tap(tester, find.text('Ali'));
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
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Awa'));
    await tap(tester, find.byTooltip('Supprimer'));
    expect(find.text('Personne supprimée'), findsOneWidget);
  });

  testWidgets('en anglais', (tester) async {
    await openDebts(
      tester,
      locale: const Locale('en'),
      seed: (db) async {
        final ali = await peopleOf(db).add(name: 'Ali');
        await debtsOf(db).add(
          direction: DebtDirection.owedToMe,
          personId: ali.id,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, 1),
          dueDate: LocalDate(2026, 12, 15),
        );
      },
    );

    expect(find.text('Owed to me · due Dec 15, 2026'), findsOneWidget);
    await tap(tester, find.byTooltip('Add a debt or loan'));
    expect(appBarTitle('New debt or loan'), findsOneWidget);
    expect(find.text('I owe'), findsOneWidget);
    expect(find.text('Add a due date'), findsOneWidget);
  });
}
