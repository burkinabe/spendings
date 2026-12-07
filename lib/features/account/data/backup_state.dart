import '../../../data/database/app_database.dart';

/// Dernière sauvegarde réussie de cet appareil (D3 de l'étape 6.3).
class BackupState {
  const BackupState({
    required this.accountId,
    required this.revision,
    required this.savedAt,
  });

  /// Compte Google pour lequel la sauvegarde a été faite.
  final String accountId;

  /// Révision Drive du fichier juste après la sauvegarde.
  final String revision;

  /// Instant de la sauvegarde (UTC).
  final DateTime savedAt;

  @override
  bool operator ==(Object other) =>
      other is BackupState &&
      other.accountId == accountId &&
      other.revision == revision &&
      other.savedAt == savedAt;

  @override
  int get hashCode => Object.hash(accountId, revision, savedAt);
}

/// Mémoire locale de la dernière sauvegarde, dans `app_meta` : propre à
/// l'appareil, jamais incluse dans le snapshot, sans table ni migration.
class BackupStateStore {
  BackupStateStore(this._db);

  final AppDatabase _db;

  static const accountKey = 'backup_account_id';
  static const revisionKey = 'backup_revision';
  static const savedAtKey = 'backup_saved_at';

  /// Dernière sauvegarde, ou `null` si aucune ou si les valeurs sont
  /// incomplètes ou illisibles (traité comme « jamais sauvegardé »).
  Future<BackupState?> read() async {
    final accountId = await _db.readMeta(accountKey);
    final revision = await _db.readMeta(revisionKey);
    final savedAt = DateTime.tryParse(await _db.readMeta(savedAtKey) ?? '');
    if (accountId == null ||
        revision == null ||
        revision.isEmpty ||
        savedAt == null) {
      return null;
    }
    return BackupState(
      accountId: accountId,
      revision: revision,
      savedAt: savedAt.toUtc(),
    );
  }

  Future<void> write(BackupState state, {String? fingerprint}) =>
      _db.transaction(() async {
        await _db.writeMeta(accountKey, state.accountId);
        await _db.writeMeta(revisionKey, state.revision);
        await _db.writeMeta(
          savedAtKey,
          state.savedAt.toUtc().toIso8601String(),
        );
        if (fingerprint != null) {
          await _db.writeMeta(fingerprintAccountKey, state.accountId);
          await _db.writeMeta(fingerprintKey, fingerprint);
        }
      });

  static const fingerprintKey = 'sync_fingerprint';
  static const fingerprintAccountKey = 'sync_fingerprint_account';
  static const autoSyncOffKey = 'auto_sync_off';

  /// Empreinte du contenu au moment de la dernière synchro réussie **de ce
  /// compte** (étape 6.7, D5), sinon `null`.
  Future<String?> readFingerprint(String accountId) async {
    if (await _db.readMeta(fingerprintAccountKey) != accountId) return null;
    return _db.readMeta(fingerprintKey);
  }

  /// Synchro automatique coupée par l'utilisateur ? (étape 6.7, D2). Absent =
  /// activée.
  Future<bool> isAutoSyncOff() async =>
      await _db.readMeta(autoSyncOffKey) == '1';

  Future<void> setAutoSyncOff(bool off) =>
      _db.writeMeta(autoSyncOffKey, off ? '1' : '0');
}
