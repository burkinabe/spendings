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
  var now = DateTime.utc(2026, 11, 29, 10);

  setUp(() {
    now = DateTime.utc(2026, 11, 29, 10);
    db = AppDatabase(NativeDatabase.memory());
    repository = CategoryRepository(db, () => now);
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
      // Ajoutée à l'étape 4.1, en fin de liste.
      'mobile_money_fees',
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

  group('gestion (étape 1.7)', () {
    String fr(Category c) =>
        c.name ??
        switch (c.key) {
          'transport' => 'Transport',
          'food' => 'Alimentation',
          'salary' => 'Salaire',
          _ => c.key!,
        };

    Future<Category> tontine() => repository.create(
      name: 'Tontine',
      type: CategoryType.income,
      icon: 'savings',
      color: 0xFF00695C,
    );

    test('créer place la catégorie en fin de son type', () async {
      final created = await tontine();

      final income = await repository.watchByType(CategoryType.income).first;
      expect(income.last.id, created.id);
      expect(income.last.name, 'Tontine');
      expect(income.last.key, isNull);
      expect(income.last.sortOrder, 15);
      expect(income.last.icon, 'savings');
      final row = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(created.id))).getSingle();
      expect(row.updatedAt, now);
      expect(row.deviceId, isNot(seedDeviceId));

      final second = await repository.create(
        name: 'Carburant',
        type: CategoryType.expense,
        icon: 'bus',
        color: 0xFF1565C0,
      );
      // Après « Frais Mobile Money » (ordre 15, étape 4.1).
      expect(second.sortOrder, 16);
    });

    test('modifier : nom, icône, couleur ; updatedAt croissant', () async {
      final id = defaultCategoryId('transport');
      expect(
        await repository.update(
          id: id,
          name: 'Moto',
          icon: 'bus',
          color: 0xFF000000,
        ),
        isTrue,
      );
      // L'horloge ne bouge pas : updatedAt avance quand même d'1 ms.
      await repository.update(id: id, name: null, icon: 'bus', color: 1);

      final row = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.name, isNull);
      expect(row.color, 1);
      expect(row.key, 'transport');
      expect(row.type, CategoryType.expense);
      expect(row.updatedAt, now.add(const Duration(milliseconds: 1)));
    });

    test('modifier une catégorie supprimée ou absente renvoie false', () async {
      await softDelete('food');
      expect(
        await repository.update(
          id: defaultCategoryId('food'),
          name: 'X',
          icon: 'bus',
          color: 1,
        ),
        isFalse,
      );
      expect(await repository.findById(defaultCategoryId('food')), isNull);
    });

    test('archiver puis restaurer', () async {
      final id = defaultCategoryId('salary');

      expect(await repository.archive(id), isTrue);
      expect(await repository.archive(id), isFalse);
      var income = await repository.watchByType(CategoryType.income).first;
      expect(income.map((c) => c.id), isNot(contains(id)));
      final archived = await repository.watchArchived().first;
      expect(archived.single.id, id);
      expect(archived.single.isArchived, isTrue);
      expect((await repository.findById(id))!.archivedAt, now);

      expect(await repository.restore(id), isTrue);
      expect(await repository.restore(id), isFalse);
      income = await repository.watchByType(CategoryType.income).first;
      expect(income.first.id, id);
      expect(await repository.watchArchived().first, isEmpty);
      final row = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.deletedAt, isNull);
      expect(row.updatedAt, now.add(const Duration(milliseconds: 1)));
    });

    test('archivées : dépenses puis revenus', () async {
      await repository.archive(defaultCategoryId('salary'));
      await repository.archive(defaultCategoryId('transport'));

      final archived = await repository.watchArchived().first;
      expect(archived.map((c) => c.key), ['transport', 'salary']);
    });

    test('le pré-remplissage ne désarchive ni ne renomme', () async {
      final id = defaultCategoryId('food');
      await repository.update(id: id, name: 'Courses', icon: 'bus', color: 1);
      await repository.archive(id);

      await db.seedDefaultCategories();

      final food = (await repository.findById(id))!;
      expect(food.name, 'Courses');
      expect(food.isArchived, isTrue);
    });

    test('nom déjà pris : même type, sans casse ni espaces', () async {
      await tontine();

      Future<bool> taken(String name, CategoryType type, [String? except]) =>
          repository.isNameTaken(name, type, nameOf: fr, exceptId: except);

      expect(await taken('  tontine ', CategoryType.income), isTrue);
      expect(await taken('Tontine', CategoryType.expense), isFalse);
      // Nom traduit d'une catégorie par défaut.
      expect(await taken('TRANSPORT', CategoryType.expense), isTrue);
      expect(await taken('Transport', CategoryType.income), isFalse);
      // La catégorie elle-même ne compte pas.
      expect(
        await taken(
          'transport',
          CategoryType.expense,
          defaultCategoryId('transport'),
        ),
        isFalse,
      );
      // Archivée : compte ; supprimée : ne compte pas.
      await repository.archive(defaultCategoryId('salary'));
      expect(await taken('salaire', CategoryType.income), isTrue);
      await softDelete('food');
      expect(await taken('Alimentation', CategoryType.expense), isFalse);
    });
  });
}
