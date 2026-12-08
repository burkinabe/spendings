import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/export/data/csv_export_service.dart';
import 'package:spendings/features/export/data/export_repository.dart';
import 'package:spendings/features/export/domain/csv_export.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/search/data/search_repository.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/l10n/app_localizations.dart';

import '../../helpers.dart';

List<String> _lines(CsvFile file) {
  expect(file.bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
  final text = utf8.decode(file.bytes.sublist(3));
  expect(text, endsWith('\r\n'));
  return text.substring(0, text.length - 2).split('\r\n');
}

void main() {
  late AppDatabase db;
  late TransactionRepository transactions;
  late DebtRepository debts;
  late RepaymentRepository repayments;
  late PersonRepository people;
  late CategoryRepository categories;
  late ExportRepository exports;
  final now = DateTime(2026, 12, 12, 10);
  final today = LocalDate(2026, 12, 12);
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() {
    db = memoryDatabase();
    transactions = TransactionRepository(db, () => now);
    debts = DebtRepository(db, () => now);
    repayments = RepaymentRepository(db, () => now);
    people = PersonRepository(db, () => now);
    categories = CategoryRepository(db, () => now);
    exports = ExportRepository(db, SearchRepository(db, debts, people));
  });

  tearDown(() => db.close());

  Future<String> categoryId(String key) async {
    final rows = await (db.select(
      db.categories,
    )..where((t) => t.key.equals(key))).get();
    return rows.single.id;
  }

  Future<Transaction> spend(
    int minor, {
    String? note,
    LocalDate? date,
    Currency currency = Currency.xof,
    String? categoryKey,
    String? categoryIdOverride,
    TransactionType type = TransactionType.expense,
  }) async => transactions.addTransaction(
    type: type,
    amount: Money(minor, currency),
    date: date ?? LocalDate(2026, 12, 1),
    categoryId: categoryIdOverride ?? await categoryId(categoryKey ?? 'food'),
    note: note,
  );

  Future<Debt> lend(
    String name,
    int minor, {
    LocalDate? date,
    LocalDate? due,
    String? note,
    Currency currency = Currency.xof,
    DebtDirection direction = DebtDirection.owedToMe,
  }) async {
    final person = await people.add(name: name);
    return debts.add(
      direction: direction,
      personId: person.id,
      amount: Money(minor, currency),
      date: date ?? LocalDate(2026, 11, 1),
      dueDate: due,
      note: note,
    );
  }

  Future<List<CsvFile>> build([AppLocalizations? l10n]) async =>
      buildCsvFiles(await exports.load(), l10n ?? fr, today);

  test('base vide : aucun fichier', () async {
    expect(await build(), isEmpty);
  });

  group('transactions', () {
    test('colonnes, ordre et valeurs', () async {
      await spend(2500, note: 'Marché', date: LocalDate(2026, 12, 1));
      await spend(
        1250,
        currency: Currency.eur,
        date: LocalDate(2026, 12, 5),
        type: TransactionType.income,
        categoryKey: 'salary',
      );

      final files = await build();

      expect(files, hasLength(1));
      expect(files.single.name, 'spendings-transactions-2026-12-12.csv');
      final lines = _lines(files.single);
      expect(lines.first, 'Date;Type;Montant;Devise;Catégorie;Note;Source');
      expect(lines[1], startsWith('2026-12-05;Revenu;12,50;EUR;'));
      expect(
        lines[2],
        '2026-12-01;Dépense;2500;XOF;Alimentation;Marché;Manuelle',
      );
    });

    test('lignes supprimées exclues, catégorie archivée incluse', () async {
      final kept = await spend(100, note: 'garde');
      final gone = await spend(200, note: 'efface');
      await transactions.delete(gone.id);
      final category = await categories.create(
        name: 'Voyages',
        type: CategoryType.expense,
        icon: 'x',
        color: 1,
      );
      await spend(900, note: 'billet', categoryIdOverride: category.id);
      await categories.archive(category.id);

      final lines = _lines((await build()).single);

      expect(lines, hasLength(3));
      expect(lines.join('\n'), isNot(contains('efface')));
      expect(lines.join('\n'), contains('Voyages;billet'));
      expect(kept.id, isNotEmpty);
    });

    test('note dangereuse : texte, jamais formule', () async {
      await spend(100, note: '=HYPERLINK("http://x";"y")');
      await spend(200, note: '-2+3');

      final text = _lines((await build()).single).join('\n');

      expect(text, contains('"\'=HYPERLINK(""http://x"";""y"")"'));
      expect(text, contains("'-2+3"));
    });

    test('source SMS et anglais', () async {
      await transactions.addTransaction(
        type: TransactionType.expense,
        amount: Money(3000, Currency.xof),
        date: LocalDate(2026, 12, 2),
        categoryId: await categoryId('food'),
        source: TransactionSource.sms,
        externalRef: 'REF1',
      );

      final lines = _lines((await build(en)).single);

      expect(lines.first, 'Date;Type;Amount;Currency;Category;Note;Source');
      expect(lines[1], '2026-12-02;Expense;3000;XOF;Food;;SMS');
    });
  });

  group('dettes et remboursements', () {
    test('colonnes, reste et statut du jour', () async {
      final debt = await lend(
        'Awa',
        7000,
        due: LocalDate(2026, 12, 20),
        note: 'Tontine',
      );
      await repayments.add(
        debtId: debt.id,
        amount: Money(2000, Currency.xof),
        date: LocalDate(2026, 12, 3),
        note: 'Acompte',
      );

      final files = await build();

      expect(files.map((f) => f.name), [
        'spendings-dettes-2026-12-12.csv',
        'spendings-remboursements-2026-12-12.csv',
      ]);
      final debts = _lines(files[0]);
      expect(
        debts.first,
        'Sens;Personne;Montant initial;Remboursé;Reste;Devise;Date;Échéance;'
        'Statut;Note',
      );
      expect(
        debts[1],
        'On me doit;Awa;7000;2000;5000;XOF;2026-11-01;2026-12-20;Partiel;Tontine',
      );
      final repaid = _lines(files[1]);
      expect(
        repaid.first,
        'Date;Personne;Sens;Montant;Devise;Note;Date de la dette',
      );
      expect(
        repaid[1],
        '2026-12-03;Awa;On me doit;2000;XOF;Acompte;2026-11-01',
      );
    });

    test('statuts : en retard, soldée, en cours', () async {
      await lend('A', 1000, due: LocalDate(2026, 12, 1));
      final settled = await lend('B', 1000);
      await repayments.add(
        debtId: settled.id,
        amount: Money(1000, Currency.xof),
        date: LocalDate(2026, 12, 2),
      );
      await lend('C', 1000, direction: DebtDirection.iOwe);

      final text = _lines((await build()).first).join('\n');

      expect(
        text,
        contains('A;1000;0;1000;XOF;2026-11-01;2026-12-01;En retard'),
      );
      expect(text, contains('B;1000;1000;0;XOF;2026-11-01;;Soldée'));
      expect(text, contains('Je dois;C;1000;0;1000;XOF;2026-11-01;;En cours'));
    });

    test('trop-perçu : reste à 0, jamais négatif', () async {
      final debt = await lend('Awa', 1000);
      final repayment = await repayments.add(
        debtId: debt.id,
        amount: Money(1000, Currency.xof),
        date: LocalDate(2026, 12, 2),
      );
      // Un trop-perçu ne se saisit pas, mais une fusion de synchro peut
      // l'amener : on l'écrit directement.
      await (db.update(db.repayments)..where((t) => t.id.equals(repayment.id)))
          .write(const RepaymentsCompanion(amountMinor: Value(1500)));
      final line = _lines((await build()).first)[1];
      expect(line, contains(';1000;1500;0;XOF;'));
    });

    test('décimales : virgule', () async {
      await lend('Awa', 1250, currency: Currency.eur);
      expect(
        _lines((await build()).first)[1],
        contains(';12,50;0,00;12,50;EUR;'),
      );
    });

    test('lignes supprimées exclues, personne absente vide', () async {
      final gone = await lend('Zoe', 500);
      await repayments.add(
        debtId: gone.id,
        amount: Money(100, Currency.xof),
        date: LocalDate(2026, 12, 2),
      );
      await debts.delete(gone.id);
      final orphan = await lend('Moussa', 800);
      await people.delete(orphan.personId);

      final files = await build();

      expect(files, hasLength(1));
      final lines = _lines(files.single);
      expect(lines, hasLength(2));
      expect(lines.join(), isNot(contains('Zoe')));
      expect(lines[1], startsWith('On me doit;;800;'));
    });

    test('anglais', () async {
      final debt = await lend('Awa', 1000, due: LocalDate(2026, 12, 20));
      await repayments.add(
        debtId: debt.id,
        amount: Money(100, Currency.xof),
        date: LocalDate(2026, 12, 3),
      );

      final files = await build(en);

      expect(files.map((f) => f.name), [
        'spendings-debts-2026-12-12.csv',
        'spendings-repayments-2026-12-12.csv',
      ]);
      expect(_lines(files[0])[1], contains('Owed to me;Awa;1000;100;900;XOF'));
      expect(_lines(files[0])[1], contains(';Partial;'));
    });

    test('tri : date décroissante', () async {
      await lend('Vieux', 100, date: LocalDate(2026, 10, 1));
      await lend('Récent', 100, date: LocalDate(2026, 11, 20));
      final lines = _lines((await build()).first);
      expect(lines[1], contains('Récent'));
      expect(lines[2], contains('Vieux'));
    });
  });

  group('CsvExportService', () {
    late Directory dir;
    late CsvExportService service;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('spendings_export_test');
      service = CsvExportService(
        repository: exports,
        directory: () async => dir,
        now: () => now,
      );
    });

    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('base vide : aucun fichier écrit', () async {
      expect(await service.prepare(fr), isEmpty);
      expect(dir.listSync(), isEmpty);
    });

    test('écrit les fichiers, puis les supprime', () async {
      await spend(100, note: 'x');
      await lend('Awa', 1000);

      final files = await service.prepare(fr);

      expect(files.map((f) => f.uri.pathSegments.last), [
        'spendings-transactions-2026-12-12.csv',
        'spendings-dettes-2026-12-12.csv',
      ]);
      expect(files.every((f) => f.existsSync()), isTrue);
      expect(files.first.readAsBytesSync().sublist(0, 3), [0xEF, 0xBB, 0xBF]);

      await service.delete(files);
      expect(dir.listSync(), isEmpty);
    });

    test('nettoyage au lancement : seulement les fichiers d\'export', () async {
      File('${dir.path}/spendings-transactions-2026-01-01.csv')
          .writeAsStringSync('vieux');
      File('${dir.path}/autre.txt').writeAsStringSync('à garder');

      await service.cleanUp();

      expect(dir.listSync().map((e) => e.uri.pathSegments.last), ['autre.txt']);
    });

    test('dossier absent : créé, nettoyage sans erreur', () async {
      final missing = Directory('${dir.path}/sous/dossier');
      final other = CsvExportService(
        repository: exports,
        directory: () async => missing,
        now: () => now,
      );
      await other.cleanUp();
      await spend(100);
      final files = await other.prepare(fr);
      expect(files, hasLength(1));
      expect(missing.existsSync(), isTrue);
    });
  });
}
