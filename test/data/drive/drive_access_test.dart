import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/features/account/data/plugin_drive_authorization.dart';

class _FakeBackend implements DriveAuthorizationBackend {
  /// Jetons rendus successivement par [tokenWithoutPrompt] (`null` = non
  /// autorisé) ; le dernier est répété.
  List<String?> silent = ['t1'];
  String? prompted = 't-ui';
  Object? silentError;
  final cleared = <String>[];
  int silentCalls = 0;
  int promptCalls = 0;

  @override
  Future<String?> tokenWithoutPrompt() async {
    silentCalls++;
    final error = silentError;
    if (error != null) throw error;
    final index = silentCalls - 1 < silent.length
        ? silentCalls - 1
        : silent.length - 1;
    return silent[index];
  }

  @override
  Future<String?> tokenWithPrompt() async {
    promptCalls++;
    return prompted;
  }

  @override
  Future<void> clearToken(String token) async => cleared.add(token);
}

Matcher _failure(DriveFailure failure) =>
    throwsA(isA<DriveException>().having((e) => e.failure, 'failure', failure));

void main() {
  group('DriveAccess', () {
    test('sans compte (pas de backend) : non autorisé, jamais de fenêtre', () {
      final access = DriveAccess(() => null);

      expect(access.accessToken(), _failure(DriveFailure.notAuthorized));
      expect(access.refreshToken('x'), _failure(DriveFailure.notAuthorized));
    });

    test('sans compte : requestAccess ne fait rien et renvoie false', () async {
      expect(await DriveAccess(() => null).requestAccess(), isFalse);
    });

    test('scope déjà accordé : jeton rendu sans fenêtre', () async {
      final backend = _FakeBackend();
      final access = DriveAccess(() => backend);

      expect(await access.accessToken(), 't1');
      expect(backend.promptCalls, 0);
    });

    test('scope non accordé : non autorisé, sans fenêtre', () async {
      final backend = _FakeBackend()..silent = [null];
      final access = DriveAccess(() => backend);

      await expectLater(
        access.accessToken(),
        _failure(DriveFailure.notAuthorized),
      );
      expect(backend.promptCalls, 0);
    });

    test('erreur du backend : remontée telle quelle', () async {
      final backend = _FakeBackend()
        ..silentError = const DriveException(DriveFailure.offline);

      await expectLater(
        DriveAccess(() => backend).accessToken(),
        _failure(DriveFailure.offline),
      );
    });

    test('jeton refusé : retiré du cache puis nouveau jeton', () async {
      final backend = _FakeBackend()..silent = ['t1', 't2'];
      final access = DriveAccess(() => backend);

      expect(await access.accessToken(), 't1');
      expect(await access.refreshToken('t1'), 't2');
      expect(backend.cleared, ['t1']);
      expect(backend.promptCalls, 0);
    });

    test('jeton refusé et rendu identique : non autorisé', () async {
      final backend = _FakeBackend()..silent = ['t1'];

      await expectLater(
        DriveAccess(() => backend).refreshToken('t1'),
        _failure(DriveFailure.notAuthorized),
      );
    });

    test('requestAccess : consentement accordé', () async {
      final backend = _FakeBackend();

      expect(await DriveAccess(() => backend).requestAccess(), isTrue);
      expect(backend.promptCalls, 1);
    });

    test('requestAccess : refus ou fenêtre fermée', () async {
      final backend = _FakeBackend()..prompted = null;

      expect(await DriveAccess(() => backend).requestAccess(), isFalse);
    });
  });

  group('driveExceptionFromAuthorizationError', () {
    DriveFailure failureOf(Object error) =>
        driveExceptionFromAuthorizationError(error).failure;

    test('réseau', () {
      expect(
        failureOf(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.unknownError,
            description: 'A network error has occurred',
          ),
        ),
        DriveFailure.offline,
      );
      expect(failureOf(StateError('Socket closed')), DriveFailure.offline);
    });

    test('annulation, interruption, interface absente : non autorisé', () {
      for (final code in [
        GoogleSignInExceptionCode.canceled,
        GoogleSignInExceptionCode.interrupted,
        GoogleSignInExceptionCode.uiUnavailable,
        GoogleSignInExceptionCode.userMismatch,
      ]) {
        expect(
          failureOf(GoogleSignInException(code: code)),
          DriveFailure.notAuthorized,
        );
      }
    });

    test('autres erreurs', () {
      expect(
        failureOf(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.clientConfigurationError,
          ),
        ),
        DriveFailure.other,
      );
      expect(failureOf(StateError('boom')), DriveFailure.other);
    });

    test('une DriveException est conservée', () {
      const error = DriveException(DriveFailure.quota);
      expect(driveExceptionFromAuthorizationError(error), same(error));
    });

    test('fenêtre fermée ou refus reconnus', () {
      expect(
        isAuthorizationDeclined(
          const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
        ),
        isTrue,
      );
      expect(
        isAuthorizationDeclined(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.clientConfigurationError,
          ),
        ),
        isFalse,
      );
      expect(isAuthorizationDeclined(StateError('x')), isFalse);
    });
  });
}
