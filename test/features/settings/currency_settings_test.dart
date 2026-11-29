import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/l10n/app_localizations.dart';

import '../../helpers.dart';

Future<AppDatabase> openSettings(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
}) async {
  final db = await pumpApp(tester, locale: locale);
  await tapTab(tester, Icons.settings_outlined);
  return db;
}

Finder get currencyTile => find.byKey(const Key('defaultCurrency'));

Future<void> chooseCurrency(WidgetTester tester, String code) async {
  await tester.tap(currencyTile);
  await tester.pumpAndSettle();
  final tile = find.byKey(Key('currency:$code'));
  await tester.scrollUntilVisible(
    tile,
    100,
    scrollable: find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

void main() {
  group('noms des devises', () {
    for (final locale in ['fr', 'en']) {
      test('chaque devise a un nom propre en $locale', () {
        final l10n = lookupAppLocalizations(Locale(locale));
        final names = [
          for (final currency in Currency.all) l10n.currencyName(currency.code),
        ];
        for (final (i, name) in names.indexed) {
          expect(name, isNot(Currency.all[i].code));
        }
        expect(names.toSet(), hasLength(names.length));
      });
    }

    test('code inconnu : repli sur le code', () {
      final l10n = lookupAppLocalizations(const Locale('fr'));
      expect(l10n.currencyName('ZZZ'), 'ZZZ');
    });
  });

  testWidgets('XOF au départ, choisir EUR l\'enregistre', (tester) async {
    final db = await openSettings(tester);

    expect(
      find.descendant(
        of: currencyTile,
        matching: find.text('Franc CFA (BCEAO) · XOF'),
      ),
      findsOneWidget,
    );

    await tester.tap(currencyTile);
    await tester.pumpAndSettle();
    expect(
      find.text('Les transactions déjà enregistrées gardent leur devise.'),
      findsOneWidget,
    );
    final current = tester.widget<ListTile>(
      find.byKey(const Key('currency:XOF')),
    );
    expect(current.selected, isTrue);
    await tester.tap(find.byKey(const Key('currency:EUR')));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(
      find.descendant(of: currencyTile, matching: find.text('Euro · EUR')),
      findsOneWidget,
    );
    expect(await db.readMeta('default_currency'), 'EUR');
  });

  testWidgets('fermer la feuille sans choix ne change rien', (tester) async {
    final db = await openSettings(tester);

    await tester.tap(currencyTile);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(await db.readMeta('default_currency'), isNull);
    expect(find.text('Franc CFA (BCEAO) · XOF'), findsOneWidget);
  });

  testWidgets('réglage en anglais', (tester) async {
    await openSettings(tester, locale: const Locale('en'));

    expect(find.text('Default currency'), findsOneWidget);
    expect(find.text('West African CFA franc · XOF'), findsOneWidget);
    await chooseCurrency(tester, 'JPY');
    expect(find.text('Japanese yen · JPY'), findsOneWidget);
  });
}
