import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/app.dart';
import 'package:spendings/core/clock.dart';

/// Date fixe utilisée par les tests : samedi 28 novembre 2026, 10 h.
final testNow = DateTime(2026, 11, 28, 10);

/// Lance l'application complète, en français par défaut, à la date [testNow].
Future<void> pumpApp(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [clockProvider.overrideWithValue(() => testNow)],
      child: SpendingsApp(locale: locale),
    ),
  );
  await tester.pumpAndSettle();
}

Finder appBarTitle(String title) => find.widgetWithText(AppBar, title);
