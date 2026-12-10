import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/clock.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/app_lock/data/app_authenticator.dart';
import 'package:spendings/features/app_lock/data/app_lock_controller.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import 'fake_app_authenticator.dart';

void main() {
  late AppDatabase db;
  late FakeAppAuthenticator auth;
  late DateTime now;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    auth = FakeAppAuthenticator();
    now = DateTime(2026, 12, 14, 10);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appAuthenticatorProvider.overrideWithValue(auth),
        clockProvider.overrideWithValue(() => now),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  AppLockController controller() => container.read(appLockProvider.notifier);
  AppLockState state() => container.read(appLockProvider);

  /// Démarre le contrôleur et attend la lecture du réglage.
  Future<void> start({bool enabled = false}) async {
    if (enabled) await SettingsRepository(db).setAppLockEnabled(true);
    container.listen(appLockProvider, (_, _) {});
    await pumpEventQueue();
  }

  group('démarrage', () {
    test('verrouillé tant que le réglage n’est pas lu', () {
      container.listen(appLockProvider, (_, _) {});
      expect(state(), const AppLockState.loading());
      expect(state().locked, isTrue);
    });

    test('désactivé : jamais verrouillé', () async {
      await start();
      expect(
        state(),
        const AppLockState(ready: true, enabled: false, locked: false),
      );
    });

    test('activé : verrouillé au lancement', () async {
      await start(enabled: true);
      expect(
        state(),
        const AppLockState(ready: true, enabled: true, locked: true),
      );
    });
  });

  group('délai en arrière-plan', () {
    setUp(() async {
      await start(enabled: true);
      await controller().unlock('raison');
      expect(state().locked, isFalse);
    });

    test('retour avant 60 s : pas de verrou', () {
      controller().onPaused();
      now = now.add(const Duration(seconds: 59));
      controller().onResumed();
      expect(state().locked, isFalse);
    });

    test('retour à 60 s : verrou', () {
      controller().onPaused();
      now = now.add(appLockDelay);
      controller().onResumed();
      expect(state().locked, isTrue);
    });

    test('retour bien après : verrou ; déverrouiller le lève', () async {
      controller().onPaused();
      now = now.add(const Duration(hours: 2));
      controller().onResumed();
      expect(state().locked, isTrue);

      expect(await controller().unlock('raison'), AuthOutcome.success);
      expect(state().locked, isFalse);
    });

    test('plusieurs pauses : le délai part de la première', () {
      controller().onPaused();
      now = now.add(const Duration(seconds: 40));
      controller().onPaused();
      now = now.add(const Duration(seconds: 40));
      controller().onResumed();
      expect(state().locked, isTrue);
    });

    test('reprise sans pause : rien', () {
      now = now.add(const Duration(hours: 1));
      controller().onResumed();
      expect(state().locked, isFalse);
    });

    test('verrouillage désactivé entre-temps : jamais de verrou', () async {
      controller().onPaused();
      await controller().disable('raison');
      now = now.add(const Duration(hours: 1));
      controller().onResumed();
      expect(state().locked, isFalse);
    });
  });

  test('l’invite système ne compte pas comme une sortie', () async {
    await start(enabled: true);
    final pending = controller().unlock('raison');
    // L'invite met l'app en pause puis la reprend, avant le résultat.
    controller().onPaused();
    await pending;
    now = now.add(const Duration(minutes: 5));
    controller().onResumed();
    expect(state().locked, isFalse);
  });

  group('unlock', () {
    test('annulé : reste verrouillé, raison transmise', () async {
      await start(enabled: true);
      auth.outcome = AuthOutcome.cancelled;
      expect(await controller().unlock('Déverrouiller'), AuthOutcome.cancelled);
      expect(state().locked, isTrue);
      expect(auth.reasons, ['Déverrouiller']);
    });
  });

  group('activation', () {
    test('réussie : réglage écrit, app déverrouillée', () async {
      await start();
      expect(await controller().enable('raison'), AuthOutcome.success);
      expect(state().enabled, isTrue);
      expect(state().locked, isFalse);
      expect(await SettingsRepository(db).appLockEnabled(), isTrue);
    });

    test('annulée : rien ne change', () async {
      await start();
      auth.outcome = AuthOutcome.cancelled;
      expect(await controller().enable('raison'), AuthOutcome.cancelled);
      expect(state().enabled, isFalse);
      expect(await SettingsRepository(db).appLockEnabled(), isFalse);
    });

    test('appareil non sécurisé : refusée sans invite', () async {
      await start();
      auth.available = false;
      expect(await controller().enable('raison'), AuthOutcome.unavailable);
      expect(state().enabled, isFalse);
      expect(auth.reasons, isEmpty);
      expect(await SettingsRepository(db).appLockEnabled(), isFalse);
    });
  });

  group('désactivation', () {
    test('réussie : réglage effacé', () async {
      await start(enabled: true);
      await controller().unlock('raison');
      expect(await controller().disable('raison'), AuthOutcome.success);
      expect(state().enabled, isFalse);
      expect(await SettingsRepository(db).appLockEnabled(), isFalse);
    });

    test('annulée : le verrouillage reste actif', () async {
      await start(enabled: true);
      await controller().unlock('raison');
      auth.outcome = AuthOutcome.cancelled;
      expect(await controller().disable('raison'), AuthOutcome.cancelled);
      expect(state().enabled, isTrue);
      expect(await SettingsRepository(db).appLockEnabled(), isTrue);
    });

    test('appareil devenu non sécurisé : permise, pas de blocage', () async {
      await start(enabled: true);
      auth.available = false;
      expect(await controller().disable('raison'), AuthOutcome.success);
      expect(state().enabled, isFalse);
      expect(auth.reasons, isEmpty);
    });
  });
}
