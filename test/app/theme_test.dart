import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/theme.dart';

/// Rapport de contraste WCAG entre deux couleurs.
double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  final (light, dark) = la > lb ? (la, lb) : (lb, la);
  return (light + 0.05) / (dark + 0.05);
}

void main() {
  for (final (name, theme) in [
    ('clair', AppTheme.light),
    ('sombre', AppTheme.dark),
  ]) {
    test('vert des revenus lisible sur la surface en thème $name', () {
      final income = theme.extension<AppColors>()!.income;
      expect(
        contrast(income, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  test('chaque thème a son propre vert', () {
    expect(AppTheme.light.extension<AppColors>(), AppColors.light);
    expect(AppTheme.dark.extension<AppColors>(), AppColors.dark);
  });
}
