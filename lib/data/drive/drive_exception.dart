/// Cause d'un échec d'une opération Drive (D5 de l'étape 6.1).
enum DriveFailure {
  /// Pas de compte, scope `drive.appdata` non accordé, ou jeton refusé.
  notAuthorized,

  /// Pas de réseau ou serveur injoignable.
  offline,

  /// Le fichier n'existe pas (ou plus).
  notFound,

  /// Le fichier a changé sur Drive depuis la version attendue.
  modifiedElsewhere,

  /// Quota Drive ou limite de requêtes dépassés.
  quota,

  /// Toute autre erreur.
  other,
}

/// Échec d'une opération Drive. Ne porte que le type d'échec : ni texte brut
/// de l'API, ni identifiant, ni contenu de fichier (D5).
class DriveException implements Exception {
  const DriveException(this.failure);

  final DriveFailure failure;

  @override
  String toString() => 'DriveException(${failure.name})';
}
