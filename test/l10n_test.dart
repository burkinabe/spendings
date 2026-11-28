import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/app.dart';
import 'package:spendings/core/format/date_format.dart';
import 'package:spendings/l10n/app_localizations.dart';

import 'helpers.dart';

void main() {
  group('resolveLocale', () {
    const supported = AppLocalizations.supportedLocales;

    test('garde la langue de l\'appareil si elle est prise en charge', () {
      expect(
        resolveLocale(const Locale('en', 'US'), supported),
        const Locale('en'),
      );
      expect(
        resolveLocale(const Locale('fr', 'BF'), supported),
        const Locale('fr'),
      );
    });

    test('se rabat sur le français sinon', () {
      expect(resolveLocale(const Locale('de'), supported), fallbackLocale);
      expect(resolveLocale(null, supported), fallbackLocale);
    });
  });

  testWidgets("L'accueil affiche le mois courant en français", (tester) async {
    await pumpApp(tester);

    expect(find.text('novembre 2026'), findsOneWidget);
  });

  testWidgets("L'interface passe en anglais", (tester) async {
    await pumpApp(tester, locale: const Locale('en'));

    expect(appBarTitle('Home'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('AppDateFormat suit la langue active', (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byType(Scaffold).first);

    expect(AppDateFormat.day(context, testNow), '28 nov. 2026');
    expect(AppDateFormat.dayLong(context, testNow), 'samedi 28 novembre');
    expect(AppDateFormat.month(context, testNow), 'novembre 2026');
  });
}
