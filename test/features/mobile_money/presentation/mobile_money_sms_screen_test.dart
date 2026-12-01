import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/app/app.dart';
import 'package:spendings/app/router.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/mobile_money/data/sms_permission_service.dart';
import 'package:spendings/features/mobile_money/presentation/mobile_money_sms_screen.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../helpers.dart';
import '../fake_sms_permission_service.dart';

void main() {
  late FakeSmsPermissionService permissions;

  setUp(() => permissions = FakeSmsPermissionService());

  /// Lance l'app et ouvre l'écran d'explication ; renvoie la base et le
  /// résultat de l'écran (`true` si activée).
  Future<(AppDatabase, Future<bool?>)> openScreen(
    WidgetTester tester, {
    Locale locale = const Locale('fr'),
    bool smsAvailable = true,
  }) async {
    final db = await pumpApp(
      tester,
      locale: locale,
      smsPermissions: permissions,
      smsAvailable: smsAvailable,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SpendingsApp)),
    );
    final result = container
        .read(routerProvider)
        .push<bool>(AppRoutes.mobileMoneySms);
    await tester.pumpAndSettle();
    return (db, result);
  }

  // Lecture simple : le premier événement d'un flux Drift n'arrive pas sous
  // l'horloge simulée des tests de widgets (voir la phase 4.5).
  Future<bool> settingEnabled(AppDatabase db) async =>
      await db.readMeta(SettingsRepository.mobileMoneySmsEnabledKey) == 'true';

  /// Liste de l'écran d'explication.
  final screenScrollable = find.descendant(
    of: find.byType(MobileMoneySmsScreen),
    matching: find.byType(Scrollable),
  );

  /// Fait défiler l'écran jusqu'à [finder] puis le touche.
  Future<void> tapScrolled(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 100, scrollable: screenScrollable);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Fait défiler jusqu'au bouton [text] puis le touche.
  Future<void> tapButton(WidgetTester tester, String text) =>
      tapScrolled(tester, find.text(text));

  /// Simule l'aller-retour vers les réglages Android.
  Future<void> resume(WidgetTester tester) async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  testWidgets('explication affichée, rien demandé à l\'ouverture', (
    tester,
  ) async {
    await openScreen(tester);

    expect(find.byType(MobileMoneySmsScreen), findsOneWidget);
    expect(
      find.text('Détecter automatiquement vos opérations Mobile Money'),
      findsOneWidget,
    );
    expect(find.textContaining('ne quittent jamais'), findsOneWidget);
    expect(find.textContaining('Orange Money et Moov Money'), findsOneWidget);
    expect(find.textContaining('« À valider »'), findsOneWidget);
    expect(find.textContaining('désactiver'), findsOneWidget);
    expect(permissions.requestCalls, 0);
  });

  testWidgets('« Plus tard » : ferme sans rien demander', (tester) async {
    final (db, result) = await openScreen(tester);
    await tapButton(tester, 'Plus tard');
    expect(await result, isFalse);
    expect(find.byType(MobileMoneySmsScreen), findsNothing);
    expect(permissions.requestCalls, 0);
    expect(await settingEnabled(db), isFalse);
  });

  testWidgets('accordée : réglage activé, écran fermé avec true', (
    tester,
  ) async {
    final (db, result) = await openScreen(tester);

    await tapButton(tester, "Autoriser l'accès aux SMS");

    expect(permissions.requestCalls, 1);
    expect(await result, isTrue);
    expect(find.byType(MobileMoneySmsScreen), findsNothing);
    expect(await settingEnabled(db), isTrue);
  });

  testWidgets('refusée : message, réglage désactivé, écran ouvert', (
    tester,
  ) async {
    permissions.onRequest = SmsPermissionStatus.denied;
    final (db, _) = await openScreen(tester);

    await tapButton(tester, "Autoriser l'accès aux SMS");

    expect(find.byKey(const Key('mobileMoneySmsDenied')), findsOneWidget);
    expect(find.textContaining('coller un SMS'), findsOneWidget);
    expect(find.byType(MobileMoneySmsScreen), findsOneWidget);
    expect(await settingEnabled(db), isFalse);

    // Nouvelle tentative, accordée cette fois.
    permissions.onRequest = SmsPermissionStatus.granted;
    await tapButton(tester, "Autoriser l'accès aux SMS");
    expect(await settingEnabled(db), isTrue);
  });

  testWidgets('demande en échec (plugin absent) : message, bouton '
      'réactivé, réessai possible', (tester) async {
    permissions.error = MissingPluginException('requestPermissions');
    final (db, result) = await openScreen(tester);

    await tapButton(tester, "Autoriser l'accès aux SMS");

    expect(tester.takeException(), isA<MissingPluginException>());
    expect(find.byKey(const Key('mobileMoneySmsError')), findsOneWidget);
    expect(find.byType(MobileMoneySmsScreen), findsOneWidget);
    expect(await settingEnabled(db), isFalse);
    final allow = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text("Autoriser l'accès aux SMS"),
        matching: find.byType(FilledButton),
      ),
    );
    expect(allow.onPressed, isNotNull);

    permissions.error = null;
    await tapButton(tester, "Autoriser l'accès aux SMS");

    expect(await result, isTrue);
    expect(await settingEnabled(db), isTrue);
  });

  group('refus définitif', () {
    setUp(() => permissions.onRequest = SmsPermissionStatus.permanentlyDenied);

    testWidgets('dialogue ; « Annuler » : message, réglages non ouverts', (
      tester,
    ) async {
      final (db, _) = await openScreen(tester);

      await tapButton(tester, "Autoriser l'accès aux SMS");
      expect(find.text('Accès aux SMS bloqué'), findsOneWidget);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(permissions.openSettingsCalls, 0);
      expect(find.byKey(const Key('mobileMoneySmsDenied')), findsOneWidget);
      expect(await settingEnabled(db), isFalse);
    });

    testWidgets('réglages ouverts, accordée au retour : activée', (
      tester,
    ) async {
      final (db, result) = await openScreen(tester);

      await tapButton(tester, "Autoriser l'accès aux SMS");
      await tester.tap(find.text('Ouvrir les réglages'));
      await tester.pumpAndSettle();
      expect(permissions.openSettingsCalls, 1);

      // L'utilisateur autorise les SMS dans Android, puis revient.
      permissions.current = SmsPermissionStatus.granted;
      await resume(tester);

      expect(await result, isTrue);
      expect(find.byType(MobileMoneySmsScreen), findsNothing);
      expect(await settingEnabled(db), isTrue);
    });

    testWidgets('réglages ouverts, toujours refusée au retour : message', (
      tester,
    ) async {
      final (db, _) = await openScreen(tester);

      await tapButton(tester, "Autoriser l'accès aux SMS");
      await tester.tap(find.text('Ouvrir les réglages'));
      await tester.pumpAndSettle();
      await resume(tester);

      expect(find.byType(MobileMoneySmsScreen), findsOneWidget);
      expect(find.byKey(const Key('mobileMoneySmsDenied')), findsOneWidget);
      expect(await settingEnabled(db), isFalse);
    });
  });

  testWidgets('retour au premier plan sans passage par les réglages : rien', (
    tester,
  ) async {
    final (db, _) = await openScreen(tester);
    permissions.current = SmsPermissionStatus.granted;

    await resume(tester);

    expect(find.byType(MobileMoneySmsScreen), findsOneWidget);
    expect(await settingEnabled(db), isFalse);
  });

  testWidgets('hors Android : route redirigée vers les Réglages', (
    tester,
  ) async {
    await openScreen(tester, smsAvailable: false);

    expect(find.byType(MobileMoneySmsScreen), findsNothing);
    expect(appBarTitle('Réglages'), findsOneWidget);
  });

  testWidgets('anglais', (tester) async {
    permissions.onRequest = SmsPermissionStatus.denied;
    await openScreen(tester, locale: const Locale('en'));

    expect(
      find.text('Detect your Mobile Money transactions automatically'),
      findsOneWidget,
    );
    await tapButton(tester, 'Allow access to texts');
    expect(find.textContaining('You can still paste a text'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);
  });

  for (final locale in const [Locale('fr'), Locale('en')]) {
    testWidgets('360 dp sans débordement (${locale.languageCode})', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      permissions.onRequest = SmsPermissionStatus.permanentlyDenied;

      await openScreen(tester, locale: locale);
      expect(tester.takeException(), isNull);

      await tapScrolled(
        tester,
        find.descendant(
          of: find.byType(MobileMoneySmsScreen),
          matching: find.byType(FilledButton),
        ),
      );
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.text(locale.languageCode == 'fr' ? 'Annuler' : 'Cancel'),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('mobileMoneySmsDenied')),
        100,
        scrollable: screenScrollable,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
