import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/theme.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/domain/debt_status.dart';
import 'package:spendings/features/debts/presentation/debt_status_pill.dart';
import 'package:spendings/features/debts/presentation/debts_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../helpers.dart';

/// Rapport de contraste WCAG entre deux couleurs.
double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  final (light, dark) = la > lb ? (la, lb) : (lb, la);
  return (light + 0.05) / (dark + 0.05);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

final today = LocalDate(2026, 11, 28);

/// Quatre créances envers Ali, une par statut, au 28 novembre 2026 ;
/// soldées affichées (masquées par défaut depuis la phase 2.8).
Future<AppDatabase> openWithStatuses(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
}) async {
  final db = await pumpApp(tester, locale: locale);
  await SettingsRepository(db).setDebtsShowSettled(true);
  final ali = await PersonRepository(db, () => testNow).add(name: 'Ali');
  final debts = DebtRepository(db, () => testNow);
  final repayments = RepaymentRepository(db, () => testNow);
  Future<Debt> loan(int minor, int day, {LocalDate? due}) => debts.add(
    direction: DebtDirection.owedToMe,
    personId: ali.id,
    amount: Money(minor, Currency.xof),
    date: LocalDate(2026, 11, day),
    dueDate: due,
  );
  // En cours : échéance aujourd'hui (encore à temps).
  await loan(1000, 4, due: today);
  // Partiel.
  final partial = await loan(2000, 3);
  await repayments.add(
    debtId: partial.id,
    amount: Money(500, Currency.xof),
    date: today,
  );
  // En retard : échéance hier, partiellement remboursée.
  final overdue = await loan(3000, 2, due: LocalDate(2026, 11, 27));
  await repayments.add(
    debtId: overdue.id,
    amount: Money(1000, Currency.xof),
    date: today,
  );
  // Soldée, en retard sinon.
  final settled = await loan(4000, 1, due: LocalDate(2026, 11, 10));
  await repayments.add(
    debtId: settled.id,
    amount: Money(4000, Currency.xof),
    date: today,
  );
  await tapTab(tester, Icons.handshake_outlined);
  await tap(
    tester,
    find.widgetWithText(
      Tab,
      locale.languageCode == 'en' ? 'Owed to me' : 'On me doit',
    ),
  );
  return db;
}

/// Statut affiché sur la ligne de la dette de [minor].
DebtStatus statusOfRow(WidgetTester tester, int minor) => tester
    .widgetList<DebtTile>(find.byType(DebtTile))
    .singleWhere((t) => t.entry.debt.amount.minorUnits == minor)
    .status;

void main() {
  for (final (name, theme) in [
    ('clair', AppTheme.light),
    ('sombre', AppTheme.dark),
  ]) {
    test('pastilles lisibles en thème $name', () {
      for (final status in DebtStatus.values) {
        final color = statusColor(theme, status);
        expect(
          contrast(color, pillBackground(color, theme.colorScheme.surface)),
          greaterThanOrEqualTo(4.5),
          reason: status.name,
        );
      }
    });
  }

  testWidgets('une pastille par statut, compteur des retards', (tester) async {
    await openWithStatuses(tester);

    expect(statusOfRow(tester, 1000), DebtStatus.ongoing);
    expect(statusOfRow(tester, 2000), DebtStatus.partiallyRepaid);
    expect(statusOfRow(tester, 3000), DebtStatus.overdue);
    expect(statusOfRow(tester, 4000), DebtStatus.settled);
    for (final label in ['En cours', 'Partiel', 'En retard', 'Soldée']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('dont 1 en retard'), findsOneWidget);
  });

  testWidgets('dette soldée grisée', (tester) async {
    await openWithStatuses(tester);

    final tile = find.byWidgetPredicate(
      (w) => w is DebtTile && w.entry.debt.amount.minorUnits == 4000,
    );
    final name = tester.widget<Text>(
      find.descendant(of: tile, matching: find.text('Ali')),
    );
    final muted = AppTheme.light.colorScheme.onSurfaceVariant;
    expect(name.style?.color, muted);
  });

  testWidgets('« Tout rembourser » : soldée ; « Annuler » : retour', (
    tester,
  ) async {
    await openWithStatuses(tester);

    await tap(
      tester,
      find.byWidgetPredicate(
        (w) => w is DebtTile && w.entry.debt.amount.minorUnits == 3000,
      ),
    );
    await tap(tester, find.byKey(const Key('addRepayment')));
    await tap(tester, find.byKey(const Key('payAll')));
    await tap(tester, find.text('Enregistrer'));
    // Dans le détail : soldée.
    expect(find.text('Soldée'), findsOneWidget);

    await tap(tester, find.text('Annuler'));
    expect(find.text('En retard'), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    expect(statusOfRow(tester, 3000), DebtStatus.overdue);
    expect(find.text('dont 1 en retard'), findsOneWidget);
  });

  testWidgets('en anglais', (tester) async {
    await openWithStatuses(tester, locale: const Locale('en'));

    for (final label in ['Ongoing', 'Partial', 'Overdue', 'Settled']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('1 overdue'), findsOneWidget);
  });
}
