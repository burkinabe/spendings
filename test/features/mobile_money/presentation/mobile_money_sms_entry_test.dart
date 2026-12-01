import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/mobile_money/data/sms_import_repository.dart';
import 'package:spendings/features/mobile_money/data/sms_permission_service.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/presentation/mobile_money_sms_screen.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../helpers.dart';
import '../fake_sms_permission_service.dart';
import '../fixture_cases.dart';

void main() {
  late FakeSmsPermissionService permissions;

  setUp(() => permissions = FakeSmsPermissionService());

  final tile = find.byKey(const Key('mobileMoneySmsTile'));
  final card = find.byKey(const Key('mobileMoneySmsInboxCard'));

  // Lectures simples : le premier événement d'un flux Drift n'arrive pas
  // sous l'horloge simulée des tests de widgets (voir la phase 4.5).
  Future<bool> settingEnabled(AppDatabase db) async =>
      await db.readMeta(SettingsRepository.mobileMoneySmsEnabledKey) == 'true';

  Future<void> enableSetting(AppDatabase db) =>
      db.writeMeta(SettingsRepository.mobileMoneySmsEnabledKey, 'true');

  bool switchValue(WidgetTester tester) =>
      tester.widget<SwitchListTile>(tile).value;

  Future<AppDatabase> openSettings(
    WidgetTester tester, {
    Locale locale = const Locale('fr'),
    bool smsAvailable = true,
    Future<void> Function(AppDatabase db)? before,
  }) async {
    final db = await pumpApp(
      tester,
      locale: locale,
      smsPermissions: permissions,
      smsAvailable: smsAvailable,
    );
    if (before != null) {
      await before(db);
      await tester.pumpAndSettle();
    }
    await tapTab(tester, Icons.settings_outlined);
    return db;
  }

  Future<AppDatabase> openInbox(
    WidgetTester tester, {
    Locale locale = const Locale('fr'),
    bool smsAvailable = true,
    Future<void> Function(AppDatabase db)? before,
  }) async {
    final db = await pumpApp(
      tester,
      locale: locale,
      smsPermissions: permissions,
      smsAvailable: smsAvailable,
    );
    if (before != null) {
      await before(db);
      await tester.pumpAndSettle();
    }
    await tapTab(tester, Icons.receipt_long_outlined);
    await tester.tap(find.byKey(const Key('smsInboxButton')));
    await tester.pumpAndSettle();
    return db;
  }

  /// Sur l'écran d'explication : fait défiler jusqu'au bouton [text] puis
  /// le touche.
  Future<void> tapOnScreen(WidgetTester tester, String text) async {
    final button = find.text(text);
    await tester.scrollUntilVisible(
      button,
      100,
      scrollable: find.descendant(
        of: find.byType(MobileMoneySmsScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  /// Sur l'écran d'explication : « Autoriser l'accès aux SMS ».
  Future<void> allow(WidgetTester tester) =>
      tapOnScreen(tester, "Autoriser l'accès aux SMS");

  group('tuile des Réglages', () {
    testWidgets('par défaut : désactivée', (tester) async {
      await openSettings(tester);

      expect(tile, findsOneWidget);
      expect(switchValue(tester), isFalse);
      expect(
        find.descendant(of: tile, matching: find.text('Désactivée')),
        findsOneWidget,
      );
      expect(permissions.requestCalls, 0);
    });

    testWidgets('activée et accordée', (tester) async {
      permissions.current = SmsPermissionStatus.granted;
      await openSettings(tester, before: enableSetting);

      expect(switchValue(tester), isTrue);
      expect(
        find.descendant(
          of: tile,
          matching: find.textContaining('Orange Money et Moov Money'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('permission retirée : interrupteur éteint, état affiché', (
      tester,
    ) async {
      permissions.current = SmsPermissionStatus.denied;
      final db = await openSettings(tester, before: enableSetting);

      expect(switchValue(tester), isFalse);
      expect(
        find.descendant(
          of: tile,
          matching: find.text('Autorisation retirée dans Android'),
        ),
        findsOneWidget,
      );
      expect(await settingEnabled(db), isTrue);
    });

    testWidgets('allumer : explication, accord, tuile activée et message', (
      tester,
    ) async {
      final db = await openSettings(tester);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(MobileMoneySmsScreen), findsOneWidget);
      expect(permissions.requestCalls, 0);

      await allow(tester);

      expect(find.byType(MobileMoneySmsScreen), findsNothing);
      expect(find.text('Lecture des SMS activée'), findsOneWidget);
      expect(switchValue(tester), isTrue);
      expect(await settingEnabled(db), isTrue);
    });

    testWidgets('permission retirée : rallumer redemande', (tester) async {
      permissions.current = SmsPermissionStatus.denied;
      await openSettings(tester, before: enableSetting);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      await allow(tester);

      expect(permissions.requestCalls, 1);
      expect(switchValue(tester), isTrue);
    });

    testWidgets('éteindre : confirmation, réglage désactivé, propositions '
        'conservées, réglages Android proposés', (tester) async {
      permissions.current = SmsPermissionStatus.granted;
      final orange = FixtureFile.load(
        orangeFixturesPath,
        MobileMoneyOperator.orangeMoney,
      );
      final db = await openSettings(
        tester,
        before: (db) async {
          await enableSetting(db);
          final c = orange.cases.first;
          await SmsImportRepository(
            db,
            () => testNow,
          ).importSms(sender: c.sender, body: c.body, receivedAt: c.receivedAt);
        },
      );

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Désactiver la lecture des SMS ?'), findsOneWidget);

      await tester.tap(find.text('Désactiver'));
      await tester.pumpAndSettle();

      expect(await settingEnabled(db), isFalse);
      expect(switchValue(tester), isFalse);
      expect(find.text('Lecture des SMS désactivée'), findsOneWidget);
      expect(await db.select(db.smsImports).get(), hasLength(1));

      await tester.tap(find.text('Réglages Android'));
      await tester.pumpAndSettle();
      expect(permissions.openSettingsCalls, 1);
    });

    testWidgets('éteindre puis « Annuler » : rien ne change', (tester) async {
      permissions.current = SmsPermissionStatus.granted;
      final db = await openSettings(tester, before: enableSetting);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(await settingEnabled(db), isTrue);
      expect(switchValue(tester), isTrue);
    });

    testWidgets('éteindre sans permission : pas d\'action Réglages Android', (
      tester,
    ) async {
      // Permission retirée : la tuile est éteinte ; on la rallume puis
      // l'utilisateur retire à nouveau la permission avant de désactiver.
      permissions.current = SmsPermissionStatus.granted;
      final db = await openSettings(tester, before: enableSetting);
      permissions.current = SmsPermissionStatus.denied;

      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Désactiver'));
      await tester.pumpAndSettle();

      expect(await settingEnabled(db), isFalse);
      expect(find.text('Lecture des SMS désactivée'), findsOneWidget);
      expect(find.text('Réglages Android'), findsNothing);
    });

    testWidgets('hors Android : pas de tuile', (tester) async {
      await openSettings(tester, smsAvailable: false);

      expect(tile, findsNothing);
      expect(find.text('Mobile Money (SMS)'), findsNothing);
    });
  });

  group('carte de la boîte « À valider »', () {
    testWidgets('désactivée : carte ; « Activer » puis accord : carte '
        'masquée et message', (tester) async {
      final db = await openInbox(tester);

      expect(card, findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.text(
            'Détecter automatiquement vos opérations Mobile Money',
          ),
        ),
        findsOneWidget,
      );
      // « Coller un SMS » reste disponible.
      expect(find.text('Coller un SMS'), findsWidgets);

      await tester.tap(
        find.descendant(of: card, matching: find.text('Activer')),
      );
      await tester.pumpAndSettle();
      await allow(tester);

      expect(card, findsNothing);
      expect(find.text('Lecture des SMS activée'), findsOneWidget);
      expect(await settingEnabled(db), isTrue);
    });

    testWidgets('« Plus tard » : carte toujours là', (tester) async {
      await openInbox(tester);

      await tester.tap(
        find.descendant(of: card, matching: find.text('Activer')),
      );
      await tester.pumpAndSettle();
      await tapOnScreen(tester, 'Plus tard');

      expect(card, findsOneWidget);
      expect(find.text('Lecture des SMS activée'), findsNothing);
    });

    testWidgets('activée : pas de carte', (tester) async {
      permissions.current = SmsPermissionStatus.granted;
      await openInbox(tester, before: enableSetting);

      expect(card, findsNothing);
    });

    testWidgets('permission retirée : carte avec le message de pause', (
      tester,
    ) async {
      await openInbox(tester, before: enableSetting);

      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.textContaining('en pause')),
        findsOneWidget,
      );
    });

    testWidgets('hors Android : pas de carte', (tester) async {
      await openInbox(tester, smsAvailable: false);

      expect(card, findsNothing);
    });
  });

  testWidgets('anglais', (tester) async {
    await openSettings(tester, locale: const Locale('en'));
    expect(
      find.descendant(of: tile, matching: find.text('Mobile Money (SMS)')),
      findsOneWidget,
    );
    expect(find.descendant(of: tile, matching: find.text('Off')), findsOne);

    await tapTab(tester, Icons.receipt_long_outlined);
    await tester.tap(find.byKey(const Key('smsInboxButton')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Turn on')),
      findsOneWidget,
    );
  });

  for (final locale in const [Locale('fr'), Locale('en')]) {
    testWidgets('360 dp sans débordement (${locale.languageCode})', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      permissions.current = SmsPermissionStatus.granted;

      await openSettings(tester, locale: locale, before: enableSetting);
      expect(tester.takeException(), isNull);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tapTab(tester, Icons.receipt_long_outlined);
      await tester.tap(find.byKey(const Key('smsInboxButton')));
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
