/// Cause d'un échec de lecture d'un snapshot (D5 de l'étape 6.2).
enum SnapshotFailure {
  /// Octets illisibles : pas du JSON, champ manquant ou de mauvais type.
  invalid,

  /// `schemaVersion` absent, inférieur à 1 ou plus récent que la version
  /// connue de cette application.
  unsupportedVersion,
}

/// Échec de lecture d'un snapshot. Ne porte que le type d'échec : jamais un
/// extrait du contenu, qui contient des données personnelles (D6).
class SnapshotException implements Exception {
  const SnapshotException(this.failure);

  final SnapshotFailure failure;

  @override
  String toString() => 'SnapshotException(${failure.name})';
}
