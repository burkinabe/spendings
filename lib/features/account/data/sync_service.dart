import '../../../data/drive/drive_access.dart';
import '../../../data/drive/drive_client.dart';
import '../../../data/drive/drive_exception.dart';
import '../../../data/snapshot/snapshot.dart';
import '../../../data/snapshot/snapshot_exporter.dart';
import '../../../data/snapshot/snapshot_fingerprint.dart';
import '../../../data/snapshot/snapshot_merge.dart';
import '../../../data/snapshot/snapshot_purge.dart';
import '../../../data/snapshot/snapshot_restorer.dart';
import '../../../data/snapshot/snapshot_validation.dart';
import 'backup_state.dart';

/// Issue d'une demande de synchro (les échecs Drive restent des
/// `DriveException`, les snapshots illisibles des `SnapshotException`).
enum SyncOutcome {
  /// Drive et la base locale contiennent les mêmes données fusionnées.
  synced,

  /// Le fichier a changé à chaque tentative : rien n'a été modifié en local,
  /// l'utilisateur peut réessayer (D1).
  retryLater,

  /// L'utilisateur a refusé ou fermé l'écran de consentement Drive : rien
  /// n'a été lu ni écrit.
  accessDenied,
}

/// Synchro manuelle avec verrou optimiste (étape 6.6) : télécharger →
/// fusionner → téléverser → écrire en local.
///
/// Remplace la sauvegarde 6.3 : la fusion (6.5) tient lieu de confirmation
/// d'écrasement. Le snapshot ne passe que par la mémoire ; il n'est ni
/// journalisé ni affiché (D5).
class SyncService {
  SyncService({
    required this._client,
    required this._access,
    required this._exporter,
    required this._restorer,
    required this._store,
    required this._accountId,
    this.fileName = snapshotFileName,
    this.maxAttempts = 3,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DriveClient _client;
  final DriveAccessTokenSource _access;
  final SnapshotExporter _exporter;
  final SnapshotRestorer _restorer;
  final BackupStateStore _store;
  final String _accountId;
  final DateTime Function() _now;

  /// Nom du fichier distant ; ne change que pour l'essai réel manuel.
  final String fileName;

  /// Nombre de tentatives quand le fichier change pendant l'envoi (D1).
  final int maxAttempts;

  /// Dernière synchro réussie **pour ce compte**, sinon `null`.
  Future<BackupState?> lastSync() async {
    final state = await _store.read();
    return state != null && state.accountId == _accountId ? state : null;
  }

  /// Empreinte du contenu local actuel (étape 6.7, D5).
  Future<String> currentFingerprint() async =>
      snapshotFingerprint(await _exporter.export());

  /// Empreinte du contenu à la dernière synchro réussie de ce compte.
  Future<String?> lastFingerprint() => _store.readFingerprint(_accountId);

  /// Synchronise la base locale avec le fichier Drive.
  ///
  /// - Pas de fichier distant : création.
  /// - Sinon : lecture, contrôle, fusion, envoi avec verrou (`expectedRevision`),
  ///   puis écriture locale (qui re-fusionne la base courante, D2). Si le
  ///   fichier change pendant l'envoi : nouvelle lecture et nouvelle fusion,
  ///   [maxAttempts] fois au total, puis [SyncOutcome.retryLater].
  ///
  /// Si l'accès Drive n'est pas accordé et que [interactive] est vrai, ouvre
  /// **une fois** l'écran de consentement (cet appel est le geste explicite
  /// de l'utilisateur) ; refus = [SyncOutcome.accessDenied], sinon un seul
  /// nouvel essai. En mode non interactif (synchro automatique, étape 6.7,
  /// D3), l'accès non accordé donne [SyncOutcome.accessDenied] sans ouvrir
  /// aucune fenêtre.
  ///
  /// Lève [DriveException] ou `SnapshotException` pour tout échec ; ni la
  /// base ni l'état mémorisé ne changent dans ce cas (D3).
  Future<SyncOutcome> sync({bool interactive = true}) async {
    try {
      return await _cycle();
    } on DriveException catch (error) {
      if (error.failure != DriveFailure.notAuthorized) rethrow;
      if (!interactive || !await _access.requestAccess()) {
        return SyncOutcome.accessDenied;
      }
      return _cycle();
    }
  }

  Future<SyncOutcome> _cycle() async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final remote = await _client.findByName(fileName);

      // Les tombstones de plus de 90 jours sont retirés du fichier et de la
      // base à chaque synchro (étape 6.9, D4).
      final now = _now();

      if (remote == null) {
        final local = await _exporter.export();
        final purged = purgeTombstones(local, now: now);
        final created = await _client.create(fileName, purged.toBytes());
        if (purged != local) await _restorer.applyMerged(purged, now: now);
        await _remember(created.revision, purged);
        return SyncOutcome.synced;
      }

      final theirs = Snapshot.fromBytes(await _client.read(remote.id))
        ..validate();
      final merged = purgeTombstones(
        mergeSnapshots(await _exporter.export(), theirs),
        now: now,
      );

      final String revision;
      try {
        revision = (await _client.update(
          remote.id,
          merged.toBytes(),
          expectedRevision: remote.revision,
        )).revision;
      } on DriveException catch (error) {
        if (error.failure == DriveFailure.modifiedElsewhere) continue;
        rethrow;
      }

      await _restorer.applyMerged(merged, now: now);
      await _remember(revision, merged);
      return SyncOutcome.synced;
    }
    return SyncOutcome.retryLater;
  }

  Future<void> _remember(String revision, Snapshot snapshot) => _store.write(
    BackupState(
      accountId: _accountId,
      revision: revision,
      savedAt: snapshot.exportedAt,
    ),
    fingerprint: snapshotFingerprint(snapshot),
  );
}
