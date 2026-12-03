import '../../../data/drive/drive_access.dart';
import '../../../data/drive/drive_client.dart';
import '../../../data/drive/drive_exception.dart';
import '../../../data/snapshot/snapshot.dart';
import '../../../data/snapshot/snapshot_exporter.dart';
import 'backup_state.dart';

/// Issue d'une demande de sauvegarde (les échecs Drive restent des
/// `DriveException`).
enum BackupOutcome {
  /// Le snapshot est sur Drive et la sauvegarde est mémorisée.
  saved,

  /// Un fichier existe déjà et n'est pas celui que cet appareil a envoyé en
  /// dernier : rien n'a été écrit, l'utilisateur doit confirmer (D2).
  confirmationRequired,

  /// L'utilisateur a refusé ou fermé l'écran de consentement Drive : rien
  /// n'a été envoyé (D4).
  accessDenied,
}

/// Sauvegarde manuelle du snapshot dans `appDataFolder` (étape 6.3).
///
/// Écrase le fichier distant, mais jamais sans que l'appareil sache ce qu'il
/// remplace : voir [backup] (D2). Le snapshot ne passe que par la mémoire ;
/// il n'est ni journalisé ni affiché (D6).
class BackupService {
  BackupService({
    required this._client,
    required this._access,
    required this._exporter,
    required this._store,
    required this._accountId,
    this.fileName = snapshotFileName,
  });

  final DriveClient _client;
  final DriveAccessTokenSource _access;
  final SnapshotExporter _exporter;
  final BackupStateStore _store;
  final String _accountId;

  /// Nom du fichier distant ; ne change que pour l'essai réel manuel, qui
  /// ne doit pas toucher la vraie sauvegarde.
  final String fileName;

  /// Dernière sauvegarde réussie **pour ce compte**, sinon `null`.
  Future<BackupState?> lastBackup() async {
    final state = await _store.read();
    return state != null && state.accountId == _accountId ? state : null;
  }

  /// Téléverse le snapshot.
  ///
  /// - Pas de fichier distant : création.
  /// - Version distante égale à celle mémorisée pour ce compte : mise à jour
  ///   avec verrou.
  /// - Autre version, ou jamais sauvegardé alors qu'un fichier existe, ou
  ///   fichier modifié pendant l'envoi : [BackupOutcome.confirmationRequired]
  ///   sans rien écrire, sauf si [confirmOverwrite] est vrai.
  ///
  /// Si l'accès Drive n'est pas accordé, ouvre **une fois** l'écran de
  /// consentement (cet appel est le geste explicite de l'utilisateur, D4) ;
  /// refus = [BackupOutcome.accessDenied], sinon un seul nouvel essai.
  ///
  /// Lève [DriveException] pour tout échec Drive ; rien n'est mémorisé dans
  /// ce cas.
  Future<BackupOutcome> backup({bool confirmOverwrite = false}) async {
    try {
      return await _upload(confirmOverwrite);
    } on DriveException catch (error) {
      if (error.failure != DriveFailure.notAuthorized) rethrow;
      if (!await _access.requestAccess()) return BackupOutcome.accessDenied;
      return _upload(confirmOverwrite);
    }
  }

  Future<BackupOutcome> _upload(bool confirmOverwrite) async {
    final snapshot = await _exporter.export();
    final bytes = snapshot.toBytes();

    final remote = await _client.findByName(fileName);
    final int version;
    if (remote == null) {
      version = (await _client.create(fileName, bytes)).version;
    } else {
      final last = await lastBackup();
      final known = last != null && last.version == remote.version;
      if (!known && !confirmOverwrite) {
        return BackupOutcome.confirmationRequired;
      }
      try {
        version = (await _client.update(
          remote.id,
          bytes,
          expectedVersion: remote.version,
        )).version;
      } on DriveException catch (error) {
        if (error.failure == DriveFailure.modifiedElsewhere) {
          return BackupOutcome.confirmationRequired;
        }
        rethrow;
      }
    }

    await _store.write(
      BackupState(
        accountId: _accountId,
        version: version,
        savedAt: snapshot.exportedAt,
      ),
    );
    return BackupOutcome.saved;
  }
}
