import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/mobile_money/data/mobile_money_sms_providers.dart';
import 'package:spendings/features/mobile_money/data/sms_permission_service.dart';
import 'package:spendings/features/mobile_money/domain/mobile_money_sms_state.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../helpers.dart';
import '../fake_sms_permission_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  group('MobileMoneySmsState.resolve', () {
    test('indisponible prime sur tout', () {
      expect(
        MobileMoneySmsState.resolve(
          available: false,
          settingEnabled: true,
          permissionGranted: true,
        ),
        MobileMoneySmsState.unavailable,
      );
    });

    test('réglage désactivé, permission ou non', () {
      for (final granted in [true, false]) {
        expect(
          MobileMoneySmsState.resolve(
            available: true,
            settingEnabled: false,
            permissionGranted: granted,
          ),
          MobileMoneySmsState.disabled,
        );
      }
    });

    test('activé et accordée / activé mais retirée', () {
      expect(
        MobileMoneySmsState.resolve(
          available: true,
          settingEnabled: true,
          permissionGranted: true,
        ),
        MobileMoneySmsState.enabled,
      );
      expect(
        MobileMoneySmsState.resolve(
          available: true,
          settingEnabled: true,
          permissionGranted: false,
        ),
        MobileMoneySmsState.permissionRevoked,
      );
    });

    test('seul « enabled » permet de lire les SMS', () {
      expect(MobileMoneySmsState.values.where((s) => s.canReadSms), [
        MobileMoneySmsState.enabled,
      ]);
    });
  });

  group('mobileMoneySmsStateProvider', () {
    late AppDatabase db;
    late FakeSmsPermissionService permissions;

    ProviderContainer container({bool available = true}) {
      final c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          mobileMoneySmsAvailableProvider.overrideWithValue(available),
          smsPermissionServiceProvider.overrideWithValue(permissions),
        ],
      );
      addTearDown(c.dispose);
      // Garde les providers en vie entre deux lectures.
      c.listen(mobileMoneySmsStateProvider, (_, _) {});
      return c;
    }

    Future<MobileMoneySmsState> state(ProviderContainer c) =>
        c.read(mobileMoneySmsStateProvider.future);

    setUp(() {
      db = memoryDatabase();
      permissions = FakeSmsPermissionService();
    });

    tearDown(() => db.close());

    test('hors Android : indisponible, permission jamais lue', () async {
      await SettingsRepository(db).setMobileMoneySmsEnabled(true);
      final c = container(available: false);

      expect(await state(c), MobileMoneySmsState.unavailable);
      expect(permissions.statusCalls, 0);
    });

    test('par défaut : désactivé, permission jamais lue', () async {
      permissions.current = SmsPermissionStatus.granted;
      final c = container();

      expect(await state(c), MobileMoneySmsState.disabled);
      expect(permissions.statusCalls, 0);
    });

    test('activé et accordée : enabled', () async {
      await SettingsRepository(db).setMobileMoneySmsEnabled(true);
      permissions.current = SmsPermissionStatus.granted;

      expect(await state(container()), MobileMoneySmsState.enabled);
    });

    test('activé mais refusée : permissionRevoked, réglage intact', () async {
      final settings = SettingsRepository(db);
      await settings.setMobileMoneySmsEnabled(true);
      permissions.current = SmsPermissionStatus.permanentlyDenied;

      expect(await state(container()), MobileMoneySmsState.permissionRevoked);
      expect(await settings.watchMobileMoneySmsEnabled().first, isTrue);
    });

    test('lecture de la permission en échec : permissionRevoked', () async {
      await SettingsRepository(db).setMobileMoneySmsEnabled(true);
      permissions.error = StateError('plugin absent');

      expect(await state(container()), MobileMoneySmsState.permissionRevoked);
    });

    test('suit le réglage en direct', () async {
      permissions.current = SmsPermissionStatus.granted;
      final c = container();
      expect(await state(c), MobileMoneySmsState.disabled);

      await SettingsRepository(db).setMobileMoneySmsEnabled(true);
      await pumpEventQueue();
      expect(await state(c), MobileMoneySmsState.enabled);

      await SettingsRepository(db).setMobileMoneySmsEnabled(false);
      await pumpEventQueue();
      expect(await state(c), MobileMoneySmsState.disabled);
    });

    test('permission retirée puis retour au premier plan : relue', () async {
      await SettingsRepository(db).setMobileMoneySmsEnabled(true);
      permissions.current = SmsPermissionStatus.granted;
      final c = container();
      expect(await state(c), MobileMoneySmsState.enabled);

      // L'utilisateur retire la permission dans les réglages Android.
      permissions.current = SmsPermissionStatus.denied;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(await state(c), MobileMoneySmsState.permissionRevoked);
    });
  });
}
