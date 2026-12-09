import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:spendings/features/app_lock/data/app_authenticator.dart';

class _FakePlugin implements LocalAuthentication {
  _FakePlugin({this.result = true, this.error, this.supported = true});

  final bool result;
  final Object? error;
  final bool supported;
  String? reason;

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<Object?> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    reason = localizedReason;
    if (error != null) throw error!;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

LocalAuthException _error(LocalAuthExceptionCode code) =>
    LocalAuthException(code: code);

void main() {
  Future<AuthOutcome> run(_FakePlugin plugin) =>
      LocalAuthAuthenticator(plugin: plugin).authenticate('Raison');

  test('réussite et raison transmise', () async {
    final plugin = _FakePlugin();
    expect(await run(plugin), AuthOutcome.success);
    expect(plugin.reason, 'Raison');
  });

  test('refus : annulée', () async {
    expect(await run(_FakePlugin(result: false)), AuthOutcome.cancelled);
  });

  test('annulation par l’utilisateur : annulée', () async {
    final plugin = _FakePlugin(
      error: _error(LocalAuthExceptionCode.userCanceled),
    );
    expect(await run(plugin), AuthOutcome.cancelled);
  });

  test('aucun identifiant ni biométrie : indisponible', () async {
    for (final code in [
      LocalAuthExceptionCode.noCredentialsSet,
      LocalAuthExceptionCode.noBiometricsEnrolled,
      LocalAuthExceptionCode.noBiometricHardware,
    ]) {
      expect(
        await run(_FakePlugin(error: _error(code))),
        AuthOutcome.unavailable,
        reason: '$code',
      );
    }
  });

  test('autre erreur : annulée, jamais déverrouillée', () async {
    expect(
      await run(_FakePlugin(error: Exception('boom'))),
      AuthOutcome.cancelled,
    );
  });

  test('disponibilité', () async {
    expect(
      await LocalAuthAuthenticator(plugin: _FakePlugin()).isAvailable(),
      isTrue,
    );
    expect(
      await LocalAuthAuthenticator(plugin: _FakePlugin(supported: false))
          .isAvailable(),
      isFalse,
    );
  });

  test('plateforme non prise en charge : indisponible', () async {
    debugDefaultTargetPlatformOverride = null;
    const unsupported = UnsupportedAppAuthenticator();
    expect(await unsupported.isAvailable(), isFalse);
    expect(await unsupported.authenticate('x'), AuthOutcome.unavailable);
  });
}
