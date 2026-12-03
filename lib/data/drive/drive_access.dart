import 'drive_exception.dart';

/// Seul scope demandé à Google pour Drive : le dossier caché de l'app
/// (D1 de l'étape 6.1).
const driveAppDataScope = 'https://www.googleapis.com/auth/drive.appdata';

/// Accès bas niveau à l'autorisation Google du compte connecté. Isolé pour
/// que la logique de [DriveAccess] soit testable sans le plugin.
abstract interface class DriveAuthorizationBackend {
  /// Jeton d'accès déjà autorisé, **sans aucune fenêtre** ; `null` si le
  /// scope n'est pas encore accordé. Lève `DriveException` en cas d'échec.
  Future<String?> tokenWithoutPrompt();

  /// Jeton d'accès, avec écran de consentement si besoin ; `null` si
  /// l'utilisateur refuse ou ferme l'écran. À n'appeler que sur un geste
  /// explicite de l'utilisateur (D4).
  Future<String?> tokenWithPrompt();

  /// Retire [token] du cache d'autorisation (jeton refusé par Drive).
  Future<void> clearToken(String token);
}

/// Source du jeton d'accès Drive pour le client (D4 de l'étape 6.1).
abstract interface class DriveAccessTokenSource {
  /// Jeton d'accès, sans fenêtre. `DriveFailure.notAuthorized` si le scope
  /// n'est pas accordé ou s'il n'y a pas de compte connecté.
  Future<String> accessToken();

  /// Nouveau jeton après un refus de Drive pour [rejectedToken] : le retire
  /// du cache puis en redemande un, sans fenêtre.
  Future<String> refreshToken(String rejectedToken);

  /// Demande l'accès à Drive avec l'écran de consentement ; `true` si
  /// accordé. Geste explicite de l'utilisateur uniquement.
  Future<bool> requestAccess();
}

/// [DriveAccessTokenSource] sur un [DriveAuthorizationBackend], qui peut ne
/// pas exister (aucun compte connecté : l'absence de compte n'est pas une
/// erreur, règle de l'étape 5.3).
class DriveAccess implements DriveAccessTokenSource {
  DriveAccess(this._backend);

  final DriveAuthorizationBackend? Function() _backend;

  static const _notAuthorized = DriveException(DriveFailure.notAuthorized);

  @override
  Future<String> accessToken() async {
    final backend = _backend();
    if (backend == null) throw _notAuthorized;
    final token = await backend.tokenWithoutPrompt();
    if (token == null) throw _notAuthorized;
    return token;
  }

  @override
  Future<String> refreshToken(String rejectedToken) async {
    final backend = _backend();
    if (backend == null) throw _notAuthorized;
    await backend.clearToken(rejectedToken);
    final token = await backend.tokenWithoutPrompt();
    if (token == null || token == rejectedToken) throw _notAuthorized;
    return token;
  }

  @override
  Future<bool> requestAccess() async {
    final backend = _backend();
    if (backend == null) return false;
    return await backend.tokenWithPrompt() != null;
  }
}
