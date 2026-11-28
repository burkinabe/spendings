import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/domain/category.dart';
import 'package:spendings/features/categories/presentation/category_icons.dart';
import 'package:spendings/l10n/app_localizations.dart';

void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));

  Category food({String? name}) => Category(
    id: defaultCategoryId('food'),
    key: 'food',
    name: name,
    type: CategoryType.expense,
    icon: 'restaurant',
    color: 0xFFE65100,
    sortOrder: 0,
  );

  group('displayName', () {
    test('traduit la clé quand aucun nom n\'est choisi', () {
      expect(food().displayName(fr), 'Alimentation');
      expect(food().displayName(en), 'Food');
    });

    test('le nom choisi par l\'utilisateur est prioritaire', () {
      expect(food(name: 'Courses').displayName(fr), 'Courses');
      expect(food(name: 'Courses').displayName(en), 'Courses');
    });

    test('une catégorie utilisateur (sans clé) affiche son nom', () {
      const custom = Category(
        id: '00000000-0000-4000-8000-000000000000',
        name: 'Tontine',
        type: CategoryType.expense,
        icon: 'other',
        color: 0xFF546E7A,
        sortOrder: 99,
      );
      expect(custom.isDefault, isFalse);
      expect(custom.displayName(fr), 'Tontine');
    });
  });

  group('traductions des catégories par défaut', () {
    for (final (locale, l10n, fallback) in [
      ('fr', fr, 'Catégorie'),
      ('en', en, 'Category'),
    ]) {
      test('chaque clé a un nom propre en $locale', () {
        final names = [
          for (final category in defaultCategories) category.displayName(l10n),
        ];
        expect(names, everyElement(isNot(fallback)));
        expect(names, everyElement(isNotEmpty));
        expect(names.toSet(), hasLength(names.length));
      });
    }
  });

  group('CategoryIcons', () {
    test('chaque icône par défaut est connue du registre', () {
      for (final category in defaultCategories) {
        expect(
          CategoryIcons.all,
          contains(category.icon),
          reason: category.key,
        );
      }
    });

    test('nom inconnu → icône de repli', () {
      expect(CategoryIcons.resolve('inconnue'), CategoryIcons.fallback);
      expect(CategoryIcons.resolve('restaurant'), Icons.restaurant);
    });
  });
}
