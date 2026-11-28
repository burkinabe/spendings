import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets("L'application démarre sur l'accueil", (tester) async {
    await pumpApp(tester);

    expect(appBarTitle('Accueil'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
  });

  testWidgets('Chaque onglet ouvre son écran', (tester) async {
    await pumpApp(tester);

    for (final (label, icon) in [
      ('Transactions', Icons.receipt_long_outlined),
      ('Dettes', Icons.handshake_outlined),
      ('Réglages', Icons.settings_outlined),
      ('Accueil', Icons.dashboard_outlined),
    ]) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byIcon(icon),
        ),
      );
      await tester.pumpAndSettle();

      expect(appBarTitle(label), findsOneWidget, reason: 'onglet $label');
    }
  });
}
