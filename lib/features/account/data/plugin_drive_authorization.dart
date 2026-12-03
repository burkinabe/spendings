import 'package:google_sign_in/google_sign_in.dart';

import '../../../data/drive/drive_access.dart';
import '../../../data/drive/drive_exception.dart';

/// Traduit une erreur d'autorisation du plugin en [DriveException] (D5 de
/// l'étape 6.1). Aucun texte brut du plugin n'est conservé.
DriveException driveExceptionFromAuthorizationError(Object error) {
  if (error is DriveException) return error;
  final description = error is GoogleSignInException
      ? error.description
      : error.toString();
  if (_looksLikeNetwork(description)) {
    return const DriveException(DriveFailure.offline);
  }
  if (error is GoogleSignInException) {
    return DriveException(switch (error.code) {
      GoogleSignInExceptionCode.canceled ||
      GoogleSignInExceptionCode.interrupted ||
      GoogleSignInExceptionCode.uiUnavailable ||
      GoogleSignInExceptionCode.userMismatch => DriveFailure.notAuthorized,
      _ => DriveFailure.other,
    });
  }
  return const DriveException(DriveFailure.other);
}

bool _looksLikeNetwork(String? text) {
  if (text == null) return false;
  final lower = text.toLowerCase();
  return lower.contains('network') ||
      lower.contains('socket') ||
      lower.contains('unreachable') ||
      lower.contains('timeout');
}

/// `true` si [error] veut dire « l'utilisateur n'a pas accordé l'accès »
/// (fenêtre fermée ou refus), donc sans erreur à signaler.
bool isAuthorizationDeclined(Object error) =>
    error is GoogleSignInException &&
    (error.code == GoogleSignInExceptionCode.canceled ||
        error.code == GoogleSignInExceptionCode.interrupted ||
        error.code == GoogleSignInExceptionCode.uiUnavailable);

/// Autorisation Drive sur le client d'autorisation d'un compte
/// `google_sign_in` 7. Seul le scope `drive.appdata` est demandé.
class PluginDriveAuthorization implements DriveAuthorizationBackend {
  PluginDriveAuthorization(this._client);

  final GoogleSignInAuthorizationClient _client;

  static const _scopes = [driveAppDataScope];

  @override
  Future<String?> tokenWithoutPrompt() async {
    try {
      final authorization = await _client.authorizationForScopes(_scopes);
      return authorization?.accessToken;
    } on Object catch (error) {
      throw driveExceptionFromAuthorizationError(error);
    }
  }

  @override
  Future<String?> tokenWithPrompt() async {
    try {
      return (await _client.authorizeScopes(_scopes)).accessToken;
    } on Object catch (error) {
      if (isAuthorizationDeclined(error)) return null;
      throw driveExceptionFromAuthorizationError(error);
    }
  }

  @override
  Future<void> clearToken(String token) async {
    try {
      await _client.clearAuthorizationToken(accessToken: token);
    } on Object {
      // Le jeton sera simplement redemandé ; rien à signaler.
    }
  }
}
