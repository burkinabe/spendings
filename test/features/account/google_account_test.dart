import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/account/data/google_account_providers.dart';
import 'package:spendings/features/account/data/plugin_google_account_service.dart';
import 'package:spendings/features/account/domain/google_account.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../helpers.dart';
import 'fake_google_account_service.dart';

const _alice = GoogleAccount(
  id: '1',
  email: 'alice@example.com',
  displayName: 'Alice',
);

GoogleAccountFailure _failureOf(Object error) =>
    translateGoogleSignInError(error).failure;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('translateGoogleSignInError', () {
    test('annulation', () {
      expect(
        _failureOf(
          const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
        ),
        GoogleAccountFailure.cancelled,
      );
    });

    test('configuration client ou fournisseur', () {
      for (final code in [
        GoogleSignInExceptionCode.clientConfigurationError,
        GoogleSignInExceptionCode.providerConfigurationError,
      ]) {
        expect(
          _failureOf(GoogleSignInException(code: code)),
          GoogleAccountFailure.configuration,
        );
      }
    });

    test('réseau reconnu dans la description', () {
      expect(
        _failureOf(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.unknownError,
            description: 'A network error has occurred',
          ),
        ),
        GoogleAccountFailure.network,
      );
    });

    test('autres codes et erreurs inconnues', () {
      expect(
        _failureOf(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.uiUnavailable,
          ),
        ),
        GoogleAccountFailure.other,
      );
      expect(_failureOf(StateError('boom')), GoogleAccountFailure.other);
    });

    test('une exception déjà traduite est conservée', () {
      const error = GoogleAccountException(GoogleAccountFailure.network);
      expect(translateGoogleSignInError(error), same(error));
    });
  });

  group('FakeGoogleAccountService', () {
    test('connexion puis déconnexion mettent le flux à jour', () async {
      final service = FakeGoogleAccountService(signInResult: _alice);
      final seen = <GoogleAccount?>[];
      final sub = service.watch().listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      expect(await service.signIn(), _alice);
      await service.signOut();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(seen, [null, _alice, null]);
    });

    test('erreur de connexion typée', () {
      final service = FakeGoogleAccountService(
        signInFailure: GoogleAccountFailure.network,
      );
      expect(
        service.signIn(),
        throwsA(
          isA<GoogleAccountException>().having(
            (e) => e.failure,
            'failure',
            GoogleAccountFailure.network,
          ),
        ),
      );
    });
  });

  group('googleAccountProvider', () {
    late AppDatabase db;

    ProviderContainer containerWith(
      FakeGoogleAccountService service, {
      bool connectedBefore = false,
    }) {
      db = memoryDatabase();
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [
          googleAccountServiceProvider.overrideWithValue(service),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    Future<void> markConnectedBefore(AppDatabase db) =>
        db.writeMeta(SettingsRepository.googleAccountHintKey, 'true');

    test(
      'jamais connecté : aucune reconnexion, donc aucun sélecteur',
      () async {
        final service = FakeGoogleAccountService(silentAccount: _alice);
        final container = containerWith(service);
        container.listen(googleAccountProvider, (_, _) {});
        await settle();

        expect(service.silentCalls, 0);
        expect(container.read(googleAccountProvider).value, isNull);
      },
    );

    test('déjà connecté : reconnexion silencieuse une seule fois', () async {
      final service = FakeGoogleAccountService(silentAccount: _alice);
      final container = containerWith(service);
      await markConnectedBefore(db);
      container.listen(googleAccountProvider, (_, _) {});
      await settle();

      expect(service.silentCalls, 1);
      expect(container.read(googleAccountProvider).value, _alice);
    });

    test('déjà connecté mais reconnexion échouée : non connecté', () async {
      final service = FakeGoogleAccountService();
      final container = containerWith(service);
      await markConnectedBefore(db);
      container.listen(googleAccountProvider, (_, _) {});
      await settle();

      expect(service.silentCalls, 1);
      expect(container.read(googleAccountProvider).value, isNull);
    });

    test('plateforme non prise en charge : aucune tentative', () async {
      final service = FakeGoogleAccountService(
        supported: false,
        silentAccount: _alice,
      );
      final container = containerWith(service);
      await markConnectedBefore(db);
      container.listen(googleAccountProvider, (_, _) {});
      await settle();

      expect(service.silentCalls, 0);
      expect(container.read(googleAccountProvider).value, isNull);
    });

    test(
      'connexion et déconnexion mettent à jour le compte et le repère',
      () async {
        final service = FakeGoogleAccountService(signInResult: _alice);
        final container = containerWith(service);
        final settings = SettingsRepository(db);
        container.listen(googleAccountProvider, (_, _) {});
        await settle();
        expect(await settings.googleAccountWasConnected(), isFalse);

        await service.signIn();
        await settle();
        expect(container.read(googleAccountProvider).value, _alice);
        expect(await settings.googleAccountWasConnected(), isTrue);

        await service.signOut();
        await settle();
        expect(container.read(googleAccountProvider).value, isNull);
        expect(await settings.googleAccountWasConnected(), isFalse);
        // Aucune reconnexion silencieuse n'a eu lieu en route.
        expect(service.silentCalls, 0);
      },
    );
  });
}
