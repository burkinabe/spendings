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

  Future<void> write(BackupState state) => _db.transaction(() async {
    await _db.writeMeta(accountKey, state.accountId);
    await _db.writeMeta(revisionKey, state.revision);
    await _db.writeMeta(savedAtKey, state.savedAt.toUtc().toIso8601String());
  });
}
