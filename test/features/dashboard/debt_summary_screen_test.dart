import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/theme.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/dashboard/presentation/dashboard_screen.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/amount_format.dart';

import '../../helpers.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String fr(int minor, [Currency currency = Currency.xof]) =>
    formatSigned(Money(minor, currency), 'fr');

/// Une transaction de [minor] le 10 novembre 2026.
Future<void> addTransaction(
  AppDatabase db,
  TransactionType type,
  int minor,
) async {
  final categories = await db.select(db.categories).get();
  final category = categories.firstWhere(
    (c) =>
        c.type ==
        (type == TransactionType.expense
            ? CategoryType.expense
            : CategoryType.income),
  );
  await TransactionRepository(db, () => testNow).addTransaction(
    type: type,
    amount: Money(minor, Currency.xof),
    date: LocalDate(2026, 11, 10),
    categoryId: category.id,
  );
}

/// Novembre 2026 : un revenu et une dépense ; rien en octobre ni avant.
Future<void> seedNovember(AppDatabase db) async {
  await addTransaction(db, TransactionType.income, 250000);
  await addTransaction(db, TransactionType.expense, 5000);
}

const iOwe = DebtDirection.iOwe;
const owedToMe = DebtDirection.owedToMe;

/// Ajoute une dette de [minor] le 10 novembre 2026, envers une nouvelle
/// personne.
Future<Debt> addDebt(
  AppDatabase db,
  DebtDirection direction,
  int minor, {
  Currency currency = Currency.xof,
  LocalDate? due,
}) async {
  final person = await PersonRepository(db, () => testNow).add(name: 'Awa');
  return DebtRepository(db, () => testNow).add(
    direction: direction,
    personId: person.id,
    amount: Money(minor, currency),
    date: LocalDate(2026, 11, 10),
    dueDate: due,
  );
}

Future<void> repay(AppDatabase db, Debt debt, int minor) =>
    RepaymentRepository(db, () => testNow).add(
      debtId: debt.id,
      amount: Money(minor, debt.amount.currency),
      date: LocalDate(2026, 11, 27),
    );

/// Je dois 45 000 (dont 30 000 en retard depuis le 20) ; on me doit
/// 120 000 ; une créance soldée.
Future<void> seedDebts(AppDatabase db) async {
  await addDebt(db, iOwe, 30000, due: LocalDate(2026, 11, 20));
  await addDebt(db, iOwe, 15000);
  await addDebt(db, owedToMe, 120000);
  final settled = await addDebt(db, owedToMe, 8000);
  await repay(db, settled, 8000);
}

/// L'application sur l'Accueil, assez haute pour toutes les cartes.
Future<AppDatabase> openDashboard(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
  Size size = const Size(800, 2000),
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final db = await pumpApp(tester, locale: locale);
  if (seed != null) {
    await seed(db);
    await tester.pumpAndSettle();
  }
  return db;
}

Text textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key)));

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

int debtTabIndex(WidgetTester tester) =>
    tester.widget<TabBar>(find.byType(TabBar)).controller!.index;

final debtCard = find.byKey(const Key('debtSummary'));

void main() {
  testWidgets('sous le mois : montants, signes, couleurs, retards', (
    tester,
  ) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await seedNovember(db);
        await seedDebts(db);
      },
    );

    expect(find.text('Dettes en cours'), findsOneWidget);
    expect(
      tester.getTopLeft(debtCard).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.byType(MonthSummaryCard)).dy,
      ),
    );

    final green = AppColors.light.income;
    final owe = textOf(tester, 'debtTotal:i_owe:XOF');
    expect(owe.data, fr(-45000));
    expect(owe.style?.color, isNot(green));
    final owed = textOf(tester, 'debtTotal:owed_to_me:XOF');
    // La créance soldée n'est pas comptée.
    expect(owed.data, fr(120000));
    expect(owed.style?.color, green);

    final overdue = textOf(tester, 'debtOverdue:i_owe');
    expect(overdue.data, 'dont 1 en retard');
    expect(
      overdue.style?.color,
      Theme.of(tester.element(debtCard)).colorScheme.error,
    );
    expect(find.byKey(const Key('debtOverdue:owed_to_me')), findsNothing);
    expect(find.text('Rien'), findsNothing);
  });

  testWidgets('deux devises jamais additionnées ; « Rien » sans dette', (
    tester,
  ) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await addDebt(db, owedToMe, 2500, currency: Currency.eur);
        await addDebt(db, owedToMe, 5000);
      },
    );

    final totals = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('debtSide:owed_to_me')),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data)
        .toList();
    // Devise par défaut (XOF) d'abord.
    expect(totals, ['On me doit', fr(5000), fr(2500, Currency.eur)]);
    expect(find.byKey(const Key('debtNothing:i_owe')), findsOneWidget);
    expect(find.text('Rien'), findsOneWidget);
  });

  testWidgets('aucune dette ouverte : pas de carte', (tester) async {
    final db = await openDashboard(tester, seed: seedNovember);
    expect(debtCard, findsNothing);

    final debt = await addDebt(db, iOwe, 1000);
    await repay(db, debt, 1000);
    await tester.pumpAndSettle();
    expect(debtCard, findsNothing);
  });

  testWidgets('visible sans transaction, sous l\'invitation', (tester) async {
    await openDashboard(tester, seed: seedDebts);

    final invite = find.byKey(const Key('dashboardFirstExpense'));
    expect(invite, findsOneWidget);
    expect(find.text('Ajouter une dépense'), findsOneWidget);
    expect(debtCard, findsOneWidget);
    expect(
      tester.getTopLeft(debtCard).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(invite).dy),
    );

    await tap(tester, find.text('Ajouter une dépense'));
    expect(appBarTitle('Nouvelle dépense'), findsOneWidget);
  });

  testWidgets('indépendante du mois ; visible sur un mois vide', (
    tester,
  ) async {
    await openDashboard(
      tester,
      seed: (db) async {
        await seedNovember(db);
        await seedDebts(db);
      },
    );

    for (final label in ['octobre 2026', 'septembre 2026']) {
      await tap(tester, find.byTooltip('Mois précédent'));
      expect(find.text(label), findsOneWidget);
      expect(textOf(tester, 'debtTotal:i_owe:XOF').data, fr(-45000));
      expect(textOf(tester, 'debtTotal:owed_to_me:XOF').data, fr(120000));
    }
    // Septembre : aucune transaction, la carte des dettes reste.
    expect(find.text('Aucune transaction en septembre 2026.'), findsOneWidget);
    expect(debtCard, findsOneWidget);
  });

  testWidgets('toucher une ligne ouvre Dettes sur ce sens', (tester) async {
    await openDashboard(tester, seed: seedDebts);

    await tap(tester, find.byKey(const Key('debtSide:owed_to_me')));
    expect(appBarTitle('Dettes'), findsOneWidget);
    expect(containerOf(tester).read(debtTabProvider), owedToMe);
    expect(debtTabIndex(tester), owedToMe.index);

    // L'écran Dettes, déjà ouvert, suit le sens touché (D4).
    await tapTab(tester, Icons.dashboard_outlined);
    await tap(tester, find.byKey(const Key('debtSide:i_owe')));
    expect(appBarTitle('Dettes'), findsOneWidget);
    expect(containerOf(tester).read(debtTabProvider), iOwe);
    expect(debtTabIndex(tester), iOwe.index);
  });

  testWidgets('un remboursement qui solde met la carte à jour', (tester) async {
    late Debt overdue;
    final db = await openDashboard(
      tester,
      seed: (db) async {
        overdue = await addDebt(db, iOwe, 30000, due: LocalDate(2026, 11, 20));
        await addDebt(db, iOwe, 15000);
      },
    );
    expect(textOf(tester, 'debtTotal:i_owe:XOF').data, fr(-45000));
    expect(find.byKey(const Key('debtOverdue:i_owe')), findsOneWidget);

    await repay(db, overdue, 30000);
    await tester.pumpAndSettle();

    expect(textOf(tester, 'debtTotal:i_owe:XOF').data, fr(-15000));
    expect(find.byKey(const Key('debtOverdue:i_owe')), findsNothing);
  });

  testWidgets('en anglais', (tester) async {
    await openDashboard(
      tester,
      locale: const Locale('en'),
      seed: (db) async {
        await addTransaction(db, TransactionType.expense, 1000);
        await addDebt(db, iOwe, 30000, due: LocalDate(2026, 11, 20));
        await addDebt(db, iOwe, 1000, due: LocalDate(2026, 11, 21));
      },
    );

    expect(find.text('Open debts'), findsOneWidget);
    expect(find.text('I owe'), findsOneWidget);
    expect(find.text('Owed to me'), findsOneWidget);
    expect(find.text('Nothing'), findsOneWidget);
    expect(find.textContaining('2 overdue'), findsOneWidget);
  });

  // Écran étroit (360 dp) : la police des tests est environ deux fois plus
  // large que Roboto (voir debt_tile_narrow_test.dart).
  for (final locale in ['fr', 'en']) {
    testWidgets('360 dp, $locale, deux devises et des retards', (tester) async {
      await openDashboard(
        tester,
        locale: Locale(locale),
        size: const Size(360, 2000),
        seed: (db) async {
          await seedNovember(db);
          await addDebt(db, iOwe, 150000000, due: LocalDate(2026, 11, 11));
          await addDebt(
            db,
            iOwe,
            9999999,
            currency: Currency.eur,
            due: LocalDate(2026, 11, 12),
          );
          await addDebt(db, owedToMe, 75000000);
          await addDebt(db, owedToMe, 1234567, currency: Currency.usd);
        },
      );

      expect(debtCard, findsOneWidget);
      expect(find.byKey(const Key('debtOverdue:i_owe')), findsOneWidget);
      // Un débordement de mise en page fait échouer le test.
      expect(tester.takeException(), isNull);
    });
  }
}
