import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/features/account/domain/google_account.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../../helpers.dart';
import '../fake_google_account_service.dart';

const _alice = GoogleAccount(
  id: '1',
  email: 'alice@example.com',
  displayName: 'Alice Martin',
);

void main() {
  final tile = find.byKey(const Key('googleAccountTile'));
  final signIn = find.byKey(const Key('googleSignInButton'));
  final signOut = find.byKey(const Key('googleSignOutButton'));

  Future<void> openSettings(
    WidgetTester tester,
    FakeGoogleAccountService service, {
    Locale locale = const Locale('fr'),
  }) async {
    await pumpApp(
      tester,
      locale: locale,
      googleAccount: service,
      // Une reconnexion silencieuse n'a lieu que si un compte a déjà été
      // connecté sur l'appareil (étape 5.3).
      seed: service.hasSilentAccount
          ? (db) => SettingsRepository(db).setGoogleAccountWasConnected(true)
          : null,
    );
    await tapTab(tester, Icons.settings_outlined);
    await tester.pumpAndSettle();
  }

  testWidgets('plateforme non prise en charge : tuile absente', (tester) async {
    final service = FakeGoogleAccountService(supported: false);
    await openSettings(tester, service);

    expect(tile, findsNothing);
    expect(service.silentCalls, 0);
  });

  testWidgets('non connecté : invitation à se connecter', (tester) async {
    await openSettings(tester, FakeGoogleAccountService());

    expect(tile, findsOneWidget);
    expect(find.text('Compte Google'), findsOneWidget);
    expect(
      find.text('Non connecté — vos données restent sur cet appareil'),
      findsOne,
    );
    expect(signIn, findsOneWidget);
    expect(signOut, findsNothing);
  });

  testWidgets('connexion : affiche le compte', (tester) async {
    final service = FakeGoogleAccountService(signInResult: _alice);
    await openSettings(tester, service);

    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(service.signInCalls, 1);
    expect(find.text('Alice Martin'), findsOneWidget);
    expect(find.text('alice@example.com'), findsOneWidget);
    expect(signOut, findsOneWidget);
    expect(signIn, findsNothing);
  });

  testWidgets('reconnexion silencieuse au démarrage', (tester) async {
    final service = FakeGoogleAccountService(silentAccount: _alice);
    await openSettings(tester, service);

    expect(service.silentCalls, 1);
    expect(service.signInCalls, 0);
    expect(find.text('alice@example.com'), findsOneWidget);
  });

  testWidgets('jamais connecté : pas de reconnexion ni de sélecteur', (
    tester,
  ) async {
    final service = FakeGoogleAccountService(silentAccount: _alice);
    await pumpApp(tester, googleAccount: service);
    await tapTab(tester, Icons.settings_outlined);
    await tester.pumpAndSettle();

    expect(service.silentCalls, 0);
    expect(signIn, findsOneWidget);
  });

  testWidgets('compte sans nom : e-mail en titre', (tester) async {
    final service = FakeGoogleAccountService(
      silentAccount: const GoogleAccount(id: '2', email: 'bob@example.com'),
    );
    await openSettings(tester, service);

    expect(find.text('bob@example.com'), findsOneWidget);
    expect(find.text('Compte Google'), findsOneWidget);
  });

  testWidgets('annulation : aucun message', (tester) async {
    final service = FakeGoogleAccountService(
      signInFailure: GoogleAccountFailure.cancelled,
    );
    await openSettings(tester, service);

    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(signIn, findsOneWidget);
  });

  for (final (failure, text) in [
    (GoogleAccountFailure.network, 'Connexion impossible : vérifiez votre'),
    (GoogleAccountFailure.configuration, 'Connexion Google mal configurée'),
    (GoogleAccountFailure.other, 'Connexion impossible. Réessayez'),
  ]) {
    testWidgets('erreur ${failure.name} : message clair', (tester) async {
      final service = FakeGoogleAccountService(signInFailure: failure);
      await openSettings(tester, service);

      await tester.tap(signIn);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.textContaining(text),
        ),
        findsOneWidget,
      );
      expect(signIn, findsOneWidget);
    });
  }

  testWidgets('déconnexion : confirmation puis retour à Se connecter', (
    tester,
  ) async {
    final service = FakeGoogleAccountService(silentAccount: _alice);
    await openSettings(tester, service);

    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(find.text('Se déconnecter de Google ?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await tester.pumpAndSettle();

    expect(service.signOutCalls, 1);
    expect(signIn, findsOneWidget);
    expect(find.text('Déconnecté du compte Google'), findsOneWidget);
  });

  testWidgets('déconnexion annulée : le compte reste connecté', (tester) async {
    final service = FakeGoogleAccountService(silentAccount: _alice);
    await openSettings(tester, service);

    await tester.tap(signOut);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Annuler'));
    await tester.pumpAndSettle();

    expect(service.signOutCalls, 0);
    expect(find.text('alice@example.com'), findsOneWidget);
  });

  testWidgets('anglais', (tester) async {
    final service = FakeGoogleAccountService(signInResult: _alice);
    await openSettings(tester, service, locale: const Locale('en'));

    expect(find.text('Google account'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);

    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);

    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(find.text('Sign out of Google?'), findsOneWidget);
  });

  for (final (locale, subtitle) in const [
    (Locale('fr'), 'Non connecté — vos données restent sur cet appareil'),
    (Locale('en'), 'Not signed in — your data stays on this device'),
  ]) {
    testWidgets(
      'non connecté à 360 dp sans débordement (${locale.languageCode})',
      (tester) async {
        tester.view
          ..physicalSize = const Size(360 * 3, 800 * 3)
          ..devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await openSettings(tester, FakeGoogleAccountService(), locale: locale);

        expect(tester.takeException(), isNull);
        expect(find.text(subtitle), findsOneWidget);
        expect(signIn, findsOneWidget);
        // Le bouton reste entièrement visible dans l'écran de 360 dp.
        expect(tester.getRect(signIn).right, lessThanOrEqualTo(360));
      },
    );
  }

  for (final locale in const [Locale('fr'), Locale('en')]) {
    testWidgets('360 dp sans débordement (${locale.languageCode})', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360 * 3, 800 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final service = FakeGoogleAccountService(
        silentAccount: const GoogleAccount(
          id: '3',
          email: 'une.adresse.assez.longue@example-domain.com',
          displayName: 'Prénom Nom De Famille Très Long',
        ),
      );
      await openSettings(tester, service, locale: locale);

      expect(tester.takeException(), isNull);
      expect(signOut, findsOneWidget);
    });
  }
}
