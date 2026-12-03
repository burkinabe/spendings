import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../data/drive/drive_access.dart';
import '../../../data/drive/drive_client.dart';
import '../../../data/drive/google_drive_client.dart';
import 'google_account_providers.dart';

/// Client HTTP des appels Drive ; un faux le remplace dans les tests.
final driveHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Source du jeton d'accès Drive du compte connecté (D4 de l'étape 6.1).
///
/// Sans compte connecté, elle répond « non autorisé » sans rien demander ;
/// seul `requestAccess()` ouvre l'écran de consentement, sur un geste
/// explicite de l'utilisateur.
final driveAccessProvider = Provider<DriveAccessTokenSource>((ref) {
  final service = ref.watch(googleAccountServiceProvider);
  return DriveAccess(() => service.driveAuthorization);
});

/// Client Drive, ou `null` quand aucun compte n'est connecté (D7 de l'étape
/// 6.1, règle de l'étape 5.3) : sans compte, les fonctions Drive sont
/// inactives et ne sont jamais une erreur.
final driveClientProvider = Provider<DriveClient?>((ref) {
  final account = ref.watch(googleAccountProvider).value;
  if (account == null) return null;
  return GoogleDriveClient(
    access: ref.watch(driveAccessProvider),
    httpClient: ref.watch(driveHttpClientProvider),
  );
});
