/// Compte Google connecté (D4 de l'étape 5.2). Gardé en mémoire seulement :
/// ni la base, ni `app_meta`, ni les jetons ne le conservent.
class GoogleAccount {
  const GoogleAccount({
    required this.id,
    required this.email,
    this.displayName,
    this.photoUrl,
  });

  final String id;
  final String email;
  final String? displayName;
  final String? photoUrl;

  @override
  bool operator ==(Object other) =>
      other is GoogleAccount &&
      other.id == id &&
      other.email == email &&
      other.displayName == displayName &&
      other.photoUrl == photoUrl;

  @override
  int get hashCode => Object.hash(id, email, displayName, photoUrl);
}

/// Cause d'un échec de connexion (D6).
enum GoogleAccountFailure {
  /// L'utilisateur a fermé le sélecteur : rien à afficher.
  cancelled,

  /// Pas de réseau.
  network,

  /// Package, SHA-1 ou identifiants client incorrects (`DEVELOPER_ERROR`).
  configuration,

  /// Toute autre erreur.
  other,
}

/// Échec de connexion, sans texte brut du plugin (D6).
class GoogleAccountException implements Exception {
  const GoogleAccountException(this.failure);

  final GoogleAccountFailure failure;

  @override
  String toString() => 'GoogleAccountException(${failure.name})';
}
