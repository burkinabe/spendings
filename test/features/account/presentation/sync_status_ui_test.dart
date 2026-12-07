import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/features/account/data/auto_sync_coordinator.dart';
import 'package:spendings/features/account/data/backup_state.dart';
import 'package:spendings/features/account/data/drive_providers.dart';
import 'package:spendings/features/account/data/google_account_providers.dart';
import 'package:spendings/features/account/domain/google_account.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../data/drive/fake_drive_client.dart';
import '../../../helpers.dart';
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
  final subtitle = find.descendant(
    of: find.byKey(const Key('syncTile')),
    matching: find.byType(Text),
  );
  final button = find.byKey(const Key('syncNowButton'));
  final badge = find.byKey(const Key('syncStatusBadge'));

  late FakeDriveClient drive;
  late _Access access;
  late AppDatabase db;
  late DateTime now;
  late ProviderContainerHandle handle;

  /// Ouvre les Réglages ; [synced] simule une synchro d'une session
  /// précédente (la synchro automatique est alors active).
  Future<void> open(
    WidgetTester tester, {
    bool connected = true,
    bool synced = true,
    String locale = 'fr',
  }) async {
    drive = FakeDriveClient();
    access = _Access();
    now = DateTime.utc(2026, 12, 8, 12);
    final service = connected
        ? FakeGoogleAccountService(silentAccount: _alice)
        : FakeGoogleAccountService();
    db = await pumpApp(
      tester,
      locale: Locale(locale),
      googleAccount: service,
      clock: () => now,
      seed: (db) async {
        if (connected) {
          await SettingsRepository(db).setGoogleAccountWasConnected(true);
        }
        if (connected && synced) {
          await BackupStateStore(db).write(
            BackupState(
              accountId: _alice.id,
              revision: 'r0',
              savedAt: now.subtract(const Duration(minutes: 3)),
            ),
          );
          // Évite la synchro de démarrage : l'état reste celui du test.
          await BackupStateStore(db).setAutoSyncOff(false);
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
    handle = ProviderContainerHandle(tester);
    await tapTab(tester, Icons.settings_outlined);
    await tester.pumpAndSettle();
  }

  Future<void> pushStatus(WidgetTester tester, SyncStatus status) async {
    final c = handle.coordinator;
    switch (status) {
      case SyncStatus.syncing:
        c.onManualSyncStarted();
      case SyncStatus.offline:
        c.onManualSyncFailed(const DriveException(DriveFailure.offline));
      case SyncStatus.retrying:
        c.onManualSyncFailed(const DriveException(DriveFailure.quota));
      case SyncStatus.accessNeeded:
        c.onManualSyncFailed();
      case SyncStatus.fileProblem:
        c.onManualSyncFailed(const SnapshotException(SnapshotFailure.invalid));
      case SyncStatus.synced:
        c.onManualSync();
    }
    await tester.pump();
    await tester.pump();
  }

  testWidgets('synchro automatique active : « il y a 3 min »', (tester) async {
    await open(tester);

    expect(find.text('Synchronisé il y a 3 min'), findsOneWidget);
    expect(find.text('Synchroniser'), findsOneWidget);
    expect(badge, findsWidgets);
    expect(tester.widget<Badge>(badge.first).isLabelVisible, isFalse);
  });

  testWidgets('texte relatif rafraîchi chaque minute', (tester) async {
    await open(tester);
    // La synchro de démarrage (5 s) remet la date à « maintenant ».
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text("Synchronisé à l'instant"), findsOneWidget);

    now = now.add(const Duration(minutes: 4));
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Synchronisé il y a 4 min'), findsOneWidget);
  });

  testWidgets('textes en anglais', (tester) async {
    await open(tester, locale: 'en');
    expect(find.text('Synced 3 min ago'), findsOneWidget);
  });

  testWidgets('inactive (jamais synchronisé) : tuile comme en 6.6', (
    tester,
  ) async {
    await open(tester, synced: false);

    expect(find.text('Jamais synchronisé'), findsOneWidget);
    expect(find.text('Synchroniser'), findsOneWidget);
    expect(tester.widget<Badge>(badge.first).isLabelVisible, isFalse);
  });

  testWidgets('interrupteur coupé : date, comme en 6.6', (tester) async {
    await open(tester);
    await BackupStateStore(db).setAutoSyncOff(true);
    await tester.pumpAndSettle();

    expect(find.textContaining('Dernière synchronisation :'), findsOneWidget);
  });

  group('états', () {
    final cases = <(SyncStatus, String)>[
      (SyncStatus.syncing, 'Synchronisation en cours…'),
      (SyncStatus.offline, 'Hors-ligne — reprise au retour du réseau'),
      (SyncStatus.retrying, 'Problème temporaire — nouvel essai automatique'),
      (SyncStatus.accessNeeded, 'Accès à Google Drive à renouveler'),
      (
        SyncStatus.fileProblem,
        "Fichier Drive illisible ou d'une version plus récente",
      ),
    ];
    for (final (status, text) in cases) {
      testWidgets(status.name, (tester) async {
        await open(tester);
        await pushStatus(tester, status);

        expect(find.text(text), findsOneWidget);
        final needsAction =
            status == SyncStatus.accessNeeded ||
            status == SyncStatus.fileProblem;
        expect(
          find.text('Réessayer'),
          needsAction ? findsOneWidget : findsNothing,
        );
        expect(tester.widget<Badge>(badge.first).isLabelVisible, needsAction);
      });
    }
  });

  testWidgets('accessNeeded : Réessayer lance une synchro manuelle', (
    tester,
  ) async {
    await open(tester);
    await pushStatus(tester, SyncStatus.accessNeeded);
    expect(find.text('Réessayer'), findsOneWidget);
    expect(tester.widget<Badge>(badge.first).isLabelVisible, isTrue);

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(drive.fileCount, 1);
    expect(find.text('Synchronisé à l\'instant'), findsOneWidget);
    expect(find.text('Synchroniser'), findsOneWidget);
    expect(tester.widget<Badge>(badge.first).isLabelVisible, isFalse);
  });

  testWidgets('accès non accordé : Réessayer ouvre le consentement sur geste', (
    tester,
  ) async {
    await open(tester);
    drive.failNext = DriveFailure.notAuthorized;
    await tester.tap(button);
    await tester.pumpAndSettle();
    // Consentement accordé par le faux : la synchro réussit au second essai.
    expect(access.requestCalls, 1);
    expect(find.text('Synchronisé à l\'instant'), findsOneWidget);
  });

  testWidgets('échec manuel : l\'état suit, puis revient après succès', (
    tester,
  ) async {
    await open(tester);
    drive.failAlways = DriveFailure.offline;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(
      find.text('Hors-ligne — reprise au retour du réseau'),
      findsOneWidget,
    );

    drive.failAlways = null;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Synchronisé à l\'instant'), findsOneWidget);
  });

  testWidgets('sans compte : aucune tuile, aucune pastille visible', (
    tester,
  ) async {
    await open(tester, connected: false);

    expect(find.byKey(const Key('syncTile')), findsNothing);
    expect(tester.widget<Badge>(badge.first).isLabelVisible, isFalse);
    expect(subtitle, findsNothing);
  });
}

/// Accès au coordinateur de l'app montée.
class ProviderContainerHandle {
  ProviderContainerHandle(WidgetTester tester)
    : coordinator = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      ).read(autoSyncCoordinatorProvider);

  final AutoSyncCoordinator coordinator;
}
