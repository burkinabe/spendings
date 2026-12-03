import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/data/settings_repository.dart';
import '../domain/google_account.dart';
import 'google_account_service.dart';
import 'plugin_google_account_service.dart';

/// Service de compte Google ; un faux le remplace dans les tests (D2).
final googleAccountServiceProvider = Provider<GoogleAccountService>(
  (ref) => PluginGoogleAccountService(),
);

/// Compte Google courant, en direct (`null` si non connecté).
///
/// La reconnexion silencieuse n'est tentée **qu'une fois** par lancement, et
/// seulement si un compte a déjà été connecté sur l'appareil. Sur Android,
/// la tentative « légère » du plugin affiche le sélecteur de compte quand
/// aucun compte n'est connu : la lancer pour qui ne s'est jamais connecté,
/// ou la relancer à chaque retour au premier plan, ferait réapparaître le
/// sélecteur sans fin (étape 5.3).
final googleAccountProvider = StreamProvider<GoogleAccount?>((ref) {
  final service = ref.watch(googleAccountServiceProvider);
  if (!service.isSupported) return Stream.value(null);
  final settings = ref.read(settingsRepositoryProvider);

  // Mémorise « déjà connecté » à chaque changement (le premier événement,
  // l'état initial, est ignoré).
  final subscription = service
      .watch()
      .skip(1)
      .listen(
        (account) => settings.setGoogleAccountWasConnected(account != null),
      );
  ref.onDispose(subscription.cancel);

  settings.googleAccountWasConnected().then((was) {
    if (was) service.signInSilently();
  });
  return service.watch();
});
