import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/clock.dart';
import '../../../data/database/database_providers.dart';
import '../../../data/drive/drive_access.dart';
import '../../../data/drive/drive_client.dart';
import '../../../data/drive/google_drive_client.dart';
import '../../../data/snapshot/snapshot_exporter.dart';
import '../../../data/snapshot/snapshot_restorer.dart';
import 'auto_sync_coordinator.dart';
import 'backup_state.dart';
import 'google_account_providers.dart';
import 'restore_service.dart';
import 'sync_service.dart';

/// Client HTTP des appels Drive ; un faux le remplace dans les tests.
final driveHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Source du jeton d'accès Drive du compte connecté (D4 de l'étape 6.1).
///
/// Sans compte connecté, elle répond « non autorisé » sans rien demander ;
/// seul `requestAccess()` ouvre l'écran de consentement, sur un geste
/// explicite de l'utilisateur.
final driveAccessProvider = Provider<DriveAccessTokenSource>((ref) {
  final service = ref.watch(googleAccountServiceProvider);
  return DriveAccess(() => service.driveAuthorization);
});

/// Client Drive, ou `null` quand aucun compte n'est connecté (D7 de l'étape
/// 6.1, règle de l'étape 5.3) : sans compte, les fonctions Drive sont
/// inactives et ne sont jamais une erreur.
final driveClientProvider = Provider<DriveClient?>((ref) {
  final account = ref.watch(googleAccountProvider).value;
  if (account == null) return null;
  return GoogleDriveClient(
    access: ref.watch(driveAccessProvider),
    httpClient: ref.watch(driveHttpClientProvider),
  );
});

/// Restauration depuis Drive (étape 6.4), ou `null` sans compte connecté.
final restoreServiceProvider = Provider<RestoreService?>((ref) {
  final account = ref.watch(googleAccountProvider).value;
  final client = ref.watch(driveClientProvider);
  if (account == null || client == null) return null;
  final db = ref.watch(appDatabaseProvider);
  return RestoreService(
    client: client,
    access: ref.watch(driveAccessProvider),
    restorer: SnapshotRestorer(db),
    store: BackupStateStore(db),
    accountId: account.id,
  );
});

/// Faut-il inviter à restaurer ? Vérification silencieuse (aucune fenêtre,
/// jamais d'erreur) : appareil sans donnée saisie et sauvegarde disponible.
/// À invalider après une sauvegarde ou une restauration.
final restoreAvailableProvider = FutureProvider.autoDispose<bool>(
  (ref) async =>
      await ref.watch(restoreServiceProvider)?.restoreAvailable() ?? false,
);

/// Synchro manuelle (étape 6.6), ou `null` sans compte connecté : sans
/// compte, la synchro est inactive et invisible (règle de l'étape 5.3).
final syncServiceProvider = Provider<SyncService?>((ref) {
  final account = ref.watch(googleAccountProvider).value;
  final client = ref.watch(driveClientProvider);
  if (account == null || client == null) return null;
  final db = ref.watch(appDatabaseProvider);
  return SyncService(
    client: client,
    access: ref.watch(driveAccessProvider),
    exporter: ref.watch(snapshotExporterProvider),
    restorer: SnapshotRestorer(db),
    store: BackupStateStore(db),
    accountId: account.id,
    now: ref.watch(clockProvider),
  );
});

/// Dernière synchro réussie de ce compte sur cet appareil, ou `null`.
/// À invalider après chaque synchro.
final syncLastProvider = FutureProvider.autoDispose<BackupState?>((ref) {
  final service = ref.watch(syncServiceProvider);
  return service?.lastSync() ?? Future.value();
});

/// Synchro automatique coupée par l'utilisateur ? (étape 6.7, D2) En direct.
final autoSyncOffProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(appDatabaseProvider)
      .watchMeta(BackupStateStore.autoSyncOffKey)
      .map((value) => value == '1'),
);

/// La synchro automatique doit-elle tourner ? Compte connecté, une première
/// synchro réussie, interrupteur non coupé (étape 6.7, D2).
final autoSyncActiveProvider = Provider<bool>((ref) {
  final connected = ref.watch(syncServiceProvider) != null;
  final synced = ref.watch(syncLastProvider).value != null;
  final off = ref.watch(autoSyncOffProvider).value ?? false;
  return connected && synced && !off;
});

/// Coordinateur de la synchro automatique (étape 6.7). Il lit le service au
/// moment de chaque synchro : il survit aux changements de compte.
final autoSyncCoordinatorProvider = Provider<AutoSyncCoordinator>((ref) {
  final coordinator = AutoSyncCoordinator(
    sync: () async =>
        await ref.read(syncServiceProvider)?.sync(interactive: false) ??
        SyncOutcome.accessDenied,
    currentFingerprint: () async =>
        await ref.read(syncServiceProvider)?.currentFingerprint() ?? '',
    lastFingerprint: () async =>
        ref.read(syncServiceProvider)?.lastFingerprint() ?? Future.value(),
    onFinished: () => ref.invalidate(syncLastProvider),
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

/// État de la synchro en direct (étape 6.8, D1) ; `synced` tant que rien n'a
/// été tenté.
final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final coordinator = ref.watch(autoSyncCoordinatorProvider);
  final controller = StreamController<SyncStatus>();
  final subscription = coordinator.statusChanges.listen(controller.add);
  controller.add(coordinator.status);
  ref.onDispose(() {
    unawaited(subscription.cancel());
    unawaited(controller.close());
  });
  return controller.stream;
});

/// Tic d'une minute pour rafraîchir « il y a X min » (étape 6.8, D4). Lié à
/// l'écran : le minuteur s'arrête quand plus rien n'écoute.
final minuteTickProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now()),
);
