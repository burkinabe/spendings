import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/export/data/file_sharer.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

import '../../helpers.dart';
import 'fake_file_sharer.dart';

Future<void> _seed(AppDatabase db) async {
  final food = await (db.select(
    db.categories,
  )..where((t) => t.key.equals('food'))).get();
  await TransactionRepository(db, () => testNow).addTransaction(
    type: TransactionType.expense,
    amount: Money(2500, Currency.xof),
    date: LocalDate(2026, 11, 20),
    categoryId: food.single.id,
    note: '=2+2',
  );
  final awa = await PersonRepository(db, () => testNow).add(name: 'Awa');
  await DebtRepository(db, () => testNow).add(
    direction: DebtDirection.owedToMe,
    personId: awa.id,
    amount: Money(7000, Currency.xof),
    date: LocalDate(2026, 11, 10),
  );
}

Future<void> _openSettings(
  WidgetTester tester, {
  String tab = 'Réglages',
}) async {
  await tester.tap(find.text(tab).last);
  await tester.pumpAndSettle();
}

/// Laisse l'export se terminer : les fichiers sont de vraies entrées-sorties
/// (temps réel), la base et l'interface suivent l'horloge simulée.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
}

Finder get _tile => find.byKey(const Key('csvExportTile'));

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('spendings_tile_test'));

  tearDown(() {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows peut garder un instant le dossier ouvert.
    }
  });

  testWidgets('la tuile est dans les Réglages', (tester) async {
    await pumpApp(tester, exportDirectory: dir);
    await _openSettings(tester);

    expect(_tile, findsOneWidget);
    expect(find.text('Exporter en CSV'), findsOneWidget);
    expect(find.textContaining('à ouvrir dans un tableur'), findsOneWidget);
  });

  testWidgets('un toucher partage les fichiers', (tester) async {
    final sharer = FakeFileSharer();
    await pumpApp(
      tester,
      fileSharer: sharer,
      exportDirectory: dir,
      seed: _seed,
    );
    await _openSettings(tester);

    await tester.tap(_tile);
    await _settle(tester);

    expect(sharer.sharedNames, hasLength(1));
    expect(sharer.sharedNames.single, [
      'spendings-transactions-2026-11-28.csv',
      'spendings-dettes-2026-11-28.csv',
    ]);
    expect(sharer.sharedContents.single.first, contains("'=2+2"));
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('destination choisie : fichiers conservés, nettoyés au prochain '
      'export', (tester) async {
    final sharer = FakeFileSharer();
    await pumpApp(
      tester,
      fileSharer: sharer,
      exportDirectory: dir,
      seed: _seed,
    );
    await _openSettings(tester);

    await tester.tap(_tile);
    await _settle(tester);
    expect(dir.listSync(), hasLength(2));

    File('${dir.path}/spendings-ancien-2026-01-01.csv').writeAsStringSync('x');
    await tester.tap(_tile);
    await _settle(tester);

    expect(
      dir.listSync().map((e) => e.uri.pathSegments.last).toList()..sort(),
      [
        'spendings-dettes-2026-11-28.csv',
        'spendings-transactions-2026-11-28.csv',
      ],
    );
  });

  testWidgets('feuille fermée sans destination : fichiers supprimés', (
    tester,
  ) async {
    final sharer = FakeFileSharer(outcome: ShareOutcome.dismissed);
    await pumpApp(
      tester,
      fileSharer: sharer,
      exportDirectory: dir,
      seed: _seed,
    );
    await _openSettings(tester);

    await tester.tap(_tile);
    await _settle(tester);

    expect(sharer.sharedNames, hasLength(1));
    expect(dir.listSync(), isEmpty);
  });

  testWidgets('base vide : message et aucun partage', (tester) async {
    final sharer = FakeFileSharer();
    await pumpApp(tester, fileSharer: sharer, exportDirectory: dir);
    await _openSettings(tester);

    await tester.tap(_tile);
    await _settle(tester);

    expect(find.text('Rien à exporter pour le moment.'), findsOneWidget);
    expect(sharer.sharedNames, isEmpty);
    expect(dir.listSync(), isEmpty);
  });

  testWidgets('erreur de partage : message générique, fichiers supprimés', (
    tester,
  ) async {
    final sharer = FakeFileSharer(error: StateError('secret 12345'));
    await pumpApp(
      tester,
      fileSharer: sharer,
      exportDirectory: dir,
      seed: _seed,
    );
    await _openSettings(tester);

    await tester.tap(_tile);
    await _settle(tester);

    expect(find.text("L'export a échoué. Réessayez."), findsOneWidget);
    expect(find.textContaining('12345'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(dir.listSync(), isEmpty);
  });

  testWidgets('partage indisponible : message et fichiers supprimés', (
    tester,
  ) async {
    final sharer = FakeFileSharer(outcome: ShareOutcome.unavailable);
    await pumpApp(
      tester,
      fileSharer: sharer,
      exportDirectory: dir,
      seed: _seed,
    );
    await _openSettings(tester);

    await tester.tap(_tile);
    await _settle(tester);

    expect(find.text("L'export a échoué. Réessayez."), findsOneWidget);
    expect(dir.listSync(), isEmpty);
  });

  testWidgets('textes et fichiers en anglais', (tester) async {
    final sharer = FakeFileSharer();
    await pumpApp(
      tester,
      locale: const Locale('en'),
      fileSharer: sharer,
      exportDirectory: dir,
      seed: _seed,
    );
    await _openSettings(tester, tab: 'Settings');
    expect(find.text('Export as CSV'), findsOneWidget);

    await tester.tap(_tile);
    await _settle(tester);

    expect(sharer.sharedNames.single, [
      'spendings-transactions-2026-11-28.csv',
      'spendings-debts-2026-11-28.csv',
    ]);
  });
}
