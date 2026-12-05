import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../data/database/database_providers.dart';
import '../../../data/drive/drive_access.dart';
import '../../../data/drive/drive_client.dart';
import '../../../data/drive/google_drive_client.dart';
import '../../../data/snapshot/snapshot_exporter.dart';
import '../../../data/snapshot/snapshot_restorer.dart';
import 'backup_service.dart';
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

/// Sauvegarde manuelle (étape 6.3), ou `null` sans compte connecté : sans
/// compte, la sauvegarde est inactive et invisible (règle de l'étape 5.3).
final backupServiceProvider = Provider<BackupService?>((ref) {
  final account = ref.watch(googleAccountProvider).value;
  final client = ref.watch(driveClientProvider);
  if (account == null || client == null) return null;
  return BackupService(
    client: client,
    access: ref.watch(driveAccessProvider),
    exporter: ref.watch(snapshotExporterProvider),
    store: BackupStateStore(ref.watch(appDatabaseProvider)),
    accountId: account.id,
  );
});

/// Dernière sauvegarde réussie de ce compte sur cet appareil, ou `null`.
/// À invalider après chaque sauvegarde.
final backupLastProvider = FutureProvider.autoDispose<BackupState?>((ref) {
  final service = ref.watch(backupServiceProvider);
  return service?.lastBackup() ?? Future.value();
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
  );
});

/// Dernière synchro réussie de ce compte sur cet appareil, ou `null`.
/// À invalider après chaque synchro.
final syncLastProvider = FutureProvider.autoDispose<BackupState?>((ref) {
  final service = ref.watch(syncServiceProvider);
  return service?.lastSync() ?? Future.value();
});
