import '../../../data/drive/drive_access.dart';
import '../../../data/drive/drive_client.dart';
import '../../../data/drive/drive_exception.dart';
import '../../../data/snapshot/snapshot.dart';
import '../../../data/snapshot/snapshot_restorer.dart';
import '../../../data/snapshot/snapshot_validation.dart';
import 'backup_state.dart';

/// Issue d'une demande de restauration (les échecs Drive restent des
/// `DriveException`, les snapshots illisibles des `SnapshotException`).
enum RestoreOutcome {
  /// Les données de l'appareil sont maintenant celles du snapshot.
  restored,

  /// Aucun fichier de sauvegarde sur Drive pour ce compte.
  noBackup,

  /// L'appareil contient déjà des données saisies : rien n'a été écrit,
  /// l'utilisateur doit confirmer leur remplacement (D2).
  confirmationRequired,

  /// L'utilisateur a refusé ou fermé l'écran de consentement Drive : rien
  /// n'a été lu ni écrit (D5).
  accessDenied,
}

/// Restauration depuis Drive (étape 6.4) : cherche `spendings-snapshot.json`,
/// le lit, le contrôle en entier, puis remplace les données locales en une
/// transaction. Le snapshot ne passe que par la mémoire (D9).
class RestoreService {
  RestoreService({
    required this._client,
    required this._access,
    required this._restorer,
    required this._store,
    required this._accountId,
    this.fileName = snapshotFileName,
  });

  final DriveClient _client;
  final DriveAccessTokenSource _access;
  final SnapshotRestorer _restorer;
  final BackupStateStore _store;
  final String _accountId;

  /// Nom du fichier distant ; ne change que pour l'essai réel manuel.
  final String fileName;

  /// Invitation à restaurer (D1) : l'appareil n'a aucune donnée saisie **et**
  /// une sauvegarde existe sur Drive.
  ///
  /// Vérification **silencieuse** : aucune fenêtre, jamais d'erreur. Sans
  /// accès déjà accordé, hors-ligne ou en échec, la réponse est `false`.
  Future<bool> restoreAvailable() async {
    try {
      if (await _restorer.hasUserData()) return false;
      return await _client.findByName(fileName) != null;
    } on Object {
      return false;
    }
  }

  /// Restaure la sauvegarde Drive.
  ///
  /// - Pas de fichier : [RestoreOutcome.noBackup].
  /// - Fichier illisible, incohérent ou d'une version trop récente :
  ///   `SnapshotException`, rien n'est écrit.
  /// - L'appareil a des données saisies et [confirmOverwrite] est faux :
  ///   [RestoreOutcome.confirmationRequired], rien n'est écrit.
  ///
  /// Si l'accès Drive n'est pas accordé, ouvre **une fois** l'écran de
  /// consentement (cet appel est le geste de l'utilisateur, D5) ; refus =
  /// [RestoreOutcome.accessDenied], sinon un seul nouvel essai.
  ///
  /// Après succès, la révision du fichier est mémorisée : la prochaine
  /// sauvegarde se fait sans confirmation inutile (D4).
  Future<RestoreOutcome> restore({bool confirmOverwrite = false}) async {
    try {
      return await _download(confirmOverwrite);
    } on DriveException catch (error) {
      if (error.failure != DriveFailure.notAuthorized) rethrow;
      if (!await _access.requestAccess()) return RestoreOutcome.accessDenied;
      return _download(confirmOverwrite);
    }
  }

  Future<RestoreOutcome> _download(bool confirmOverwrite) async {
    final remote = await _client.findByName(fileName);
    if (remote == null) return RestoreOutcome.noBackup;

    final snapshot = Snapshot.fromBytes(await _client.read(remote.id))
      ..validate();

    if (!confirmOverwrite && await _restorer.hasUserData()) {
      return RestoreOutcome.confirmationRequired;
    }

    await _restorer.apply(snapshot);
    await _store.write(
      BackupState(
        accountId: _accountId,
        revision: remote.revision,
        savedAt: remote.modifiedTime,
      ),
    );
    return RestoreOutcome.restored;
  }
}
