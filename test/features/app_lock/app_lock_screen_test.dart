import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/features/app_lock/data/app_authenticator.dart';
import 'package:spendings/features/app_lock/data/secure_window.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../helpers.dart';
import 'fake_app_authenticator.dart';

class _FakeSecureWindow implements SecureWindow {
  final calls = <bool>[];

  @override
  Future<void> setSecure(bool secure) async => calls.add(secure);
}

void main() {
  late FakeAppAuthenticator auth;
  late _FakeSecureWindow secure;
  late DateTime now;

  setUp(() {
    auth = FakeAppAuthenticator();
    secure = _FakeSecureWindow();
    now = testNow;
  });

  Future<void> open(
    WidgetTester tester, {
    bool enabled = false,
    Locale locale = const Locale('fr'),
  }) => pumpApp(
    tester,
    locale: locale,
    clock: () => now,
    seed: enabled
        ? (db) => SettingsRepository(db).setAppLockEnabled(true)
        : null,
    appAuthenticator: auth,
    secureWindow: secure,
  );

  final lockScreen = find.byKey(const Key('appLockScreen'));
  final content = find.byType(NavigationBar);

  Future<void> background(WidgetTester tester, Duration away) async {
    final binding = tester.binding;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(s);
    }
    now = now.add(away);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('désactivé : aucun écran de verrou, aperçu non masqué', (
    tester,
  ) async {
    await open(tester);
    expect(lockScreen, findsNothing);
    expect(content, findsOneWidget);
    expect(auth.reasons, isEmpty);
    expect(secure.calls, isEmpty);
  });

  testWidgets('activé : invite au lancement, contenu non construit avant', (
    tester,
  ) async {
    auth.outcome = AuthOutcome.cancelled;
    await open(tester, enabled: true);

    expect(lockScreen, findsOneWidget);
    expect(content, findsNothing);
    expect(find.text('Spendings est verrouillé'), findsOneWidget);
    expect(auth.reasons, ['Déverrouillez Spendings']);
    expect(secure.calls, [true]);
  });

  testWidgets('invite annulée : le bouton la relance et déverrouille', (
    tester,
  ) async {
    auth.outcome = AuthOutcome.cancelled;
    await open(tester, enabled: true);
    expect(lockScreen, findsOneWidget);

    auth.outcome = AuthOutcome.success;
    await tester.tap(find.byKey(const Key('appLockUnlock')));
    await tester.pumpAndSettle();

    expect(auth.reasons, hasLength(2));
    expect(lockScreen, findsNothing);
    expect(content, findsOneWidget);
  });

  testWidgets('réussite à l’invite automatique : app déverrouillée', (
    tester,
  ) async {
    await open(tester, enabled: true);
    expect(lockScreen, findsNothing);
    expect(content, findsOneWidget);
    expect(auth.reasons, hasLength(1));
  });

  testWidgets('retour avant 1 min : pas de verrou ; après : verrou et invite', (
    tester,
  ) async {
    await open(tester, enabled: true);

    await background(tester, const Duration(seconds: 30));
    expect(lockScreen, findsNothing);
    expect(auth.reasons, hasLength(1));

    auth.outcome = AuthOutcome.cancelled;
    await background(tester, const Duration(minutes: 2));
    expect(lockScreen, findsOneWidget);
    expect(content, findsNothing);
    expect(auth.reasons, hasLength(2));
  });

  testWidgets('écran de verrou en anglais', (tester) async {
    auth.outcome = AuthOutcome.cancelled;
    await open(tester, enabled: true, locale: const Locale('en'));
    expect(find.text('Spendings is locked'), findsOneWidget);
    expect(find.text('Unlock'), findsOneWidget);
    expect(auth.reasons, ['Unlock Spendings']);
  });

  group('tuile des Réglages', () {
    final tile = find.byKey(const Key('appLockTile'));

    Future<void> openSettings(
      WidgetTester tester, {
      bool enabled = false,
    }) async {
      await open(tester, enabled: enabled);
      await tapTab(tester, Icons.settings_outlined);
      await tester.ensureVisible(tile);
    }

    bool isOn(WidgetTester tester) => tester.widget<SwitchListTile>(tile).value;

    testWidgets('absente sans écran de verrouillage pris en charge', (
      tester,
    ) async {
      await pumpApp(tester);
      await tapTab(tester, Icons.settings_outlined);
      expect(tile, findsNothing);
    });

    testWidgets('activer : invite, réglage, aperçu masqué', (tester) async {
      await openSettings(tester);
      expect(isOn(tester), isFalse);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(auth.reasons, ['Confirmez pour activer le verrouillage']);
      expect(isOn(tester), isTrue);
      expect(lockScreen, findsNothing);
      expect(secure.calls, [true]);
    });

    testWidgets('activation annulée : reste éteint', (tester) async {
      auth.outcome = AuthOutcome.cancelled;
      await openSettings(tester);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(isOn(tester), isFalse);
      expect(secure.calls, isEmpty);
    });

    testWidgets('appareil sans verrouillage : message', (tester) async {
      auth.available = false;
      await openSettings(tester);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(isOn(tester), isFalse);
      expect(find.textContaining("Configurez d'abord"), findsOneWidget);
      expect(auth.reasons, isEmpty);
    });

    testWidgets('désactiver : invite, aperçu de nouveau visible', (
      tester,
    ) async {
      await openSettings(tester, enabled: true);
      expect(isOn(tester), isTrue);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(auth.reasons.last, 'Confirmez pour désactiver le verrouillage');
      expect(isOn(tester), isFalse);
      expect(secure.calls, [true, false]);
    });
  });
}
