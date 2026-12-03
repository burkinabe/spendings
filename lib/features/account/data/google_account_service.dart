import '../../../data/drive/drive_access.dart';
import '../domain/google_account.dart';

/// Connexion au compte Google (D2 de l'étape 5.2). L'interface est la seule
/// chose que l'interface utilisateur connaît ; le plugin est isolé dans
/// `PluginGoogleAccountService`, un faux le remplace dans les tests.
abstract interface class GoogleAccountService {
  /// Connexion possible sur cette plateforme (Android et iOS).
  bool get isSupported;

  /// Autorisation Google du compte connecté, pour Drive ; `null` sans compte
  /// connecté (étape 6.1).
  DriveAuthorizationBackend? get driveAuthorization;

  /// Compte courant (`null` si non connecté), puis chaque changement.
  Stream<GoogleAccount?> watch();

  /// Reconnexion sans fenêtre ; `null` si impossible. Ne lève jamais : un
  /// échec silencieux veut dire « non connecté » (D4, D8).
  Future<GoogleAccount?> signInSilently();

  /// Connexion avec le sélecteur de compte Google.
  ///
  /// Lève [GoogleAccountException] en cas d'échec ou d'annulation.
  Future<GoogleAccount> signIn();

  /// Déconnexion, sans toucher aux données locales ni révoquer l'accès (D5).
  Future<void> signOut();
}
