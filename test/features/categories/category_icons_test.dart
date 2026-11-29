import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/features/categories/data/default_categories.dart';
import 'package:spendings/features/categories/presentation/category_icons.dart';

/// Rapport de contraste WCAG entre deux couleurs.
double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  final (light, dark) = la > lb ? (la, lb) : (lb, la);
  return (light + 0.05) / (dark + 0.05);
}

void main() {
  test('les clés d\'icônes existantes sont conservées', () {
    for (final key in [
      'restaurant',
      'bus',
      'home',
      'bolt',
      'phone',
      'health',
      'school',
      'shopping',
      'leisure',
      'family',
      'other',
      'salary',
      'business',
      'gift',
    ]) {
      expect(CategoryIcons.all, contains(key));
    }
    for (final category in defaultCategories) {
      expect(CategoryIcons.all, contains(category.icon));
    }
  });

  test('environ 30 icônes, sans doublon', () {
    expect(CategoryIcons.all.length, greaterThanOrEqualTo(30));
    expect(
      CategoryIcons.all.values.toSet(),
      hasLength(CategoryIcons.all.length),
    );
  });

  test('une clé inconnue s\'affiche avec l\'icône de repli', () {
    expect(CategoryIcons.resolve('inconnue'), CategoryIcons.fallback);
  });

  test('12 couleurs, toutes lisibles avec une icône blanche', () {
    expect(CategoryColors.palette, hasLength(12));
    expect(CategoryColors.palette.toSet(), hasLength(12));
    for (final color in CategoryColors.palette) {
      expect(
        contrast(Color(color), Colors.white),
        greaterThanOrEqualTo(3),
        reason: color.toRadixString(16),
      );
    }
  });

  test('une couleur hors palette est proposée en premier', () {
    expect(CategoryColors.choicesFor(CategoryColors.palette[3]), [
      ...CategoryColors.palette,
    ]);
    expect(CategoryColors.choicesFor(0xFF123456), [
      0xFF123456,
      ...CategoryColors.palette,
    ]);
    expect(CategoryColors.choicesFor(null), CategoryColors.palette);
  });
}
