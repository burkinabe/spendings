import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/transactions_screen.dart';

import '../../helpers.dart';

/// Badge « SMS » et provenance dans le détail (D6 de la phase 4.1).
Future<void> seed(AppDatabase db, {String? note}) async {
  final repository = TransactionRepository(db, () => testNow);
  await repository.addTransaction(
    type: TransactionType.expense,
    amount: Money(150, Currency.xof),
    date: LocalDate(2026, 11, 28),
    categoryId: defaultCategoryId(mobileMoneyFeesKey),
    note: note,
    source: TransactionSource.sms,
    externalRef: 'CI241128.1022.A12345',
  );
  await repository.addTransaction(
    type: TransactionType.expense,
    amount: Money(2500, Currency.xof),
    date: LocalDate(2026, 11, 27),
    categoryId: defaultCategoryId('food'),
    note: 'Marché',
  );
}

Future<void> openTransactions(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  String? note,
  Size? size,
}) async {
  if (size != null) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
  }
  final db = await pumpApp(tester, locale: locale);
  await seed(db, note: note);
  await tapTab(tester, Icons.receipt_long_outlined);
}

Finder tileOf(String category) => find.ancestor(
  of: find.text(category),
  matching: find.byType(TransactionTile),
);

void main() {
  testWidgets('badge pour une transaction SMS, pas pour une manuelle', (
    tester,
  ) async {
    await openTransactions(tester);

    expect(find.byKey(const Key('smsBadge')), findsOneWidget);
    expect(
      find.descendant(
        of: tileOf('Frais Mobile Money'),
        matching: find.byKey(const Key('smsBadge')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: tileOf('Alimentation'),
        matching: find.byKey(const Key('smsBadge')),
      ),
      findsNothing,
    );
    expect(find.text('SMS'), findsOneWidget);
  });

  testWidgets('lecteur d\'écran : « Importée d\'un SMS »', (tester) async {
    final handle = tester.ensureSemantics();
    await openTransactions(tester);

    // La ligne fusionne ses libellés : celui du badge en fait partie.
    expect(find.bySemanticsLabel(RegExp("Importée d'un SMS")), findsOneWidget);
    handle.dispose();
  });

  testWidgets('détail : provenance SMS', (tester) async {
    await openTransactions(tester);

    await tester.tap(tileOf('Frais Mobile Money'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('smsOrigin')), findsOneWidget);
    expect(find.text('Importée d\'un SMS'), findsOneWidget);
  });

  testWidgets('détail : rien pour une transaction manuelle', (tester) async {
    await openTransactions(tester);

    await tester.tap(tileOf('Alimentation'));
    await tester.pumpAndSettle();
    expect(appBarTitle('Modifier la dépense'), findsOneWidget);
    expect(find.byKey(const Key('smsOrigin')), findsNothing);
  });

  testWidgets('en anglais', (tester) async {
    await openTransactions(tester, locale: const Locale('en'));

    expect(find.text('Mobile Money fees'), findsOneWidget);
    expect(find.text('SMS'), findsOneWidget);
    await tester.tap(tileOf('Mobile Money fees'));
    await tester.pumpAndSettle();
    expect(find.text('Imported from an SMS'), findsOneWidget);
  });

  // Écran étroit (360 dp) : la police des tests est environ deux fois plus
  // large que Roboto (voir debt_tile_narrow_test.dart).
  for (final locale in ['fr', 'en']) {
    testWidgets('360 dp, $locale, badge et note longue', (tester) async {
      await openTransactions(
        tester,
        locale: Locale(locale),
        size: const Size(360, 1600),
        note:
            'Retrait au guichet du marché central avec frais de service '
            'et commission de l\'agent',
      );

      expect(find.byKey(const Key('smsBadge')), findsOneWidget);
      // Un débordement de mise en page fait échouer le test.
      expect(tester.takeException(), isNull);
    });
  }
}
