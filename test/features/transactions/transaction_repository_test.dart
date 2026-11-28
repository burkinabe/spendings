import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/transactions/data/transaction_repository.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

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
      repository.addExpense(
        amount: Money(amount, Currency.xof),
        date: date,
        categoryId: food,
        note: note,
      );

  test('enregistre tous les champs d\'une dépense manuelle', () async {
    final created = await repository.addExpense(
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

    final recent = await repository.watchRecent().first;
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

    final recent = await repository.watchRecent().first;
    expect(recent.map((r) => r.transaction.id), [kept.id]);
  });

  test('garde la catégorie d\'une transaction si elle est supprimée', () async {
    await add(1, LocalDate(2026, 11, 28));
    await (db.update(db.categories)..where((t) => t.id.equals(food))).write(
      CategoriesCompanion(deletedAt: Value(DateTime.utc(2026))),
    );

    final recent = await repository.watchRecent().first;
    expect(recent.single.category?.key, 'food');
  });

  test('le flux réémet après un ajout', () async {
    final expectation = expectLater(
      repository.watchRecent().map((list) => list.length),
      emitsInOrder([0, 1]),
    );
    await pumpEventQueue();
    await add(500, LocalDate(2026, 11, 28));
    await expectation;
  });
}
