import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/router.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/people/presentation/people_screen.dart';

import '../../helpers.dart';

const _nameField = Key('personNameField');
const _phoneField = Key('personPhoneField');

PersonRepository repositoryOf(AppDatabase db) =>
    PersonRepository(db, () => testNow);

Future<List<PersonRow>> rows(AppDatabase db) => db.select(db.people).get();

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// L'écran Personnes, ouvert depuis l'icône de l'onglet Dettes.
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

Future<void> save(WidgetTester tester) => tap(tester, find.text('Enregistrer'));

Future<void> addPerson(
  WidgetTester tester,
  String name, [
  String? phone,
]) async {
  await tap(tester, find.byTooltip('Ajouter une personne'));
  await tester.enterText(find.byKey(_nameField), name);
  if (phone != null) await tester.enterText(find.byKey(_phoneField), phone);
  await tester.pumpAndSettle();
  await save(tester);
}

List<String> listedNames(WidgetTester tester) => tester
    .widgetList<PersonTile>(find.byType(PersonTile))
    .map((t) => t.person.name)
    .toList();

void main() {
  testWidgets("onglet Dettes : l'icône « Personnes » ouvre la liste", (
    tester,
  ) async {
    await pumpApp(tester);
    await tapTab(tester, Icons.handshake_outlined);

    await tap(tester, find.byTooltip('Personnes'));

    expect(appBarTitle('Personnes'), findsOneWidget);
    expect(find.text('Aucune personne pour le moment.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('ajouter : liste triée, initiales, téléphone', (tester) async {
    final db = await openPeople(tester);

    // Depuis le bouton de la liste vide.
    await tap(
      tester,
      find.widgetWithText(FilledButton, 'Ajouter une personne'),
    );
    expect(appBarTitle('Nouvelle personne'), findsOneWidget);
    await tester.enterText(find.byKey(_nameField), '  Awa Traoré ');
    await save(tester);
    expect(find.text('Personne ajoutée'), findsOneWidget);

    await addPerson(tester, 'ali', '+226 70 12 34 56');

    expect(listedNames(tester), ['ali', 'Awa Traoré']);
    expect(find.text('AT'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    // Le solde remplace le téléphone dans la liste (D5 de la phase 2.7) ;
    // le téléphone est affiché dans le détail.
    expect(find.text('Quitte'), findsNWidgets(2));
    expect(find.text('+226 70 12 34 56'), findsNothing);
    await tap(tester, find.text('ali'));
    expect(find.text('+226 70 12 34 56'), findsOneWidget);
    final saved = await rows(db);
    expect(saved.map((r) => r.name), containsAll(['ali', 'Awa Traoré']));
    expect(saved.singleWhere((r) => r.name == 'Awa Traoré').phone, isNull);
  });

  testWidgets('nom vide et téléphone invalide refusés', (tester) async {
    final db = await openPeople(tester);

    await tap(tester, find.byTooltip('Ajouter une personne'));
    await save(tester);
    expect(find.text('Saisissez un nom.'), findsOneWidget);

    await tester.enterText(find.byKey(_nameField), 'Ali');
    await tester.enterText(find.byKey(_phoneField), 'abc');
    await save(tester);
    expect(find.text('Numéro de téléphone invalide.'), findsOneWidget);
    expect(await rows(db), isEmpty);

    await tester.enterText(find.byKey(_phoneField), '70 12 34 56');
    await save(tester);
    expect((await rows(db)).single.phone, '70 12 34 56');
  });

  testWidgets('homonyme : averti, mais enregistré', (tester) async {
    final db = await openPeople(
      tester,
      seed: (db) => repositoryOf(db).add(name: 'Ali'),
    );

    await tap(tester, find.byTooltip('Ajouter une personne'));
    const help =
        'Une autre personne porte ce nom : ajoutez un téléphone pour les '
        'distinguer.';
    await tester.enterText(find.byKey(_nameField), 'Awa');
    await tester.pumpAndSettle();
    expect(find.text(help), findsNothing);
    await tester.enterText(find.byKey(_nameField), ' ALI ');
    await tester.pumpAndSettle();
    expect(find.text(help), findsOneWidget);

    await save(tester);
    expect(find.text('Personne ajoutée'), findsOneWidget);
    expect(await rows(db), hasLength(2));
  });

  testWidgets('modifier ; sans changement rien n\'est écrit', (tester) async {
    final db = await openPeople(
      tester,
      seed: (db) => repositoryOf(db).add(name: 'Ali', phone: '700000'),
    );
    final before = (await rows(db)).single;

    // Toucher ouvre le détail, « Modifier » ouvre la fiche (D5, D7 de la
    // phase 2.7).
    await tap(tester, find.text('Ali'));
    expect(appBarTitle('Personne'), findsOneWidget);
    await tap(tester, find.byTooltip('Modifier'));
    expect(appBarTitle('Modifier la personne'), findsOneWidget);
    // La personne elle-même n'est pas un homonyme.
    expect(find.textContaining('Une autre personne'), findsNothing);
    await save(tester);
    expect(find.text('Personne modifiée'), findsNothing);
    expect((await rows(db)).single, before);

    await tap(tester, find.byTooltip('Modifier'));
    await tester.enterText(find.byKey(_nameField), 'Ali Kaboré');
    await tester.enterText(find.byKey(_phoneField), '');
    await save(tester);

    expect(find.text('Personne modifiée'), findsOneWidget);
    expect(find.text('Ali Kaboré'), findsOneWidget);
    final row = (await rows(db)).single;
    expect(row.name, 'Ali Kaboré');
    expect(row.phone, isNull);
  });

  testWidgets('supprimer puis « Annuler »', (tester) async {
    final db = await openPeople(
      tester,
      seed: (db) => repositoryOf(db).add(name: 'Ali'),
    );

    await tap(tester, find.text('Ali'));
    await tap(tester, find.byTooltip('Modifier'));
    await tap(tester, find.byTooltip('Supprimer'));

    // Retour à la liste, qui affiche le message (D7 de la phase 2.7).
    expect(find.text('Personne supprimée'), findsOneWidget);
    expect(find.byType(PersonTile), findsNothing);
    expect((await rows(db)).single.deletedAt, isNotNull);

    await tap(tester, find.text('Annuler'));
    expect(listedNames(tester), ['Ali']);
    expect((await rows(db)).single.deletedAt, isNull);
  });

  testWidgets('personne introuvable : état vide', (tester) async {
    await openPeople(tester);

    unawaited(
      GoRouter.of(tester.element(find.byType(PeopleScreen)))
          .push(AppRoutes.editPerson('00000000-0000-4000-8000-000000000000')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cette personne n\'existe plus.'), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
    expect(find.byTooltip('Supprimer'), findsNothing);
  });

  testWidgets('en anglais', (tester) async {
    await openPeople(tester, locale: const Locale('en'));

    expect(appBarTitle('People'), findsOneWidget);
    expect(find.text('No people yet.'), findsOneWidget);
    await tap(tester, find.byTooltip('Add a person'));
    expect(appBarTitle('New person'), findsOneWidget);
    await tap(tester, find.text('Save'));
    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Phone (optional)'), findsOneWidget);
  });
}
