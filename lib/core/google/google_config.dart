/// Identifiants OAuth publics du projet Google Cloud `spendings-516512`
/// (D1 de l'étape 5.2). Ce ne sont pas des secrets : voir
/// `docs/google-cloud-setup.md`.
abstract final class GoogleConfig {
  /// Client Web, utilisé comme identifiant serveur par `google_sign_in` 7
  /// sur Android (requis pour l'authentification).
  static const serverClientId =
      '787632474275-1jvaplpvme5npvjv05tdd0vhfifosi1g.apps.googleusercontent.com';

  /// Client iOS. Lu aussi depuis `GIDClientID` dans `Info.plist` ; passé
  /// explicitement pour ne pas dépendre de cette seule source.
  static const iosClientId =
      '787632474275-065gp87ejqkmlnfhk0eoo767hg9sj8uc.apps.googleusercontent.com';
}
