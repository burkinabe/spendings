import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Résultat d'une demande d'authentification (D2 de l'étape 7.5).
enum AuthOutcome {
  /// L'utilisateur s'est authentifié.
  success,

  /// Annulée, échouée ou interrompue : l'app reste verrouillée.
  cancelled,

  /// Aucun écran de verrouillage ni biométrie configurés sur l'appareil
  /// (D6).
  unavailable,
}

/// Ce que l'app demande à l'écran de verrouillage d'Android : biométrie ou
/// identifiants de l'appareil. Aucun secret n'est stocké par l'app.
///
/// Interface mince pour remplacer le plugin par un faux dans les tests.
abstract interface class AppAuthenticator {
  /// Plateforme avec écran de verrouillage ; sinon la tuile est masquée.
  bool get supported;

  /// L'appareil peut authentifier (biométrie ou identifiants de l'appareil).
  Future<bool> isAvailable();

  /// Ouvre l'invite système ; [reason] est le texte affiché (traduit).
  Future<AuthOutcome> authenticate(String reason);
}

/// Plateforme sans verrouillage (tests, bureau, web) : la fonctionnalité
/// est alors indisponible.
class UnsupportedAppAuthenticator implements AppAuthenticator {
  const UnsupportedAppAuthenticator();

  @override
  bool get supported => false;

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<AuthOutcome> authenticate(String reason) async =>
      AuthOutcome.unavailable;
}

/// Adaptateur de `local_auth` (Android et iOS) avec repli sur les
/// identifiants de l'appareil (`biometricOnly: false`).
class LocalAuthAuthenticator implements AppAuthenticator {
  LocalAuthAuthenticator({LocalAuthentication? plugin})
    : _plugin = plugin ?? LocalAuthentication();

  final LocalAuthentication _plugin;

  @override
  bool get supported => true;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _plugin.isDeviceSupported();
    } on Exception {
      return false;
    }
  }

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    try {
      final ok = await _plugin.authenticate(localizedReason: reason);
      return ok ? AuthOutcome.success : AuthOutcome.cancelled;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware => AuthOutcome.unavailable,
        _ => AuthOutcome.cancelled,
      };
    } on Exception {
      return AuthOutcome.cancelled;
    }
  }
}

/// L'authentificateur de la plateforme : seulement sur Android et iOS ;
/// les tests le remplacent.
final appAuthenticatorProvider = Provider<AppAuthenticator>((ref) {
  final supported =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  return supported
      ? LocalAuthAuthenticator()
      : const UnsupportedAppAuthenticator();
});
