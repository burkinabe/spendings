import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';
import 'package:spendings/features/transactions/domain/transaction_filter.dart';
import 'package:spendings/features/transactions/domain/transaction_summary.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository repository;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 11, 28, 10);
    repository = TransactionRepository(db, () => now);
  });

  tearDown(() => db.close());

  final food = defaultCategoryId('food');
  final transport = defaultCategoryId('transport');

  Future<Transaction> add(int amount, LocalDate date, {String? note}) =>
      repository.addTransaction(
        type: TransactionType.expense,
        amount: Money(amount, Currency.xof),
        date: date,
        categoryId: food,
        note: note,
      );

  test('enregistre tous les champs d\'une dépense manuelle', () async {
    final created = await repository.addTransaction(
      type: TransactionType.expense,
      amount: Money(2500, Currency.xof),
      date: LocalDate(2026, 11, 27),
      categoryId: transport,
      note: '  taxi  ',
    );

    final row = await db.select(db.transactions).getSingle();
    expect(row.id, created.id);
    expect(row.id, hasLength(36));
    expect(row.type, TransactionType.expense);
    expect(row.amountMinor, 2500);
    expect(row.currency, 'XOF');
    expect(row.date, LocalDate(2026, 11, 27));
    expect(row.categoryId, transport);
    expect(row.note, 'taxi');
    expect(row.source, TransactionSource.manual);
    expect(row.externalRef, isNull);
    expect(row.updatedAt, now);
    expect(row.deviceId, await db.deviceId());
    expect(row.deletedAt, isNull);

    final stored = await db
        .customSelect('SELECT date FROM transactions')
        .getSingle();
    expect(stored.read<String>('date'), '2026-11-27');
  });

  test('enregistre un revenu, positif dans la liste et le total', () async {
    await add(1500, LocalDate(2026, 11, 28));
    final income = await repository.addTransaction(
      type: TransactionType.income,
      amount: Money(250000, Currency.xof),
      date: LocalDate(2026, 11, 28),
      categoryId: defaultCategoryId('salary'),
    );

    final row = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals(income.id))).getSingle();
    expect(row.type, TransactionType.income);
    expect(row.amountMinor, 250000);

    final page = await repository.watchPage(limit: 10).first;
    expect(
      page.map((item) => item.transaction.type),
      contains(TransactionType.income),
    );
    final totals = await repository
        .watchDailyTotals(from: LocalDate(2026, 11, 28))
        .first;
    expect(totals[LocalDate(2026, 11, 28)], [Money(248500, Currency.xof)]);
  });

  test('une note vide est enregistrée comme absente', () async {
    await add(100, LocalDate(2026, 11, 28), note: '   ');
    expect((await db.select(db.transactions).getSingle()).note, isNull);
  });

  test('la base refuse un montant nul', () async {
    await expectLater(
      db.customStatement(
        'INSERT INTO transactions (id, updated_at, device_id, type, '
        'amount_minor, currency, date, category_id) VALUES '
        "('${'0' * 36}', '2026-11-28T00:00:00Z', 'd', 'expense', 0, "
        "'XOF', '2026-11-28', '$food')",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('trie par jour puis par dernière modification', () async {
    final older = await add(1, LocalDate(2026, 11, 20));
    final morning = await add(2, LocalDate(2026, 11, 28));
    now = now.add(const Duration(minutes: 5));
    final later = await add(3, LocalDate(2026, 11, 28));

    final recent = await repository.watchPage(limit: 50).first;
    expect(recent.map((r) => r.transaction.id), [
      later.id,
      morning.id,
      older.id,
    ]);
    expect(recent.first.category?.key, 'food');
  });

  test('exclut les transactions supprimées', () async {
    final kept = await add(1, LocalDate(2026, 11, 28));
    final deleted = await add(2, LocalDate(2026, 11, 28));
    await (db.update(db.transactions)..where((t) => t.id.equals(deleted.id)))
        .write(TransactionsCompanion(deletedAt: Value(DateTime.utc(2026))));

    final recent = await repository.watchPage(limit: 50).first;
    expect(recent.map((r) => r.transaction.id), [kept.id]);
  });

  test('garde la catégorie d\'une transaction si elle est supprimée', () async {
    await add(1, LocalDate(2026, 11, 28));
    await (db.update(db.categories)..where((t) => t.id.equals(food))).write(
      CategoriesCompanion(deletedAt: Value(DateTime.utc(2026))),
    );

    final recent = await repository.watchPage(limit: 50).first;
    expect(recent.single.category?.key, 'food');
  });

  test('le flux réémet après un ajout', () async {
    final expectation = expectLater(
      repository.watchPage(limit: 50).map((list) => list.length),
      emitsInOrder([0, 1]),
    );
    await pumpEventQueue();
    await add(500, LocalDate(2026, 11, 28));
    await expectation;
  });

  /// Insère directement une ligne (revenu, devise, `updatedAt` imposés).
  Future<void> insertRow(
    String id,
    LocalDate date,
    int amount, {
    TransactionType type = TransactionType.expense,
    String currency = 'XOF',
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? categoryId,
  }) => db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          id: id.padRight(36, '0'),
          updatedAt: updatedAt ?? now,
          deletedAt: Value(deletedAt),
          deviceId: 'device',
          type: type,
          amountMinor: amount,
          currency: currency,
          date: date,
          categoryId: categoryId ?? food,
        ),
      );

  group('pagination', () {
    test(
      'ordre total : même jour et même updatedAt départagés par id',
      () async {
        final day = LocalDate(2026, 11, 28);
        for (final id in ['b', 'a', 'c']) {
          await insertRow(id, day, 1);
        }
        final page = await repository.watchPage(limit: 10).first;
        expect(page.map((r) => r.transaction.id[0]), ['c', 'b', 'a']);
      },
    );

    test('pages successives sans doublon ni trou', () async {
      for (var i = 0; i < 25; i++) {
        await insertRow(
          'id$i'.padLeft(4, '0'),
          LocalDate(2026, 11, 1 + i % 5),
          1,
          updatedAt: now.add(Duration(minutes: i % 3)),
        );
      }
      final all = await repository.watchPage(limit: 100).first;
      final first10 = await repository.watchPage(limit: 10).first;
      final first20 = await repository.watchPage(limit: 20).first;

      expect(all, hasLength(25));
      expect(first10, hasLength(10));
      String ids(List<TransactionWithCategory> list) =>
          list.map((r) => r.transaction.id).join(',');
      expect(ids(first20).startsWith(ids(first10)), isTrue);
      expect(ids(all).startsWith(ids(first20)), isTrue);
    });
  });

  group('totaux du jour', () {
    final d28 = LocalDate(2026, 11, 28);
    final d27 = LocalDate(2026, 11, 27);
    final d20 = LocalDate(2026, 11, 20);

    test('nets, signés, par devise, à partir du jour demandé', () async {
      await insertRow('e1', d28, 500);
      await insertRow('e2', d28, 2000);
      await insertRow('i1', d28, 10000, type: TransactionType.income);
      await insertRow('eur', d28, 150, currency: 'EUR');
      await insertRow('del', d28, 999, deletedAt: DateTime.utc(2026));
      await insertRow('old', d27, 300);
      await insertRow('tooOld', d20, 700);

      final totals = await repository.watchDailyTotals(from: d27).first;
      expect(totals.keys, [d28, d27]);
      expect(totals[d28], [
        Money(-150, Currency.eur),
        Money(7500, Currency.xof),
      ]);
      expect(totals[d27], [Money(-300, Currency.xof)]);
    });

    test('exacts même quand la page coupe la journée', () async {
      for (var i = 0; i < 5; i++) {
        await insertRow('x$i', d28, 100);
      }
      final page = await repository.watchPage(limit: 2).first;
      final totals = await repository
          .watchDailyTotals(from: page.last.transaction.date)
          .first;
      expect(page, hasLength(2));
      expect(totals[d28], [Money(-500, Currency.xof)]);
    });

    test('le flux réémet après un ajout', () async {
      final expectation = expectLater(
        repository.watchDailyTotals(from: d28).map((t) => t[d28]),
        emitsInOrder([
          null,
          [Money(-500, Currency.xof)],
        ]),
      );
      await pumpEventQueue();
      await add(500, d28);
      await expectation;
    });
  });

  group('modifier, supprimer, restaurer', () {
    final day = LocalDate(2026, 11, 28);

    Future<TransactionRow> rowOf(String id) =>
        (db.select(db.transactions)..where((t) => t.id.equals(id))).getSingle();

    test('findById renvoie la transaction active, sinon null', () async {
      final created = await add(1500, day, note: 'pain');
      expect((await repository.findById(created.id))?.note, 'pain');
      expect(await repository.findById('inconnu'), isNull);
      await repository.delete(created.id);
      expect(await repository.findById(created.id), isNull);
    });

    test('modifie tous les champs et avance updatedAt', () async {
      final created = await add(1500, day);
      now = now.add(const Duration(minutes: 5));

      final ok = await repository.updateTransaction(
        id: created.id,
        type: TransactionType.income,
        amount: Money(9000, Currency.xof),
        date: LocalDate(2026, 11, 20),
        categoryId: defaultCategoryId('salary'),
        note: '  avance  ',
      );

      expect(ok, isTrue);
      final row = await rowOf(created.id);
      expect(row.type, TransactionType.income);
      expect(row.amountMinor, 9000);
      expect(row.date, LocalDate(2026, 11, 20));
      expect(row.categoryId, defaultCategoryId('salary'));
      expect(row.note, 'avance');
      expect(row.updatedAt, now);
      expect(row.deletedAt, isNull);
    });

    test("updatedAt avance même si l'horloge n'a pas bougé", () async {
      final created = await add(1500, day);
      final before = (await rowOf(created.id)).updatedAt;
      await repository.delete(created.id);
      final deleted = (await rowOf(created.id)).updatedAt;
      await repository.restore(created.id);
      final restored = (await rowOf(created.id)).updatedAt;

      expect(deleted.isAfter(before), isTrue);
      expect(restored.isAfter(deleted), isTrue);
    });

    test('suppression logique : la ligne reste en base', () async {
      final created = await add(1500, day);
      now = now.add(const Duration(minutes: 1));

      expect(await repository.delete(created.id), isTrue);

      final row = await rowOf(created.id);
      expect(row.deletedAt, now);
      expect(row.updatedAt, now);
      expect(await repository.watchPage(limit: 10).first, isEmpty);
      expect(await repository.delete(created.id), isFalse);
    });

    test('une transaction supprimée ne se modifie pas', () async {
      final created = await add(1500, day);
      await repository.delete(created.id);

      final ok = await repository.updateTransaction(
        id: created.id,
        type: TransactionType.expense,
        amount: Money(1, Currency.xof),
        date: day,
        categoryId: food,
      );

      expect(ok, isFalse);
      final row = await rowOf(created.id);
      expect(row.amountMinor, 1500);
      expect(row.deletedAt, isNotNull);
      expect(
        await repository.updateTransaction(
          id: 'inconnu',
          type: TransactionType.expense,
          amount: Money(1, Currency.xof),
          date: day,
          categoryId: food,
        ),
        isFalse,
      );
    });

    test('restaurer annule la suppression, une seule fois', () async {
      final created = await add(1500, day);
      expect(await repository.restore(created.id), isFalse);
      await repository.delete(created.id);

      expect(await repository.restore(created.id), isTrue);
      expect((await rowOf(created.id)).deletedAt, isNull);
      expect(await repository.restore(created.id), isFalse);
    });

    test('la liste et les totaux réagissent à chaque opération', () async {
      final created = await add(1500, day);
      await add(500, day);
      final totals = <List<Money>?>[];
      final sub = repository
          .watchDailyTotals(from: day)
          .listen((t) => totals.add(t[day]));
      addTearDown(sub.cancel);
      Future<void> settle() => pumpEventQueue();

      await settle();
      await repository.delete(created.id);
      await settle();
      await repository.restore(created.id);
      await settle();
      await repository.updateTransaction(
        id: created.id,
        type: TransactionType.income,
        amount: Money(3000, Currency.xof),
        date: day,
        categoryId: defaultCategoryId('salary'),
      );
      await settle();

      expect(totals, [
        [Money(-2000, Currency.xof)],
        [Money(-500, Currency.xof)],
        [Money(-2000, Currency.xof)],
        [Money(2500, Currency.xof)],
      ]);
    });
  });

  group('filtres', () {
    final salary = defaultCategoryId('salary');
    final oct31 = LocalDate(2026, 10, 31);
    final nov1 = LocalDate(2026, 11, 1);
    final nov30 = LocalDate(2026, 11, 30);
    final dec1 = LocalDate(2026, 12, 1);

    Future<void> seed() async {
      await insertRow('f01', oct31, 100);
      await insertRow('f02', nov1, 200);
      await insertRow('f03', nov30, 400, categoryId: transport);
      await insertRow(
        'f04',
        nov30,
        10000,
        type: TransactionType.income,
        categoryId: salary,
      );
      await insertRow('f05', dec1, 800);
      await insertRow('f06', nov1, 5000, deletedAt: now);
      await insertRow('f07', nov1, 300, currency: 'EUR');
    }

    Future<List<int>> amounts(TransactionFilter filter) async => [
      for (final item
          in await repository.watchPage(limit: 100, filter: filter).first)
        item.transaction.amount.minorUnits,
    ];

    final november = TransactionFilter(month: YearMonth(2026, 11));

    test('par mois : bornes incluses, mois voisins exclus', () async {
      await seed();
      expect(await amounts(november), unorderedEquals([200, 400, 10000, 300]));
    });

    test('par type et par catégories', () async {
      await seed();
      expect(
        await amounts(const TransactionFilter(type: TransactionType.income)),
        [10000],
      );
      expect(
        await amounts(TransactionFilter(categoryIds: {transport, salary})),
        unorderedEquals([400, 10000]),
      );
    });

    test('critères combinés', () async {
      await seed();
      expect(
        await amounts(
          TransactionFilter(
            month: YearMonth(2026, 11),
            type: TransactionType.expense,
            categoryIds: {food},
          ),
        ),
        unorderedEquals([200, 300]),
      );
      expect(
        await amounts(
          TransactionFilter(
            month: YearMonth(2026, 12),
            categoryIds: {transport},
          ),
        ),
        isEmpty,
      );
    });

    test('pagination filtrée sans doublon ni trou', () async {
      for (var i = 0; i < 30; i++) {
        await insertRow(
          'p${i.toString().padLeft(3, '0')}',
          LocalDate(2026, 11, 1 + i % 10),
          1,
          categoryId: i.isEven ? food : transport,
        );
      }
      final filter = TransactionFilter(categoryIds: {food});
      final all = await repository.watchPage(limit: 100, filter: filter).first;
      final first = await repository.watchPage(limit: 8, filter: filter).first;
      final second = await repository
          .watchPage(limit: 16, filter: filter)
          .first;

      expect(all, hasLength(15));
      expect(first.map((i) => i.transaction.id), [
        for (final i in all.take(8)) i.transaction.id,
      ]);
      expect(second.map((i) => i.transaction.id), [
        for (final i in all.take(16)) i.transaction.id,
      ]);
    });

    test('totaux du jour filtrés', () async {
      await seed();
      final totals = await repository
          .watchDailyTotals(
            from: oct31,
            filter: const TransactionFilter(type: TransactionType.expense),
          )
          .first;

      expect(totals[nov30], [Money(-400, Currency.xof)]);
      expect(totals[nov1], [
        Money(-300, Currency.eur),
        Money(-200, Currency.xof),
      ]);
    });

    test(
      'résumé : revenus, dépenses, solde par devise, sans tombstone',
      () async {
        await seed();
        final summary = await repository.watchSummary(november).first;

        expect(summary, [
          CurrencySummary(
            income: Money(0, Currency.eur),
            expense: Money(300, Currency.eur),
          ),
          CurrencySummary(
            income: Money(10000, Currency.xof),
            expense: Money(600, Currency.xof),
          ),
        ]);
        expect(summary.last.balance, Money(9400, Currency.xof));
        expect(
          await repository
              .watchSummary(TransactionFilter(month: YearMonth(2026, 1)))
              .first,
          isEmpty,
        );
      },
    );

    test('résumé exact au-delà de la première page', () async {
      for (var i = 0; i < 150; i++) {
        await insertRow(
          's${i.toString().padLeft(3, '0')}',
          LocalDate(2026, 11, 1 + i % 28),
          100,
        );
      }
      final summary = await repository.watchSummary(november).first;
      expect(summary.single.expense, Money(15000, Currency.xof));
    });

    test('le résumé réagit aux changements', () async {
      final created = await add(1000, LocalDate(2026, 11, 5));
      final stream = repository.watchSummary(november);
      final expectation = expectLater(
        stream.map((s) => s.single.expense.minorUnits),
        emitsInOrder([1000, 3000]),
      );
      await pumpEventQueue();
      await repository.updateTransaction(
        id: created.id,
        type: TransactionType.expense,
        amount: Money(3000, Currency.xof),
        date: LocalDate(2026, 11, 5),
        categoryId: food,
      );
      await expectation;
    });
  });
}
