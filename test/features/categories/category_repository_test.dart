import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/category_repository.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = CategoryRepository(db);
  });

  tearDown(() => db.close());

  Future<void> softDelete(String key) =>
      (db.update(db.categories)
            ..where((t) => t.id.equals(defaultCategoryId(key))))
          .write(CategoriesCompanion(deletedAt: Value(DateTime.utc(2026))));

  test('renvoie les catégories d\'un type, dans l\'ordre', () async {
    final expenses = await repository.watchByType(CategoryType.expense).first;
    final income = await repository.watchByType(CategoryType.income).first;

    expect(expenses.map((c) => c.key), [
      'food',
      'transport',
      'housing',
      'utilities',
      'phone_internet',
      'health',
      'education',
      'shopping',
      'leisure',
      'family_gifts',
      'other_expense',
    ]);
    expect(income.map((c) => c.key), [
      'salary',
      'business',
      'gift_received',
      'other_income',
    ]);
    expect(income.every((c) => c.type == CategoryType.income), isTrue);
  });

  test('ignore les catégories supprimées', () async {
    await softDelete('salary');

    final income = await repository.watchByType(CategoryType.income).first;
    expect(income.map((c) => c.key), isNot(contains('salary')));
    expect(income, hasLength(3));
  });

  test('le flux émet à nouveau après une modification', () async {
    final stream = repository.watchByType(CategoryType.income);
    final emissions = <List<String?>>[];
    final subscription = stream.listen(
      (list) => emissions.add(list.map((c) => c.key).toList()),
    );
    addTearDown(subscription.cancel);

    await pumpEventQueue();
    await softDelete('business');
    await pumpEventQueue();

    expect(emissions, hasLength(2));
    expect(emissions.first, contains('business'));
    expect(emissions.last, isNot(contains('business')));
  });
}
