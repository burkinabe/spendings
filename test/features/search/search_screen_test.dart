import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../helpers.dart';

Future<void> _seed(AppDatabase db, {int extraNotes = 0}) async {
  final food = await (db.select(
    db.categories,
  )..where((t) => t.key.equals('food'))).get();
  final transactions = TransactionRepository(db, () => testNow);
  await transactions.addTransaction(
    type: TransactionType.expense,
    amount: Money(2500, Currency.xof),
    date: LocalDate(2026, 11, 20),
    categoryId: food.single.id,
    note: 'Marché de Zogona',
  );
  for (var i = 0; i < extraNotes; i++) {
    await transactions.addTransaction(
      type: TransactionType.expense,
      amount: Money(100 + i, Currency.xof),
      date: LocalDate(2026, 11, 1 + i % 20),
      categoryId: food.single.id,
      note: 'Taxi $i',
    );
  }
  final people = PersonRepository(db, () => testNow);
  final awa = await people.add(name: 'Awa Traoré');
  await DebtRepository(db, () => testNow).add(
    direction: DebtDirection.owedToMe,
    personId: awa.id,
    amount: Money(7000, Currency.xof),
    date: LocalDate(2026, 11, 10),
    note: 'Prêt tontine',
  );
}

Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('searchButton')));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('searchField')), text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la loupe est présente dans les quatre onglets', (tester) async {
    await pumpApp(tester, seed: _seed);
    for (final tab in ['Accueil', 'Transactions', 'Dettes', 'Réglages']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('searchButton')),
        findsOneWidget,
        reason: tab,
      );
    }
  });

  testWidgets("l'écran s'ouvre avec une aide et sans barre d'onglets", (
    tester,
  ) async {
    await pumpApp(tester, seed: _seed);
    await _openSearch(tester);

    expect(find.byKey(const Key('searchField')), findsOneWidget);
    expect(find.textContaining('Tapez un mot'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('résultats groupés avec leur nombre', (tester) async {
    await pumpApp(tester, seed: _seed);
    await _openSearch(tester);

    await _type(tester, 'zogona');
    expect(find.text('Transactions (1)'), findsOneWidget);
    expect(find.textContaining('Marché de Zogona'), findsOneWidget);
    expect(find.textContaining('Dettes et créances'), findsNothing);

    await _type(tester, 'awa');
    expect(find.text('Dettes et créances (1)'), findsOneWidget);
    expect(find.text('Personnes (1)'), findsOneWidget);
  });

  testWidgets('sans accents ni casse, et message sans résultat', (
    tester,
  ) async {
    await pumpApp(tester, seed: _seed);
    await _openSearch(tester);

    await _type(tester, 'MARCHE');
    expect(find.textContaining('Marché de Zogona'), findsOneWidget);

    await _type(tester, 'introuvable');
    expect(find.text('Aucun résultat.'), findsOneWidget);
  });

  testWidgets('le bouton effacer vide le champ et revient à l\'aide', (
    tester,
  ) async {
    await pumpApp(tester, seed: _seed);
    await _openSearch(tester);
    expect(find.byKey(const Key('searchClear')), findsNothing);

    await _type(tester, 'awa');
    await tester.tap(find.byKey(const Key('searchClear')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tapez un mot'), findsOneWidget);
    expect(find.byKey(const Key('searchClear')), findsNothing);
  });

  testWidgets('plus de 50 résultats : invitation à préciser', (tester) async {
    await pumpApp(tester, seed: (db) => _seed(db, extraNotes: 55));
    await _openSearch(tester);

    await _type(tester, 'taxi');
    expect(find.text('Transactions (55)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Précisez votre recherche pour voir la suite.'),
      500,
      scrollable: find.descendant(
        of: find.byKey(const Key('searchResults')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      find.text('Précisez votre recherche pour voir la suite.'),
      findsOneWidget,
    );
  });

  testWidgets('toucher une personne ouvre sa fiche, retour conserve la '
      'recherche', (tester) async {
    await pumpApp(tester, seed: _seed);
    await _openSearch(tester);
    await _type(tester, 'awa');

    await tester.tap(find.text('Awa Traoré').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('searchField')), findsNothing);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('searchField')), findsOneWidget);
    expect(find.text('Personnes (1)'), findsOneWidget);
  });

  testWidgets('toucher une transaction ouvre son édition', (tester) async {
    await pumpApp(tester, seed: _seed);
    await _openSearch(tester);
    await _type(tester, 'zogona');

    await tester.tap(find.textContaining('Marché de Zogona'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('searchField')), findsNothing);
    expect(find.text('Marché de Zogona'), findsOneWidget);
  });

  testWidgets('la requête est effacée à la réouverture', (tester) async {
    await pumpApp(tester, seed: _seed);
    await _openSearch(tester);
    await _type(tester, 'awa');

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await _openSearch(tester);

    expect(find.textContaining('Tapez un mot'), findsOneWidget);
    expect(find.text('Personnes (1)'), findsNothing);
  });

  testWidgets('textes en anglais', (tester) async {
    await pumpApp(tester, locale: const Locale('en'), seed: _seed);
    await tester.tap(find.byKey(const Key('searchButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Type a word'), findsOneWidget);

    await _type(tester, 'awa');
    expect(find.text('People (1)'), findsOneWidget);
    expect(find.text('Debts and loans (1)'), findsOneWidget);

    await _type(tester, 'zzz');
    expect(find.text('No results.'), findsOneWidget);
  });
}
