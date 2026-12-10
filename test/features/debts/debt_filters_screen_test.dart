import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/app/app.dart';
import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/app_lock/data/app_authenticator.dart';
import 'package:spendings/features/app_lock/data/secure_window.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/presentation/debts_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/reminders/data/reminder_scheduler.dart';

import '../../helpers.dart';

const _chip = Key('showSettledChip');
const _allSettled = Key('allSettledEmpty');

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Dettes d'Ali au 28 novembre 2026, repérées par leur montant :
///
/// - « Je dois » : 1 000 en retard (échéance 10 nov.), 2 000 à venir
///   (15 déc.), 3 000 sans échéance, 4 000 soldée ;
/// - « On me doit » : 5 000 à venir (1er déc.), 6 000 sans échéance.
Future<void> seedAli(AppDatabase db) async {
  final ali = await PersonRepository(db, () => testNow).add(name: 'Ali');
  final debts = DebtRepository(db, () => testNow);
  Future<Debt> add(
    DebtDirection direction,
    int minor,
    int day, {
    LocalDate? due,
  }) => debts.add(
    direction: direction,
    personId: ali.id,
    amount: Money(minor, Currency.xof),
    date: LocalDate(2026, 11, day),
    dueDate: due,
  );
  await add(DebtDirection.iOwe, 1000, 1, due: LocalDate(2026, 11, 10));
  await add(DebtDirection.iOwe, 2000, 5, due: LocalDate(2026, 12, 15));
  await add(DebtDirection.iOwe, 3000, 20);
  final settled = await add(DebtDirection.iOwe, 4000, 3);
  await RepaymentRepository(db, () => testNow).add(
    debtId: settled.id,
    amount: Money(4000, Currency.xof),
    date: LocalDate(2026, 11, 4),
  );
  await add(DebtDirection.owedToMe, 5000, 2, due: LocalDate(2026, 12, 1));
  await add(DebtDirection.owedToMe, 6000, 10);
}

/// L'onglet Dettes avec [seed] en base.
Future<AppDatabase> openDebts(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db) seed = seedAli,
}) async {
  final db = await pumpApp(tester, locale: locale);
  await seed(db);
  await tapTab(tester, Icons.handshake_outlined);
  return db;
}

/// Relance l'application sur la même base (nouveaux providers), puis
/// rouvre l'onglet Dettes.
Future<void> restart(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => testNow),
        appDatabaseProvider.overrideWithValue(db),
        appAuthenticatorProvider.overrideWithValue(
          const UnsupportedAppAuthenticator(),
        ),
        secureWindowProvider.overrideWithValue(const NoSecureWindow()),
        reminderSchedulerProvider.overrideWithValue(
          const UnsupportedReminderScheduler(),
        ),
      ],
      child: const SpendingsApp(locale: Locale('fr')),
    ),
  );
  await tester.pumpAndSettle();
  await tapTab(tester, Icons.handshake_outlined);
}

/// Montants des lignes affichées, dans l'ordre.
List<int> rows(WidgetTester tester) => tester
    .widgetList<DebtTile>(find.byType(DebtTile))
    .map((t) => t.entry.debt.amount.minorUnits)
    .toList();

bool chipSelected(WidgetTester tester) =>
    tester.widget<FilterChip>(find.byKey(_chip)).selected;

/// Élément du menu de tri dont le texte est [label].
Finder sortItem(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((w) => w is CheckedPopupMenuItem),
);

Future<void> chooseSort(WidgetTester tester, String label) async {
  await tap(tester, find.byTooltip('Trier'));
  await tap(tester, sortItem(label));
}

void main() {
  testWidgets('soldées masquées par défaut, puis affichées et mémorisées', (
    tester,
  ) async {
    final db = await openDebts(tester);

    expect(chipSelected(tester), isFalse);
    expect(rows(tester), [3000, 2000, 1000]);
    // Nombre des lignes affichées (D2).
    expect(find.text('3 dettes'), findsOneWidget);

    await tap(tester, find.byKey(_chip));
    expect(chipSelected(tester), isTrue);
    expect(rows(tester), [3000, 2000, 4000, 1000]);
    expect(find.text('4 dettes'), findsOneWidget);
    expect(await db.readMeta('debts_show_settled'), 'true');

    // Commun aux deux onglets.
    await tap(tester, find.widgetWithText(Tab, 'On me doit'));
    expect(chipSelected(tester), isTrue);

    // Gardé après un redémarrage (D5).
    await restart(tester, db);
    expect(chipSelected(tester), isTrue);
    expect(rows(tester), [3000, 2000, 4000, 1000]);

    await tap(tester, find.byKey(_chip));
    expect(rows(tester), [3000, 2000, 1000]);
  });

  testWidgets('tri par échéance dans les deux onglets, mémorisé', (
    tester,
  ) async {
    final db = await openDebts(tester);

    await chooseSort(tester, 'Échéance la plus proche');
    // En retard, à venir, sans échéance (D3).
    expect(rows(tester), [1000, 2000, 3000]);

    await tap(tester, find.byKey(_chip));
    expect(rows(tester), [1000, 2000, 3000, 4000]);

    await tap(tester, find.widgetWithText(Tab, 'On me doit'));
    expect(rows(tester), [5000, 6000]);

    await restart(tester, db);
    await tap(tester, find.widgetWithText(Tab, 'On me doit'));
    expect(rows(tester), [5000, 6000]);
    await tap(tester, find.byTooltip('Trier'));
    final checked = tester
        .widgetList<CheckedPopupMenuItem<Object?>>(
          find.byWidgetPredicate((w) => w is CheckedPopupMenuItem),
        )
        .where((item) => item.checked);
    expect(checked, hasLength(1));
    expect(
      find.descendant(
        of: find.byWidget(checked.single),
        matching: find.text('Échéance la plus proche'),
      ),
      findsOneWidget,
    );

    await tap(tester, sortItem('Plus récentes'));
    expect(rows(tester), [6000, 5000]);
  });

  testWidgets('remboursée entièrement : disparaît ; « Annuler » la ramène', (
    tester,
  ) async {
    await openDebts(tester);

    Future<void> repayAll(int minor) async {
      await tap(
        tester,
        find.byWidgetPredicate(
          (w) => w is DebtTile && w.entry.debt.amount.minorUnits == minor,
        ),
      );
      await tap(tester, find.byKey(const Key('addRepayment')));
      await tap(tester, find.byKey(const Key('payAll')));
      await tap(tester, find.text('Enregistrer'));
    }

    // Sans « Annuler » : la dette quitte la liste (D7).
    await repayAll(3000);
    await tap(tester, find.byType(BackButton));
    expect(rows(tester), [2000, 1000]);

    // « Annuler » dans le détail : elle revient.
    await repayAll(2000);
    await tap(tester, find.text('Annuler'));
    await tap(tester, find.byType(BackButton));
    expect(rows(tester), [2000, 1000]);
  });

  testWidgets('tout est soldé : message dédié et « Afficher les soldées »', (
    tester,
  ) async {
    await openDebts(
      tester,
      seed: (db) async {
        final ali = await PersonRepository(db, () => testNow).add(name: 'Ali');
        final loan = await DebtRepository(db, () => testNow).add(
          direction: DebtDirection.owedToMe,
          personId: ali.id,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, 1),
        );
        await RepaymentRepository(db, () => testNow).add(
          debtId: loan.id,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, 2),
        );
      },
    );

    // « Je dois » vraiment vide : message habituel.
    expect(find.byKey(_allSettled), findsNothing);

    await tap(tester, find.widgetWithText(Tab, 'On me doit'));
    expect(find.byKey(_allSettled), findsOneWidget);
    expect(find.text('Toutes vos créances sont remboursées.'), findsOneWidget);
    expect(
      find.text('Personne ne vous doit rien pour le moment.'),
      findsNothing,
    );

    await tap(
      tester,
      find.descendant(
        of: find.byKey(_allSettled),
        matching: find.text('Afficher les soldées'),
      ),
    );
    expect(rows(tester), [1000]);
    expect(chipSelected(tester), isTrue);
  });

  testWidgets('le détail d\'une personne n\'est pas filtré (D8)', (
    tester,
  ) async {
    // Écran haut : les six lignes du détail sont construites.
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 2000);
    addTearDown(tester.view.reset);
    await openDebts(tester);
    await chooseSort(tester, 'Échéance la plus proche');

    await tap(tester, find.byTooltip('Personnes'));
    await tap(tester, find.text('Ali'));

    expect(appBarTitle('Personne'), findsOneWidget);
    // Toutes ses dettes, soldée comprise, dans l'ordre « Plus récentes ».
    expect(rows(tester), [3000, 2000, 4000, 1000, 6000, 5000]);
  });

  testWidgets('en anglais', (tester) async {
    await openDebts(
      tester,
      locale: const Locale('en'),
      seed: (db) async {
        final ali = await PersonRepository(db, () => testNow).add(name: 'Ali');
        final debt = await DebtRepository(db, () => testNow).add(
          direction: DebtDirection.iOwe,
          personId: ali.id,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, 1),
        );
        await RepaymentRepository(db, () => testNow).add(
          debtId: debt.id,
          amount: Money(1000, Currency.xof),
          date: LocalDate(2026, 11, 2),
        );
      },
    );

    expect(find.text('All your debts are repaid.'), findsOneWidget);
    await tap(tester, find.byTooltip('Sort'));
    expect(find.text('Most recent'), findsOneWidget);
    expect(find.text('Nearest due date'), findsOneWidget);
    await tap(tester, sortItem('Most recent'));

    await tap(tester, find.widgetWithText(FilledButton, 'Show settled'));
    expect(find.widgetWithText(FilterChip, 'Show settled'), findsOneWidget);
    expect(rows(tester), [1000]);
  });
}
