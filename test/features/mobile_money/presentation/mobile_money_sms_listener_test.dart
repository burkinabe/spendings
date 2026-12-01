import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/mobile_money/data/native_sms_channel.dart';
import 'package:spendings/features/mobile_money/data/sms_permission_service.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../helpers.dart';
import '../fake_native_sms_channel.dart';
import '../fake_sms_permission_service.dart';
import '../fixture_cases.dart';

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );
  final recognised = orange.cases.where((c) => c.expectedJson != null).toList();

  late FakeNativeSmsChannel channel;
  late FakeSmsPermissionService permissions;

  setUp(() {
    channel = FakeNativeSmsChannel();
    permissions = FakeSmsPermissionService(
      current: SmsPermissionStatus.granted,
    );
  });

  Future<AppDatabase> start(
    WidgetTester tester, {
    bool enabled = true,
    bool smsAvailable = true,
  }) async {
    // Réglage déjà enregistré : comme une réouverture de l'app.
    return pumpApp(
      tester,
      smsPermissions: permissions,
      nativeSms: channel,
      smsAvailable: smsAvailable,
      seed: (db) async {
        if (enabled) {
          await db.writeMeta(
            SettingsRepository.mobileMoneySmsEnabledKey,
            'true',
          );
        }
      },
    );
  }

  Future<int> rowCount(AppDatabase db) async =>
      (await db.select(db.smsImports).get()).length;

  /// Simule l'arrivée de SMS sans événement (app fermée).
  void queueSilently(FixtureCase c) => channel.queue.add(
    QueuedSms(
      id: 'silent-${c.id}',
      sender: c.sender,
      body: c.body,
      receivedAt: c.receivedAt.toUtc(),
    ),
  );

  testWidgets('au démarrage, lecture activée : récepteur activé et file '
      'reçue app fermée importée', (tester) async {
    queueSilently(recognised[0]);
    queueSilently(recognised[1]);

    final db = await start(tester);

    expect(channel.receiverEnabled, isTrue);
    expect(await rowCount(db), 2);
    expect(channel.queue, isEmpty);
  });

  testWidgets('SMS reçu app ouverte : proposition et badge aussitôt', (
    tester,
  ) async {
    final db = await start(tester);
    await tapTab(tester, Icons.receipt_long_outlined);
    expect(find.text('1'), findsNothing);

    channel.receive(
      recognised[0].sender,
      recognised[0].body,
      recognised[0].receivedAt,
    );
    await tester.pumpAndSettle();

    expect(await rowCount(db), 1);
    expect(
      find.descendant(
        of: find.byKey(const Key('smsInboxButton')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('retour au premier plan : file traitée', (tester) async {
    final db = await start(tester);
    queueSilently(recognised[0]);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(await rowCount(db), 1);
  });

  testWidgets('lecture désactivée : récepteur désactivé, file vidée, rien '
      'importé', (tester) async {
    queueSilently(recognised[0]);

    final db = await start(tester, enabled: false);

    expect(channel.receiverEnabled, isFalse);
    expect(channel.queue, isEmpty);
    expect(await rowCount(db), 0);
  });

  testWidgets('désactiver dans les Réglages : récepteur désactivé', (
    tester,
  ) async {
    final db = await start(tester);
    expect(channel.receiverEnabled, isTrue);

    await db.writeMeta(SettingsRepository.mobileMoneySmsEnabledKey, 'false');
    await tester.pumpAndSettle();

    expect(channel.enabledHistory.last, isFalse);
    expect(channel.clearCalls, greaterThan(0));
  });

  testWidgets('permission retirée, constatée au retour : récepteur '
      'désactivé', (tester) async {
    await start(tester);
    expect(channel.receiverEnabled, isTrue);

    permissions.current = SmsPermissionStatus.denied;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(channel.receiverEnabled, isFalse);
  });

  testWidgets('hors Android : aucun appel au canal', (tester) async {
    queueSilently(recognised[0]);

    final db = await start(tester, smsAvailable: false);

    expect(channel.enabledHistory, isEmpty);
    expect(channel.pendingCalls, 0);
    expect(channel.clearCalls, 0);
    expect(await rowCount(db), 0);
  });
}
