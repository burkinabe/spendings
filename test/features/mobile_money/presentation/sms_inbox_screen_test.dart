import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/mobile_money/data/sms_import_repository.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';
import 'package:spendings/features/mobile_money/presentation/sms_inbox_screen.dart';
import 'package:spendings/features/transactions/presentation/amount_format.dart';

import '../../../helpers.dart';
import '../fixture_cases.dart';

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );
  final moov = FixtureFile.load(
    moovFixturesPath,
    MobileMoneyOperator.moovMoney,
  );
  FixtureCase orangeCase(String id) =>
      orange.cases.firstWhere((c) => c.id == id);
  FixtureCase moovCase(String id) => moov.cases.firstWhere((c) => c.id == id);

  Future<void> importCases(AppDatabase db, List<FixtureCase> cases) async {
    final repository = SmsImportRepository(db, () => testNow);
    for (final c in cases) {
      await repository.importSms(
        sender: c.sender,
        body: c.body,
        receivedAt: c.receivedAt,
      );
    }
  }

  Future<void> setSize(WidgetTester tester, Size size) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
  }

  /// Lance l'app, importe [cases], ouvre Transactions puis « À valider ».
  Future<AppDatabase> openInbox(
    WidgetTester tester, {
    List<FixtureCase> cases = const [],
    Locale locale = const Locale('fr'),
  }) async {
    final db = await pumpApp(tester, locale: locale);
    await importCases(db, cases);
    await tapTab(tester, Icons.receipt_long_outlined);
    await tester.tap(find.byKey(const Key('smsInboxButton')));
    await tester.pumpAndSettle();
    return db;
  }

  Future<List<SmsImportRow>> rows(AppDatabase db) =>
      db.select(db.smsImports).get();

  Finder cardOf(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(SmsImportCard));

  group('bouton et badge', () {
    testWidgets('badge masqué sans proposition, nombre sinon', (tester) async {
      final db = await pumpApp(tester);
      await tapTab(tester, Icons.receipt_long_outlined);
      final button = find.byKey(const Key('smsInboxButton'));
      expect(button, findsOneWidget);
      expect(
        tester
            .widget<Badge>(
              find.descendant(of: button, matching: find.byType(Badge)),
            )
            .isLabelVisible,
        isFalse,
      );
      expect(find.byTooltip('À valider'), findsOneWidget);

      await importCases(db, [
        orangeCase('transfer_sent_zero_fees'),
        moovCase('merchant_payment'),
      ]);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: button, matching: find.text('2')),
        findsOneWidget,
      );
      expect(find.byTooltip('À valider : 2 opérations'), findsOneWidget);
    });
  });

  group('liste', () {
    testWidgets('état vide avec « Coller un SMS »', (tester) async {
      await openInbox(tester);
      expect(appBarTitle('À valider'), findsOneWidget);
      expect(
        find.text('Aucune opération Mobile Money à valider.'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Coller un SMS'),
        findsOneWidget,
      );
    });

    testWidgets('carte : nature, contrepartie, montant, catégorie', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openInbox(tester, cases: [orangeCase('transfer_sent_zero_fees')]);
      final card = cardOf('ISSOUFOU');
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Envoi · Orange Money')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.text(
            formatSigned(const Money(-5000, Currency.xof), 'fr'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Autres dépenses')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'Catégorie : Autres dépenses\. Toucher pour changer'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('revenu, frais, dépôt', (tester) async {
      await openInbox(
        tester,
        cases: [
          orangeCase('transfer_received'),
          moovCase('bill_payment_sonabel'),
          orangeCase('cash_in_agent'),
        ],
      );
      expect(
        find.descendant(
          of: cardOf('AWA KABORE'),
          matching: find.text(
            formatSigned(const Money(10000, Currency.xof), 'fr'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cardOf('AWA KABORE'),
          matching: find.text('Autres revenus'),
        ),
        findsOneWidget,
      );

      final bill = cardOf('SONABEL');
      await tester.scrollUntilVisible(bill, 200);
      expect(
        find.descendant(
          of: bill,
          matching: find.text(
            'Frais : ${const Money(150, Currency.xof).format('fr')}',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bill,
          matching: find.text('Factures (eau, électricité)'),
        ),
        findsOneWidget,
      );

      final cash = cardOf('AGENT EXEMPLE SERVICES');
      await tester.scrollUntilVisible(cash, 200);
      expect(
        find.descendant(
          of: cash,
          matching: find.text(
            'Mouvement entre espèces et portefeuille : seuls les frais sont '
            'enregistrés.',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cash,
          matching: find.byKey(const Key('smsCategoryChip')),
        ),
        findsNothing,
      );
    });

    testWidgets('« Voir le SMS » affiche puis masque le texte', (tester) async {
      final transfer = orangeCase('transfer_sent_zero_fees');
      await openInbox(tester, cases: [transfer]);
      expect(find.text(transfer.body), findsNothing);
      await tester.tap(find.text('Voir le SMS'));
      await tester.pumpAndSettle();
      expect(find.text(transfer.body), findsOneWidget);
      await tester.tap(find.text('Masquer le SMS'));
      await tester.pumpAndSettle();
      expect(find.text(transfer.body), findsNothing);
    });
  });

  group('décisions', () {
    testWidgets('valider avec la catégorie suggérée, puis annuler', (
      tester,
    ) async {
      final db = await openInbox(
        tester,
        cases: [orangeCase('transfer_sent_zero_fees')],
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();

      expect(find.text('Opération validée'), findsOneWidget);
      expect(cardOf('ISSOUFOU'), findsNothing);
      final transactions = await db.select(db.transactions).get();
      expect(transactions, hasLength(1));
      expect(
        transactions.single.categoryId,
        defaultCategoryId(otherExpenseKey),
      );
      expect((await rows(db)).single.status, SmsImportStatus.accepted);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(cardOf('ISSOUFOU'), findsOneWidget);
      expect((await rows(db)).single.status, SmsImportStatus.pending);
      expect(
        (await db.select(db.transactions).get()).single.deletedAt,
        isNotNull,
      );
    });

    testWidgets('changer la catégorie avant de valider', (tester) async {
      final db = await openInbox(
        tester,
        cases: [orangeCase('merchant_payment')],
      );
      expect(find.text('Achats'), findsOneWidget);
      await tester.tap(find.byKey(const Key('smsCategoryChip')));
      await tester.pumpAndSettle();
      expect(find.text('Choisir la catégorie'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Alimentation'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('smsCategoryChip')),
          matching: find.text('Alimentation'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();
      expect(
        (await db.select(db.transactions).get()).single.categoryId,
        defaultCategoryId('food'),
      );
    });

    testWidgets('valider avec frais crée deux transactions', (tester) async {
      final db = await openInbox(
        tester,
        cases: [moovCase('bill_payment_sonabel')],
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();
      final transactions = await db.select(db.transactions).get();
      expect(
        transactions.map((t) => t.amountMinor),
        unorderedEquals([10000, 150]),
      );
    });

    testWidgets('dépôt sans frais : valider ne crée rien', (tester) async {
      final db = await openInbox(tester, cases: [orangeCase('cash_in_agent')]);
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();
      expect(find.text('Opération validée'), findsOneWidget);
      expect(await db.select(db.transactions).get(), isEmpty);
      expect((await rows(db)).single.status, SmsImportStatus.accepted);
    });

    testWidgets('ignorer, puis annuler', (tester) async {
      final db = await openInbox(
        tester,
        cases: [orangeCase('transfer_sent_zero_fees')],
      );
      await tester.tap(find.widgetWithText(TextButton, 'Ignorer'));
      await tester.pumpAndSettle();
      expect(find.text('Opération ignorée'), findsOneWidget);
      expect(cardOf('ISSOUFOU'), findsNothing);
      expect((await rows(db)).single.status, SmsImportStatus.ignored);
      expect(await db.select(db.transactions).get(), isEmpty);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(cardOf('ISSOUFOU'), findsOneWidget);
    });
  });

  group('coller un SMS', () {
    Future<void> paste(WidgetTester tester, String body) async {
      await tester.enterText(find.byKey(const Key('smsPasteField')), body);
      await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
      await tester.pumpAndSettle();
    }

    testWidgets('ajouté, puis déjà connu', (tester) async {
      final db = await openInbox(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Coller un SMS'));
      await tester.pumpAndSettle();
      expect(appBarTitle('Coller un SMS'), findsOneWidget);

      await paste(tester, orangeCase('transfer_sent_zero_fees').body);
      expect(appBarTitle('À valider'), findsOneWidget);
      expect(find.text('Ajouté à valider'), findsOneWidget);
      expect(cardOf('ISSOUFOU'), findsOneWidget);
      expect((await rows(db)).single.sender, 'OrangeMoney');

      await tester.tap(find.byTooltip('Coller un SMS'));
      await tester.pumpAndSettle();
      await paste(tester, orangeCase('transfer_sent_zero_fees').body);
      expect(
        find.text('Déjà connu : cette opération a déjà été ajoutée.'),
        findsOneWidget,
      );
      expect(await rows(db), hasLength(1));
    });

    testWidgets('Moov Money choisi', (tester) async {
      final db = await openInbox(tester);
      await tester.tap(find.byTooltip('Coller un SMS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Moov Money'));
      await tester.pumpAndSettle();
      await paste(tester, moovCase('transfer_sent').body);
      expect(find.text('Ajouté à valider'), findsOneWidget);
      expect((await rows(db)).single.sender, 'Moov Money');
    });

    testWidgets('non reconnu ou vide : message, rien stocké', (tester) async {
      final db = await openInbox(tester);
      await tester.tap(find.byTooltip('Coller un SMS'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
      await tester.pumpAndSettle();
      expect(find.text('Collez ou saisissez le texte du SMS.'), findsOneWidget);

      // SMS Moov avec Orange Money choisi.
      await paste(tester, moovCase('transfer_sent').body);
      expect(
        find.text(
          'SMS non reconnu : ce n\'est pas une confirmation Orange Money '
          'lisible.',
        ),
        findsOneWidget,
      );
      expect(await rows(db), isEmpty);
    });
  });

  group('anglais et petits écrans', () {
    testWidgets('textes en anglais', (tester) async {
      await openInbox(
        tester,
        locale: const Locale('en'),
        cases: [orangeCase('transfer_sent_zero_fees')],
      );
      expect(appBarTitle('To review'), findsOneWidget);
      expect(find.text('Sent · Orange Money'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Ignore'), findsOneWidget);
      expect(find.text('Show SMS'), findsOneWidget);
      expect(find.text('Other expenses'), findsOneWidget);
    });

    for (final locale in const [Locale('fr'), Locale('en')]) {
      testWidgets('360 dp, contrepartie longue (${locale.languageCode})', (
        tester,
      ) async {
        await setSize(tester, const Size(360, 740));
        final db = await pumpApp(tester, locale: locale);
        await SmsImportRepository(db, () => testNow).importSms(
          sender: 'Moov Money',
          body: moovCase('transfer_sent').body.replaceFirst(
            'ISSOUFOU SAWADOGO',
            'ETABLISSEMENTS COMMERCIAUX OUEDRAOGO ET FRERES DE OUAGADOUGOU',
          ),
          receivedAt: testNow,
        );
        await importCases(db, [moovCase('bill_payment_sonabel')]);
        await tapTab(tester, Icons.receipt_long_outlined);
        await tester.tap(find.byKey(const Key('smsInboxButton')));
        await tester.pumpAndSettle();

        expect(find.byType(SmsImportCard), findsNWidgets(2));
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('smsCategoryChip')).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
