import 'package:spendings/features/app_lock/data/app_authenticator.dart';

/// Faux authentificateur : les résultats sont pilotés par le test.
class FakeAppAuthenticator implements AppAuthenticator {
  FakeAppAuthenticator({this.available = true, this.outcome});

  bool available;

  @override
  bool get supported => true;

  /// Résultat imposé ; par défaut : réussite si disponible, sinon
  /// indisponible.
  AuthOutcome? outcome;

  /// Raisons reçues, dans l'ordre des invites.
  final reasons = <String>[];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    reasons.add(reason);
    return outcome ??
        (available ? AuthOutcome.success : AuthOutcome.unavailable);
  }
}
