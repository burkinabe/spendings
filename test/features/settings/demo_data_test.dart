import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/app/app.dart';
import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/account/data/google_account_providers.dart';
import 'package:spendings/features/app_lock/data/app_authenticator.dart';
import 'package:spendings/features/app_lock/data/secure_window.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/reminders/data/reminder_scheduler.dart';
import 'package:spendings/features/settings/data/demo_data.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../helpers.dart';
import '../account/fake_google_account_service.dart';

void main() {
  group('DemoDataService', () {
    late AppDatabase db;
    late DemoDataService service;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      service = DemoDataService(db, () => testNow);
    });

    tearDown(() => db.close());

    Future<List<TransactionRow>> rows(AppDatabase database) =>
        database.select(database.transactions).get();

    test('génère environ 300 dépenses réalistes sur 6 mois', () async {
      final added = await service.generate();
      final everything = await rows(db);
      final all = everything
          .where((r) => r.type == TransactionType.expense)
          .toList();

      expect(added, everything.length);
      expect(all.length, inInclusiveRange(250, 400));
      final dates = all.map((r) => r.date).toList()..sort();
      expect(dates.last, LocalDate(2026, 11, 28));
      expect(dates.first.isBefore(LocalDate(2026, 6, 15)), isTrue);
      expect(all.every((r) => r.currency == 'XOF'), isTrue);
      expect(
        all.every((r) => r.amountMinor >= 100 && r.amountMinor <= 50000),
        isTrue,
      );
      expect(all.every((r) => r.amountMinor % 25 == 0), isTrue);
      final withNote = all.where((r) => r.note != null).length;
      expect(withNote, inInclusiveRange(all.length ~/ 5, all.length ~/ 2));
    });

    test('dépenses identiques à celles de la phase 1.3', () async {
      await service.generate();
      final expenses = (await rows(db))
          .where((r) => r.type == TransactionType.expense)
          .toList();
      TransactionRow byId(String id) => expenses.singleWhere((r) => r.id == id);

      // Valeurs relevées avant l'ajout des revenus : régénérer sur un
      // appareil qui a déjà les dépenses de démo n'ajoute que les revenus.
      expect(expenses, hasLength(350));
      expect(expenses.fold<int>(0, (sum, r) => sum + r.amountMinor), 4263100);
      expect(byId(DemoDataService.idOf(0)).date, LocalDate(2026, 11, 28));
      expect(byId(DemoDataService.idOf(0)).amountMinor, 17325);
      expect(byId(DemoDataService.idOf(349)).date, LocalDate(2026, 5, 30));
      expect(byId(DemoDataService.idOf(349)).amountMinor, 49400);
    });

    test("un salaire par mois, le 28 ou la veille d'un dimanche", () async {
      await service.generate();
      final incomes = (await rows(db))
          .where((r) => r.type == TransactionType.income)
          .toList();
      final salaries =
          incomes
              .where((r) => r.categoryId == defaultCategoryId('salary'))
              .map((r) => r.date)
              .toList()
            ..sort();

      // Du 30 mai au 28 novembre 2026 : juin à novembre. Le 28 juin 2026
      // est un dimanche, le salaire tombe donc le 27.
      expect(salaries, [
        LocalDate(2026, 6, 27),
        LocalDate(2026, 7, 28),
        LocalDate(2026, 8, 28),
        LocalDate(2026, 9, 28),
        LocalDate(2026, 10, 28),
        LocalDate(2026, 11, 28),
      ]);
      expect(
        incomes
            .where((r) => r.categoryId == defaultCategoryId('salary'))
            .every((r) => r.amountMinor == DemoDataService.salary),
        isTrue,
      );
      final others = incomes.where(
        (r) => r.categoryId != defaultCategoryId('salary'),
      );
      expect(others, isNotEmpty);
      for (final r in others) {
        expect(
          r.categoryId,
          isIn([
            defaultCategoryId('business'),
            defaultCategoryId('gift_received'),
          ]),
        );
        expect(r.amountMinor, inInclusiveRange(5000, 75000));
        expect(r.amountMinor % 25, 0);
        expect(r.date.isBefore(LocalDate(2026, 5, 30)), isFalse);
        expect(r.date.isAfter(LocalDate(2026, 11, 28)), isFalse);
      }
      expect(incomes.length, lessThanOrEqualTo(DemoDataService.maxIncomeCount));
    });

    test('déterministe : même résultat sur deux bases', () async {
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await service.generate();
      await DemoDataService(other, () => testNow).generate();

      String fingerprint(List<TransactionRow> list) =>
          (list
                  .map(
                    (r) =>
                        '${r.id}|${r.type}|${r.date}|${r.amountMinor}|'
                        '${r.categoryId}|${r.note}',
                  )
                  .toList()
                ..sort())
              .join('\n');
      expect(fingerprint(await rows(other)), fingerprint(await rows(db)));
    });

    test('une deuxième génération n\'ajoute rien', () async {
      final first = await service.generate();
      expect(await service.generate(), 0);
      expect(await rows(db), hasLength(first));
    });

    test('la suppression épargne les vraies dépenses', () async {
      final real = await TransactionRepository(db, () => testNow)
          .addTransaction(
            type: TransactionType.expense,
            amount: Money(1500, Currency.xof),
            date: LocalDate(2026, 11, 28),
            categoryId: defaultCategoryId('food'),
          );
      final added = await service.generate();

      expect(await service.delete(), added);
      expect((await rows(db)).map((r) => r.id), [real.id]);
      expect(await service.delete(), 0);
    });
  });

  group('Réglages → Développement', () {
    Future<void> openSettings(
      WidgetTester tester, {
      required bool debug,
    }) async {
      // Écran haut : les Réglages comptent assez de tuiles pour pousser la
      // section Développement hors de l'écran de test par défaut.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = memoryDatabase();
      closeAfterUnmount(tester, db);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => testNow),
            appDatabaseProvider.overrideWithValue(db),
            isDebugBuildProvider.overrideWithValue(debug),
            appAuthenticatorProvider.overrideWithValue(
              const UnsupportedAppAuthenticator(),
            ),
            secureWindowProvider.overrideWithValue(const NoSecureWindow()),
            reminderSchedulerProvider.overrideWithValue(
              const UnsupportedReminderScheduler(),
            ),
            googleAccountServiceProvider.overrideWithValue(
              FakeGoogleAccountService(supported: false),
            ),
          ],
          child: const SpendingsApp(locale: Locale('fr')),
        ),
      );
      await tester.pumpAndSettle();
      await tapTab(tester, Icons.settings_outlined);
    }

    testWidgets('section absente hors débogage', (tester) async {
      await openSettings(tester, debug: false);
      expect(find.text('Développement'), findsNothing);
      expect(find.text('Générer des données de démo'), findsNothing);
    });

    testWidgets('générer puis supprimer après confirmation', (tester) async {
      await openSettings(tester, debug: true);

      await tester.tap(find.text('Générer des données de démo'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('transactions de démo ajoutées'),
        findsOneWidget,
      );

      await tapTab(tester, Icons.receipt_long_outlined);
      expect(find.text("Aujourd'hui"), findsWidgets);

      await tapTab(tester, Icons.settings_outlined);
      await tester.tap(find.text('Supprimer les données de démo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.textContaining('supprimée'), findsNothing);

      await tester.tap(find.text('Supprimer les données de démo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Supprimer'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('transactions de démo supprimées'),
        findsOneWidget,
      );

      await tapTab(tester, Icons.receipt_long_outlined);
      expect(
        find.text('Aucune dépense ni rentrée d\'argent pour le moment.'),
        findsOneWidget,
      );
    });
  });
}
