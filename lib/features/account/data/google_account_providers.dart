import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/google_account.dart';
import 'google_account_service.dart';
import 'plugin_google_account_service.dart';

/// Service de compte Google ; un faux le remplace dans les tests (D2).
final googleAccountServiceProvider = Provider<GoogleAccountService>(
  (ref) => PluginGoogleAccountService(),
);

/// Compte Google courant, en direct (`null` si non connecté). Tente la
/// reconnexion silencieuse à la création, puis à chaque retour au premier
/// plan tant que l'utilisateur n'est pas connecté (D4).
final googleAccountProvider = StreamProvider<GoogleAccount?>((ref) {
  final service = ref.watch(googleAccountServiceProvider);
  if (!service.isSupported) return Stream.value(null);
  var connected = false;
  final subscription = service.watch().listen((account) {
    connected = account != null;
  });
  ref.onDispose(subscription.cancel);
  service.signInSilently();
  final listener = AppLifecycleListener(
    onResume: () {
      if (!connected) service.signInSilently();
    },
  );
  ref.onDispose(listener.dispose);
  return service.watch();
});
