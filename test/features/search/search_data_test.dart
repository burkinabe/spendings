import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/search/data/search_repository.dart';
import 'package:spendings/features/search/domain/search_results.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/l10n/app_localizations.dart';

import '../../helpers.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository transactions;
  late DebtRepository debts;
  late RepaymentRepository repayments;
  late PersonRepository people;
  late CategoryRepository categories;
  late SearchRepository search;
  final now = DateTime.utc(2026, 12, 10, 10);
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() {
    db = memoryDatabase();
    transactions = TransactionRepository(db, () => now);
    debts = DebtRepository(db, () => now);
    repayments = RepaymentRepository(db, () => now);
    people = PersonRepository(db, () => now);
    categories = CategoryRepository(db, () => now);
    search = SearchRepository(db, debts, people);
  });

  tearDown(() => db.close());

  Future<Category> defaultCategory(String key) async {
    final rows = await (db.select(
      db.categories,
    )..where((t) => t.key.equals(key))).get();
    return CategoryRepository.toDomain(rows.single);
  }

  Future<Transaction> spend(
    int minor, {
    String? note,
    String? categoryKey,
    String? categoryId,
    LocalDate? date,
    Currency currency = Currency.xof,
  }) async => transactions.addTransaction(
    type: TransactionType.expense,
    amount: Money(minor, currency),
    date: date ?? LocalDate(2026, 12, 1),
    categoryId: categoryId ?? (await defaultCategory(categoryKey ?? 'food')).id,
    note: note,
  );

  Future<Debt> lend(
    String personId,
    int minor, {
    String? note,
    LocalDate? date,
    Currency currency = Currency.xof,
  }) => debts.add(
    direction: DebtDirection.owedToMe,
    personId: personId,
    amount: Money(minor, currency),
    date: date ?? LocalDate(2026, 12, 1),
    note: note,
  );

  SearchResults run(
    SearchData data,
    String query, {
    AppLocalizations? l10n,
    int limit = searchGroupLimit,
  }) => searchIn(
    data,
    query,
    categoryName: (c) => c.displayName(l10n ?? fr),
    limit: limit,
  );

  group('chargement', () {
    test('lignes supprimées ignorées', () async {
      final kept = await spend(100, note: 'garde');
      final gone = await spend(200, note: 'efface');
      await transactions.delete(gone.id);
      final alive = await people.add(name: 'Awa');
      final dead = await people.add(name: 'Moussa');
      await people.delete(dead.id);
      final debt = await lend(alive.id, 5000);
      final goneDebt = await lend(alive.id, 7000);
      await debts.delete(goneDebt.id);
      final repayment = await repayments.add(
        debtId: debt.id,
        amount: Money(100, Currency.xof),
        date: LocalDate(2026, 12, 2),
        note: 'supprime',
      );
      await (db.update(db.repayments)..where((t) => t.id.equals(repayment.id)))
          .write(RepaymentsCompanion(deletedAt: Value(now)));

      final data = await search.load();

      expect(data.transactions.map((e) => e.transaction.id), [kept.id]);
      expect(data.people.map((p) => p.name), ['Awa']);
      expect(data.debts.map((e) => e.debt.id), [debt.id]);
      expect(data.repayments, isEmpty);
    });

    test('transaction d\'une catégorie archivée chargée', () async {
      final category = await categories.create(
        name: 'Voyages',
        type: CategoryType.expense,
        icon: 'x',
        color: 1,
      );
      await spend(900, categoryId: category.id);
      await categories.archive(category.id);

      final data = await search.load();

      final results = run(data, 'voyages');
      expect(results.transactions.total, 1);
    });

    test(
      'ordre : transactions et dettes récentes d\'abord, personnes par nom',
      () async {
        await spend(1, note: 'a', date: LocalDate(2026, 11, 1));
        await spend(2, note: 'b', date: LocalDate(2026, 12, 5));
        final zoe = await people.add(name: 'Zoé');
        final ali = await people.add(name: 'Ali');
        await lend(zoe.id, 10, date: LocalDate(2026, 11, 1));
        await lend(ali.id, 20, date: LocalDate(2026, 12, 5));

        final data = await search.load();

        expect(data.transactions.map((e) => e.transaction.note), ['b', 'a']);
        expect(data.debts.map((e) => e.debt.amount.minorUnits), [20, 10]);
        expect(data.people.map((p) => p.name), ['Ali', 'Zoé']);
      },
    );

    test('ne modifie rien', () async {
      await spend(100, note: 'x');
      final before = await db.select(db.transactions).get();

      await search.load();

      expect(await db.select(db.transactions).get(), before);
    });
  });

  group('recherche : transactions', () {
    test('par un mot de la note, sans accent ni casse', () async {
      await spend(100, note: 'Café du matin');
      await spend(200, note: 'Taxi');
      final data = await search.load();

      final results = run(data, 'CAFE');

      expect(
        results.transactions.shown.single.transaction.note,
        'Café du matin',
      );
      expect(results.debts.isEmpty && results.people.isEmpty, isTrue);
    });

    test('par la catégorie par défaut, traduite (FR et EN)', () async {
      await spend(100, categoryKey: 'food');
      await spend(200, categoryKey: 'transport');
      final data = await search.load();

      expect(run(data, 'alimentation').transactions.total, 1);
      expect(run(data, 'food', l10n: en).transactions.total, 1);
      expect(run(data, 'alimentation', l10n: en).transactions.total, 0);
    });

    test('par le montant et la devise', () async {
      await spend(5000, note: 'a');
      await spend(1250, note: 'b', currency: Currency.eur);
      final data = await search.load();

      expect(run(data, '5000').transactions.shown.single.transaction.note, 'a');
      expect(
        run(data, '12,50').transactions.shown.single.transaction.note,
        'b',
      );
      expect(run(data, 'eur').transactions.shown.single.transaction.note, 'b');
    });

    test('plusieurs mots : note et catégorie combinées', () async {
      await spend(100, note: 'pain', categoryKey: 'food');
      await spend(100, note: 'pain', categoryKey: 'transport');
      final data = await search.load();

      expect(run(data, 'pain alimentation').transactions.total, 1);
    });
  });

  group('recherche : dettes et personnes', () {
    test('dette trouvée par la personne, la note et le montant', () async {
      final awa = await people.add(name: 'Awa');
      final moussa = await people.add(name: 'Moussa');
      await lend(awa.id, 5000, note: 'loyer');
      await lend(moussa.id, 9000);
      final data = await search.load();

      expect(run(data, 'awa').debts.total, 1);
      expect(run(data, 'loyer').debts.total, 1);
      expect(run(data, '9000').debts.total, 1);
      expect(run(data, 'awa 9000').debts.total, 0);
    });

    test(
      'dette trouvée par la note ou le montant d\'un remboursement',
      () async {
        final awa = await people.add(name: 'Awa');
        final debt = await lend(awa.id, 10000);
        await lend(awa.id, 20000);
        await repayments.add(
          debtId: debt.id,
          amount: Money(1500, Currency.xof),
          date: LocalDate(2026, 12, 2),
          note: 'virement orange',
        );
        final data = await search.load();

        final byNote = run(data, 'orange').debts;
        expect(byNote.shown.single.debt.id, debt.id);
        expect(run(data, '1500').debts.shown.single.debt.id, debt.id);
      },
    );

    test('personne trouvée par nom et téléphone, avec son solde', () async {
      final awa = await people.add(name: 'Awa Traoré', phone: '+226 70 12 34');
      await people.add(name: 'Moussa');
      await lend(awa.id, 4000);
      final data = await search.load();

      final byName = run(data, 'traore').people;
      expect(byName.shown.single.person.id, awa.id);
      expect(byName.shown.single.balance, [Money(4000, Currency.xof)]);
      expect(run(data, '70 12').people.shown.single.person.id, awa.id);
      expect(run(data, 'zzz').people.isEmpty, isTrue);
    });

    test('personne sans dette : solde vide', () async {
      await people.add(name: 'Awa');
      final data = await search.load();

      expect(run(data, 'awa').people.shown.single.balance, isEmpty);
    });
  });

  group('plafond et états', () {
    test('50 lignes au plus, total exact, ordre conservé', () async {
      for (var i = 0; i < 60; i++) {
        await spend(
          100 + i,
          note: 'repas $i',
          date: LocalDate(2026, 11, 1 + i % 28),
        );
      }
      final data = await search.load();

      final group = run(data, 'repas').transactions;

      expect(group.total, 60);
      expect(group.shown, hasLength(searchGroupLimit));
      expect(group.truncated, isTrue);
      final dates = group.shown.map((e) => e.transaction.date).toList();
      expect([...dates]..sort((a, b) => b.compareTo(a)), dates);
    });

    test('plafond personnalisé', () async {
      for (var i = 0; i < 5; i++) {
        await spend(100 + i, note: 'repas');
      }
      final data = await search.load();

      final group = run(data, 'repas', limit: 2).transactions;

      expect((group.total, group.shown.length, group.truncated), (5, 2, true));
    });

    test('requête vide ou sans correspondance : aucun résultat', () async {
      await spend(100, note: 'x');
      final data = await search.load();

      expect(run(data, '').isEmpty, isTrue);
      expect(run(data, '   ').isEmpty, isTrue);
      expect(run(data, 'introuvable').isEmpty, isTrue);
    });

    test('base vide', () async {
      final data = await search.load();

      expect(run(data, 'a').isEmpty, isTrue);
    });
  });

  group('requête en mémoire', () {
    test('vide au départ, remise à vide à la fermeture', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final subscription = container.listen(searchQueryProvider, (_, _) {});
      expect(subscription.read(), '');
      container.read(searchQueryProvider.notifier).set('secret');
      expect(subscription.read(), 'secret');

      subscription.close();
      await container.pump();
      expect(container.read(searchQueryProvider), '');
    });

    test('la requête n\'est écrite nulle part', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(searchQueryProvider, (_, _) {});
      container.read(searchQueryProvider.notifier).set('motsecret');

      final tables = [
        await db.select(db.appMeta).get(),
        await db.select(db.transactions).get(),
      ];

      expect(tables.toString(), isNot(contains('motsecret')));
    });
  });
}
