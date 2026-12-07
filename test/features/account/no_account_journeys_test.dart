import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/account/data/google_account_service.dart';
import 'package:spendings/features/account/domain/google_account.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/mobile_money/data/sms_import_repository.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/amount_format.dart';

import '../../helpers.dart';
import '../mobile_money/fixture_cases.dart';
import 'fake_google_account_service.dart';

/// Parcours cœur sans compte Google (étape 5.3) : aucun écran ne doit
/// exiger une connexion, quelle que soit la situation du compte (D1, D4).
typedef _Situation = ({String name, GoogleAccountService Function() service});

final _situations = <_Situation>[
  (
    name: 'plateforme sans connexion Google',
    service: () => FakeGoogleAccountService(supported: false),
  ),
  (name: 'non connecté', service: FakeGoogleAccountService.new),
  (
    name: 'connexion en échec (réseau)',
    service: () =>
        FakeGoogleAccountService(signInFailure: GoogleAccountFailure.network),
  ),
  (
    name: 'connexion en échec (configuration)',
    service: () => FakeGoogleAccountService(
      signInFailure: GoogleAccountFailure.configuration,
    ),
  ),
  (
    name: 'reconnexion silencieuse sans fin',
    service: () => FakeGoogleAccountService(silentNeverCompletes: true),
  ),
];

const _amountField = Key('amountField');

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openForm(WidgetTester tester) async {
  await tapTab(tester, Icons.receipt_long_outlined);
  await _tap(tester, find.byType(FloatingActionButton));
}

/// Lance l'app avec [service] ; si une reconnexion silencieuse est possible,
/// l'appareil est marqué « déjà connecté » pour qu'elle ait bien lieu.
Future<AppDatabase> _pump(WidgetTester tester, GoogleAccountService service) =>
    pumpApp(
      tester,
      googleAccount: service,
      seed: service is FakeGoogleAccountService && service.hasSilentAccount
          ? (db) => SettingsRepository(db).setGoogleAccountWasConnected(true)
          : null,
    );

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );

  for (final situation in _situations) {
    group('sans compte — ${situation.name}', () {
      testWidgets('ajouter une dépense puis un revenu', (tester) async {
        final db = await _pump(tester, situation.service());

        await _openForm(tester);
        await tester.enterText(find.byKey(_amountField), '2 500');
        await _tap(tester, find.text('Alimentation'));
        await _tap(tester, find.text('Enregistrer'));
        expect(find.text('Dépense enregistrée'), findsOneWidget);

        await _tap(tester, find.byType(FloatingActionButton));
        await _tap(
          tester,
          find.descendant(
            of: find.byKey(const Key('typeSelector')),
            matching: find.text('Revenu'),
          ),
        );
        await tester.enterText(find.byKey(_amountField), '250 000');
        await _tap(tester, find.text('Salaire'));
        await _tap(tester, find.text('Enregistrer'));
        expect(find.text('Revenu enregistré'), findsOneWidget);

        final saved = await db.select(db.transactions).get();
        expect(
          saved.map((t) => t.amountMinor),
          unorderedEquals([2500, 250000]),
        );
        expect(saved.map((t) => t.type), {
          TransactionType.expense,
          TransactionType.income,
        });
      });

      testWidgets('dette et remboursement', (tester) async {
        final db = await _pump(tester, situation.service());
        final ali = await PersonRepository(db, () => testNow).add(name: 'Ali');
        await DebtRepository(db, () => testNow).add(
          direction: DebtDirection.owedToMe,
          personId: ali.id,
          amount: const Money(15000, Currency.xof),
          date: LocalDate(2026, 11, 20),
        );

        await tapTab(tester, Icons.handshake_outlined);
        await _tap(tester, find.widgetWithText(Tab, 'On me doit'));
        await _tap(tester, find.text('Ali'));
        await _tap(tester, find.byKey(const Key('addRepayment')));
        await tester.enterText(find.byKey(_amountField), '5 000');
        await _tap(tester, find.text('Enregistrer'));

        expect(find.text('Remboursement enregistré'), findsOneWidget);
        final repayments = await db.select(db.repayments).get();
        expect(repayments.single.amountMinor, 5000);
      });

      testWidgets('tableau de bord', (tester) async {
        final db = await _pump(tester, situation.service());
        final categories = await db.select(db.categories).get();
        final repository = TransactionRepository(db, () => testNow);
        await repository.addTransaction(
          type: TransactionType.income,
          amount: const Money(250000, Currency.xof),
          date: LocalDate(2026, 11, 1),
          categoryId: categories.firstWhere((c) => c.type.name == 'income').id,
        );
        await repository.addTransaction(
          type: TransactionType.expense,
          amount: const Money(5000, Currency.xof),
          date: LocalDate(2026, 11, 20),
          categoryId: categories.firstWhere((c) => c.type.name == 'expense').id,
        );
        await tester.pumpAndSettle();

        expect(find.text('novembre 2026'), findsOneWidget);
        String text(String key) =>
            tester.widget<Text>(find.byKey(Key(key))).data!;
        expect(
          text('income:XOF'),
          formatSigned(const Money(250000, Currency.xof), 'fr'),
        );
        expect(
          text('balance:XOF'),
          formatSigned(const Money(245000, Currency.xof), 'fr'),
        );
      });

      testWidgets('valider un SMS Mobile Money', (tester) async {
        final db = await _pump(tester, situation.service());
        final c = orange.cases.firstWhere(
          (c) => c.id == 'transfer_sent_zero_fees',
        );
        await SmsImportRepository(
          db,
          () => testNow,
        ).importSms(sender: c.sender, body: c.body, receivedAt: c.receivedAt);

        await tapTab(tester, Icons.receipt_long_outlined);
        await _tap(tester, find.byKey(const Key('smsInboxButton')));
        await _tap(tester, find.widgetWithText(FilledButton, 'Valider'));

        expect(find.text('Opération validée'), findsOneWidget);
        final transactions = await db.select(db.transactions).get();
        expect(transactions, hasLength(1));
        expect(
          transactions.single.categoryId,
          defaultCategoryId(otherExpenseKey),
        );
      });

      testWidgets('démarrage non bloqué et Réglages accessibles', (
        tester,
      ) async {
        await _pump(tester, situation.service());

        // L'app est affichée et utilisable : barre de navigation présente.
        expect(find.byType(NavigationBar), findsOneWidget);
        await tapTab(tester, Icons.settings_outlined);
        expect(tester.takeException(), isNull);
        expect(appBarTitle('Réglages'), findsOneWidget);
      });
    });
  }

  test('aucun écran hors compte ne lit le compte Google (D4)', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path.contains('lib/features/account/')) continue;
      final source = entity.readAsStringSync();
      if (source.contains('googleAccountProvider') ||
          source.contains('googleAccountServiceProvider') ||
          source.contains('GoogleAccountService')) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty);
  });

  test('le client Drive n\'est lu que par le compte et les réglages', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path.contains('lib/features/account/') ||
          path.contains('lib/features/settings/')) {
        continue;
      }
      final source = entity.readAsStringSync();
      if (source.contains('driveClientProvider') ||
          source.contains('driveAccessProvider') ||
          source.contains('restoreServiceProvider') ||
          source.contains('restoreAvailableProvider') ||
          source.contains('syncServiceProvider') ||
          source.contains('syncLastProvider') ||
          source.contains('autoSyncCoordinatorProvider') ||
          source.contains('autoSyncActiveProvider') ||
          source.contains('autoSyncOffProvider') ||
          source.contains('syncStatusProvider') ||
          source.contains('minuteTickProvider')) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty);
  });
}
