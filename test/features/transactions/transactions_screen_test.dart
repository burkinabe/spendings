import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/theme.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/data/transaction_list.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/presentation/transactions_screen.dart';

import '../../helpers.dart';

var _next = 0;

/// Insère des dépenses directement en base (rapide, `updatedAt` croissant).
Future<void> insertExpenses(
  AppDatabase db,
  List<(LocalDate, int)> expenses, {
  String? categoryId,
  String? note,
  TransactionType type = TransactionType.expense,
}) => db.batch((batch) {
  batch.insertAll(db.transactions, [
    for (final (date, amount) in expenses)
      TransactionsCompanion.insert(
        id: 'tx-${(_next++).toString().padLeft(33, '0')}',
        updatedAt: testNow.toUtc().add(Duration(seconds: _next)),
        deviceId: 'device',
        type: type,
        amountMinor: amount,
        currency: 'XOF',
        date: date,
        categoryId: categoryId ?? defaultCategoryId('food'),
        note: Value(note),
      ),
  ]);
});

String xof(int signedMinor) {
  final money = Money(signedMinor, Currency.xof);
  return formatSigned(money, 'fr');
}

Future<AppDatabase> openTransactions(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Future<void> Function(AppDatabase db)? seed,
}) async {
  final db = await pumpApp(tester, locale: locale);
  if (seed != null) await seed(db);
  await tapTab(tester, Icons.receipt_long_outlined);
  return db;
}

final today = LocalDate(2026, 11, 28);
final yesterday = LocalDate(2026, 11, 27);
final lastSaturday = LocalDate(2026, 11, 21);

void main() {
  testWidgets('en-têtes de jour, totaux et ordre', (tester) async {
    await openTransactions(
      tester,
      seed: (db) => insertExpenses(db, [
        (lastSaturday, 700),
        (yesterday, 1000),
        (today, 2500),
        (today, 500),
      ]),
    );

    final headers = ["Aujourd'hui", 'Hier', 'samedi 21 novembre'];
    for (final header in headers) {
      expect(find.text(header), findsOneWidget);
    }
    final tops = [for (final h in headers) tester.getTopLeft(find.text(h)).dy];
    expect(tops, orderedEquals([...tops]..sort()));

    expect(find.text(xof(-3000)), findsOneWidget);
    expect(find.text(xof(-1000)), findsNWidgets(2));
    expect(find.text(xof(-700)), findsNWidgets(2));
    expect(find.byType(TransactionTile), findsNWidgets(4));
  });

  testWidgets('couleurs : revenu et total positif en vert, dépense neutre', (
    tester,
  ) async {
    await openTransactions(
      tester,
      seed: (db) async {
        await insertExpenses(
          db,
          [(today, 10000)],
          categoryId: defaultCategoryId('salary'),
          type: TransactionType.income,
        );
        await insertExpenses(db, [(yesterday, 1000)]);
      },
    );
    final green = AppColors.light.income;

    Color? tileColor(String amount) => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(TransactionTile),
            matching: find.text(amount),
          ),
        )
        .style
        ?.color;
    Color? headerColor(String amount) {
      // L'en-tête est le seul texte enrichi (un fragment par devise).
      final header = tester
          .widgetList<Text>(find.text(amount))
          .singleWhere((text) => text.textSpan != null);
      final span = header.textSpan! as TextSpan;
      return (span.children!.single as TextSpan).style?.color;
    }

    expect(xof(10000), startsWith('+'));
    expect(tileColor(xof(10000)), green);
    expect(headerColor(xof(10000)), green);
    expect(tileColor(xof(-1000)), isNot(green));
    expect(headerColor(xof(-1000)), isNull);
  });

  testWidgets('catégorie introuvable et note', (tester) async {
    await openTransactions(
      tester,
      seed: (db) => insertExpenses(
        db,
        [(today, 100)],
        categoryId: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
        note: 'taxi moto',
      ),
    );

    expect(find.text('Catégorie inconnue'), findsOneWidget);
    expect(find.text('taxi moto'), findsOneWidget);
  });

  testWidgets('l\'en-tête du jour reste collé pendant le défilement', (
    tester,
  ) async {
    await openTransactions(
      tester,
      seed: (db) => insertExpenses(db, [
        for (var i = 0; i < 30; i++) (today, 100),
        (yesterday, 100),
      ]),
    );

    final listTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text("Aujourd'hui"), findsOneWidget);
    expect(
      tester.getTopLeft(find.text("Aujourd'hui")).dy,
      greaterThan(listTop),
    );
    expect(
      tester.getTopLeft(find.text("Aujourd'hui")).dy,
      lessThan(listTop + 40),
    );
  });

  testWidgets('la page suivante se charge en approchant du bas', (
    tester,
  ) async {
    await openTransactions(
      tester,
      seed: (db) => insertExpenses(db, [
        for (var i = 0; i < 150; i++) (LocalDate(2026, 11, 1 + i % 28), 100),
      ]),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TransactionsScreen)),
    );
    expect(container.read(transactionListProvider.notifier).limit, 100);
    expect(container.read(transactionListProvider).value!.hasMore, isTrue);

    // Défile jusqu'en bas : la page suivante est demandée en chemin.
    for (var i = 0; i < 40; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
    }

    expect(container.read(transactionListProvider.notifier).limit, 200);
    final list = container.read(transactionListProvider).value!;
    expect(list.hasMore, isFalse);
    expect(list.isLoadingMore, isFalse);
    expect(list.groups.fold<int>(0, (sum, g) => sum + g.items.length), 150);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // La plus ancienne dépense (1er novembre) est atteinte.
    expect(find.text('dimanche 1 novembre'), findsOneWidget);
  });

  testWidgets('en anglais', (tester) async {
    await openTransactions(
      tester,
      locale: const Locale('en'),
      seed: (db) => insertExpenses(db, [
        (today, 100),
        (yesterday, 100),
        (lastSaturday, 100),
      ]),
    );

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Saturday, November 21'), findsOneWidget);
  });
}
