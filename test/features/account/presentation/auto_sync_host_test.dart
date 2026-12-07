import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/drive/drive_file_info.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/drive_providers.dart';
import 'package:spendings/features/account/data/google_account_providers.dart';
import 'package:spendings/features/account/domain/google_account.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../data/drive/fake_drive_client.dart';
import '../../../helpers.dart';
import '../fake_connectivity_monitor.dart';
import '../fake_google_account_service.dart';

const _alice = GoogleAccount(id: '1', email: 'alice@example.com');

class _Access implements DriveAccessTokenSource {
  int requestCalls = 0;

  @override
  Future<String> accessToken() async => 'tok';

  @override
  Future<String> refreshToken(String rejectedToken) async => 'tok';

  @override
  Future<bool> requestAccess() async {
    requestCalls++;
    return true;
  }
}

void main() {
  final switchTile = find.byKey(const Key('autoSyncSwitch'));
  final syncButton = find.byKey(const Key('syncNowButton'));

  late FakeDriveClient drive;
  late _Access access;
  late FakeConnectivityMonitor network;
  late AppDatabase db;

  Future<void> open(
    WidgetTester tester, {
    bool connected = true,
    Locale locale = const Locale('fr'),
    bool previouslySynced = false,
  }) async {
    drive = FakeDriveClient();
    access = _Access();
    network = FakeConnectivityMonitor();
    final service = connected
        ? FakeGoogleAccountService(silentAccount: _alice)
        : FakeGoogleAccountService();
    db = await pumpApp(
      tester,
      locale: locale,
      googleAccount: service,
      connectivity: network,
      seed: (db) async {
        if (connected) {
          await SettingsRepository(db).setGoogleAccountWasConnected(true);
        }
        if (previouslySynced) {
          // Une synchro d'une session précédente : l'auto-sync démarre seule.
          await BackupStateStore(db).write(
            BackupState(
              accountId: _alice.id,
              revision: 'r0',
              savedAt: DateTime.utc(2026, 12, 6),
            ),
          );
        }
      },
      overrides: [
        driveClientProvider.overrideWith(
          (ref) =>
              ref.watch(googleAccountProvider).value == null ? null : drive,
        ),
        driveAccessProvider.overrideWithValue(access),
      ],
    );
    await tapTab(tester, Icons.settings_outlined);
    await tester.pumpAndSettle();
  }

  Future<void> firstSync(WidgetTester tester) async {
    await tester.tap(syncButton);
    await tester.pumpAndSettle();
  }

  Future<void> addPerson(String n) => db
      .into(db.people)
      .insert(
        PeopleCompanion.insert(
          id: '00000000-0000-0000-0000-00000000000$n',
          name: 'Personne $n',
          updatedAt: DateTime.utc(2026, 12, 7, 12),
          deviceId: 'test',
        ),
      );

  Future<void> wait(WidgetTester tester, Duration d) async {
    await tester.pump(d);
    await tester.pumpAndSettle();
  }

  testWidgets('interrupteur absent avant la première synchro', (tester) async {
    await open(tester);

    expect(syncButton, findsOneWidget);
    expect(switchTile, findsNothing);
  });

  testWidgets('interrupteur présent et activé après la première synchro', (
    tester,
  ) async {
    await open(tester);
    await firstSync(tester);

    expect(switchTile, findsOneWidget);
    expect(find.text('Synchronisation automatique'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(switchTile).value, isTrue);
  });

  testWidgets('textes en anglais', (tester) async {
    await open(tester, locale: const Locale('en'));
    await firstSync(tester);

    expect(find.text('Automatic sync'), findsOneWidget);
  });

  testWidgets('avant la première synchro : aucune synchro automatique', (
    tester,
  ) async {
    await open(tester);
    final before = drive.calls;

    await addPerson('1');
    await wait(tester, const Duration(minutes: 2));

    expect(drive.calls, before);
    expect(drive.fileCount, 0);
  });

  testWidgets('modification puis 30 s : une synchro, sans boucle', (
    tester,
  ) async {
    await open(tester);
    await firstSync(tester);

    await addPerson('1');
    await wait(tester, const Duration(seconds: 29));
    final before = drive.calls;
    final revision = (await drive.findByName('spendings-snapshot.json'))!
        .revision;
    await wait(tester, const Duration(seconds: 2));

    final info = await drive.findByName('spendings-snapshot.json');
    expect(info!.revision, isNot(revision));
    expect(drive.calls, greaterThan(before));

    // L'écriture de la synchro ne relance rien (empreinte inchangée).
    final after = drive.calls;
    await wait(tester, const Duration(minutes: 3));
    expect(drive.calls, after);
    expect(access.requestCalls, 0);
  });

  testWidgets('interrupteur coupé : plus de synchro automatique', (
    tester,
  ) async {
    await open(tester);
    await firstSync(tester);

    await tester.tap(switchTile);
    await tester.pumpAndSettle();
    expect(await BackupStateStore(db).isAutoSyncOff(), isTrue);
    expect(tester.widget<SwitchListTile>(switchTile).value, isFalse);

    final before = drive.calls;
    await addPerson('1');
    await wait(tester, const Duration(minutes: 2));
    expect(drive.calls, before);

    // Réactivé : l'app repart (sync 5 s plus tard, contenu modifié).
    await tester.tap(switchTile);
    await tester.pumpAndSettle();
    expect(await BackupStateStore(db).isAutoSyncOff(), isFalse);
  });

  testWidgets('interrupteur coupé au lancement : rien ne tourne', (
    tester,
  ) async {
    await open(tester);
    await firstSync(tester);
    await BackupStateStore(db).setAutoSyncOff(true);
    await tester.pumpAndSettle();

    final before = drive.calls;
    await addPerson('1');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await wait(tester, const Duration(minutes: 2));
    expect(drive.calls, before);
  });

  testWidgets('sans compte : rien ne tourne', (tester) async {
    await open(tester, connected: false);

    await addPerson('1');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    network.emit(online: false);
    network.emit(online: true);
    await wait(tester, const Duration(minutes: 5));

    expect(drive.calls, 0);
    expect(access.requestCalls, 0);
    expect(switchTile, findsNothing);
  });

  testWidgets('hors-ligne puis retour du réseau : la synchro repart', (
    tester,
  ) async {
    await open(tester);
    await firstSync(tester);

    final revision = (await _info(drive))!.revision;
    drive.failAlways = DriveFailure.offline;
    await addPerson('1');
    await wait(tester, const Duration(seconds: 31));

    drive.failAlways = null;
    await wait(tester, const Duration(minutes: 10));
    expect((await _info(drive))!.revision, revision, reason: 'aucun minuteur');

    network.emit(online: false);
    network.emit(online: true);
    await wait(tester, const Duration(seconds: 1));
    expect((await _info(drive))!.revision, isNot(revision));
  });

  testWidgets('accès non accordé : aucune fenêtre, arrêt silencieux', (
    tester,
  ) async {
    await open(tester);
    await firstSync(tester);

    drive.failAlways = DriveFailure.notAuthorized;
    await addPerson('1');
    await wait(tester, const Duration(seconds: 31));

    expect(access.requestCalls, 0);
    expect(find.byType(SnackBar), findsNothing);
    final after = drive.calls;
    await wait(tester, const Duration(hours: 1));
    expect(drive.calls, after);
  });

  testWidgets('lancement après une synchro passée : synchro à 5 s', (
    tester,
  ) async {
    await open(tester, previouslySynced: true);
    expect(drive.fileCount, 0);

    await wait(tester, const Duration(seconds: 6));

    expect(drive.fileCount, 1);
    expect(access.requestCalls, 0);
  });

  testWidgets('retour au premier plan : synchro immédiate', (tester) async {
    await open(tester, previouslySynced: true);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await wait(tester, const Duration(seconds: 1));

    expect(drive.fileCount, 1);
  });
}

Future<DriveFileInfo?> _info(FakeDriveClient drive) =>
    drive.findByName('spendings-snapshot.json');
