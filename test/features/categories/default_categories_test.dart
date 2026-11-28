import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';

void main() {
  group('defaultCategories', () {
    test('11 dépenses et 4 revenus, clés et IDs uniques', () {
      final byType = {
        for (final type in CategoryType.values)
          type: defaultCategories.where((c) => c.type == type).length,
      };
      expect(byType, {CategoryType.expense: 11, CategoryType.income: 4});
      expect(defaultCategories.map((c) => c.key).toSet(), hasLength(15));
      expect(defaultCategories.map((c) => c.id).toSet(), hasLength(15));
    });

    test('IDs déterministes (UUID v5 stables)', () {
      expect(defaultCategoryId('food'), defaultCategoryId('food'));
      expect(defaultCategoryId('food'), isNot(defaultCategoryId('salary')));
      // Valeur figée : si elle change, les appareils ne se reconnaissent plus.
      expect(defaultCategoryId('food'), defaultCategories.first.id);
      expect(
        defaultCategoryId('food'),
        matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-')),
      );
    });

    test('couleurs distinctes au sein d\'un même type', () {
      for (final type in CategoryType.values) {
        final colors = defaultCategories
            .where((c) => c.type == type)
            .map((c) => c.color)
            .toList();
        expect(colors.toSet(), hasLength(colors.length), reason: '$type');
      }
    });
  });

  group('seedDefaultCategories', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<List<CategoryRow>> rows() => db.select(db.categories).get();

    test('une base neuve contient les 15 catégories par défaut', () async {
      final all = await rows();

      expect(all, hasLength(15));
      expect(all.every((r) => r.name == null), isTrue);
      expect(all.every((r) => r.deletedAt == null), isTrue);
      expect(all.every((r) => r.deviceId == seedDeviceId), isTrue);
      expect(all.every((r) => r.updatedAt == seedUpdatedAt), isTrue);
    });

    test('deux bases indépendantes ont les mêmes IDs', () async {
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);

      final ids = (await rows()).map((r) => r.id).toSet();
      final otherIds = (await other.select(other.categories).get())
          .map((r) => r.id)
          .toSet();
      expect(otherIds, ids);
    });

    test('relancer le pré-remplissage ne change rien', () async {
      final before = await rows();
      await db.seedDefaultCategories();
      await db.seedDefaultCategories();

      expect(await rows(), before);
    });

    test('une catégorie supprimée n\'est pas recréée', () async {
      final foodId = defaultCategoryId('food');
      final deletedAt = DateTime.utc(2026, 11, 28);
      await (db.update(db.categories)..where((t) => t.id.equals(foodId))).write(
        CategoriesCompanion(deletedAt: Value(deletedAt)),
      );

      await db.seedDefaultCategories();

      final food = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(foodId))).getSingle();
      expect(food.deletedAt, deletedAt);
      expect(await rows(), hasLength(15));
    });

    test('un nom modifié par l\'utilisateur est conservé', () async {
      final foodId = defaultCategoryId('food');
      await (db.update(db.categories)..where((t) => t.id.equals(foodId))).write(
        const CategoriesCompanion(name: Value('Courses')),
      );

      await db.seedDefaultCategories();

      final food = await (db.select(
        db.categories,
      )..where((t) => t.id.equals(foodId))).getSingle();
      expect(food.name, 'Courses');
    });

    test('le type est stocké en texte', () async {
      final raw = await db
          .customSelect(
            'SELECT type FROM categories WHERE key = ?',
            variables: [Variable.withString('salary')],
          )
          .getSingle();
      expect(raw.read<String>('type'), 'income');
    });
  });
}
