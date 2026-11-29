import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/transactions_screen.dart';

import '../../helpers.dart';

const _amountField = Key('amountField');

String fr(int signedMinor, Currency currency) =>
    formatSigned(Money(signedMinor, currency), 'fr');

/// L'onglet Transactions, avec la devise par défaut [currency].
Future<AppDatabase> openList(
  WidgetTester tester, {
  Currency? currency,
  Future<void> Function(AppDatabase db)? seed,
}) async {
  final db = await pumpApp(tester);
  if (currency != null) {
    await SettingsRepository(db).setDefaultCurrency(currency);
  }
  if (seed != null) await seed(db);
  await tapTab(tester, Icons.receipt_long_outlined);
  return db;
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openForm(WidgetTester tester) =>
    tap(tester, find.byTooltip('Ajouter une transaction'));

/// Saisit [amount] en Alimentation et enregistre.
Future<void> enterExpense(WidgetTester tester, String amount) async {
  await tester.enterText(find.byKey(_amountField), amount);
  await tap(tester, find.text('Alimentation'));
  await tap(tester, find.text('Enregistrer'));
}

String currencyButtonText(WidgetTester tester) =>
    (tester.widget<TextButton>(find.byKey(const Key('currencyButton'))).child
            as Text)
        .data!;

Future<List<TransactionRow>> rows(AppDatabase db) =>
    db.select(db.transactions).get();

Future<void> pickCurrency(WidgetTester tester, String code) async {
  await tap(tester, find.byKey(const Key('currencyButton')));
  final tile = find.byKey(Key('currency:$code'));
  await tester.scrollUntilVisible(
    tile,
    100,
    scrollable: find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(Scrollable),
    ),
  );
  await tap(tester, tile);
}

void main() {
  testWidgets('sans réglage : saisie en CFA, 12,50 refusé', (tester) async {
    final db = await openList(tester);
    await openForm(tester);

    expect(currencyButtonText(tester), 'CFA');
    await enterExpense(tester, '12,50');

    expect(find.byKey(_amountField), findsOneWidget);
    expect(await rows(db), isEmpty);
  });

  testWidgets('réglage EUR : 12,50 enregistré en centimes', (tester) async {
    final db = await openList(tester, currency: Currency.eur);
    await openForm(tester);

    expect(currencyButtonText(tester), '€');
    await enterExpense(tester, '12,50');

    final saved = (await rows(db)).single;
    expect(saved.amountMinor, 1250);
    expect(saved.currency, 'EUR');
    expect(find.text(fr(-1250, Currency.eur)), findsWidgets);
  });

  testWidgets('choix ponctuel : USD pour cette transaction, réglage inchangé', (
    tester,
  ) async {
    final db = await openList(tester, currency: Currency.eur);
    await openForm(tester);

    await pickCurrency(tester, 'USD');
    expect(currencyButtonText(tester), r'$');
    await enterExpense(tester, '3.20');

    final saved = (await rows(db)).single;
    expect(saved.currency, 'USD');
    expect(saved.amountMinor, 320);
    expect(await db.readMeta('default_currency'), 'EUR');

    // La saisie suivante repart de la devise par défaut.
    await openForm(tester);
    expect(currencyButtonText(tester), '€');
  });

  testWidgets('modifier une transaction XOF sous réglage EUR : reste en XOF', (
    tester,
  ) async {
    final db = await openList(
      tester,
      currency: Currency.eur,
      seed: (db) => TransactionRepository(db, () => testNow).addTransaction(
        type: TransactionType.expense,
        amount: Money(1500, Currency.xof),
        date: LocalDate(2026, 11, 28),
        categoryId: defaultCategoryId('food'),
      ),
    );

    await tap(tester, find.widgetWithText(ListTile, fr(-1500, Currency.xof)));
    expect(currencyButtonText(tester), 'CFA');
    await tester.enterText(find.byKey(_amountField), '2 000');
    await tap(tester, find.text('Enregistrer'));

    final saved = (await rows(db)).single;
    expect(saved.currency, 'XOF');
    expect(saved.amountMinor, 2000);
  });

  testWidgets('XOF et EUR : chacun dans sa devise, totaux séparés', (
    tester,
  ) async {
    await openList(
      tester,
      seed: (db) async {
        final repository = TransactionRepository(db, () => testNow);
        for (final amount in [
          Money(1500, Currency.xof),
          Money(1250, Currency.eur),
        ]) {
          await repository.addTransaction(
            type: TransactionType.expense,
            amount: amount,
            date: LocalDate(2026, 11, 28),
            categoryId: defaultCategoryId('food'),
          );
        }
      },
    );

    // Une ligne par devise, et un total de jour par devise, jamais additionnés.
    expect(find.text(fr(-1500, Currency.xof)), findsOneWidget);
    expect(find.text(fr(-1250, Currency.eur)), findsOneWidget);
    final header = find.byWidgetPredicate(
      (widget) =>
          widget is RichText &&
          widget.text.toPlainText().contains(fr(-1500, Currency.xof)) &&
          widget.text.toPlainText().contains(fr(-1250, Currency.eur)) &&
          widget.text.toPlainText().contains(' · '),
    );
    expect(header, findsOneWidget);
  });
}
