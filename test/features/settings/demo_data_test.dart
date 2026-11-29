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
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/settings/data/demo_data.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';

import '../../helpers.dart';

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
      final all = await rows(db);

      expect(added, all.length);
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

    test('déterministe : même résultat sur deux bases', () async {
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await service.generate();
      await DemoDataService(other, () => testNow).generate();

      String fingerprint(List<TransactionRow> list) =>
          (list
                  .map(
                    (r) =>
                        '${r.id}|${r.date}|${r.amountMinor}|'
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
      final real = await TransactionRepository(db, () => testNow).addExpense(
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
      final db = memoryDatabase();
      addTearDown(db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => testNow),
            appDatabaseProvider.overrideWithValue(db),
            isDebugBuildProvider.overrideWithValue(debug),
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
      expect(find.textContaining('dépenses de démo ajoutées'), findsOneWidget);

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
        find.textContaining('dépenses de démo supprimées'),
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
