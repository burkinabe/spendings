import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/google/google_config.dart';
import '../../../data/drive/drive_access.dart';
import '../domain/google_account.dart';
import 'account_stream.dart';
import 'google_account_service.dart';
import 'plugin_drive_authorization.dart';

/// Traduit une erreur du plugin en [GoogleAccountException] (D6). Le texte
/// brut n'est jamais conservé ; seul le type d'échec l'est.
GoogleAccountException translateGoogleSignInError(Object error) {
  if (error is GoogleAccountException) return error;
  if (error is GoogleSignInException) {
    return GoogleAccountException(switch (error.code) {
      GoogleSignInExceptionCode.canceled => GoogleAccountFailure.cancelled,
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError =>
        GoogleAccountFailure.configuration,
      _ when _looksLikeNetwork(error.description) =>
        GoogleAccountFailure.network,
      _ => GoogleAccountFailure.other,
    });
  }
  return GoogleAccountException(
    _looksLikeNetwork(error.toString())
        ? GoogleAccountFailure.network
        : GoogleAccountFailure.other,
  );
}

bool _looksLikeNetwork(String? text) {
  if (text == null) return false;
  final lower = text.toLowerCase();
  return lower.contains('network') ||
      lower.contains('socket') ||
      lower.contains('unreachable') ||
      lower.contains('timeout');
}

GoogleAccount _toAccount(GoogleSignInAccount account) => GoogleAccount(
  id: account.id,
  email: account.email,
  displayName: account.displayName,
  photoUrl: account.photoUrl,
);

/// Implémentation sur `google_sign_in` 7. Aucun scope Drive n'est demandé
/// (réservé à l'étape 6) ; ni jeton, ni e-mail n'est conservé (D4).
class PluginGoogleAccountService implements GoogleAccountService {
  PluginGoogleAccountService({GoogleSignIn? plugin})
    : _plugin = plugin ?? GoogleSignIn.instance;

  final GoogleSignIn _plugin;
  final _changes = StreamController<GoogleAccount?>.broadcast();
  GoogleAccount? _current;
  GoogleSignInAccount? _pluginAccount;
  Future<void>? _initialized;

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _ensureInitialized() => _initialized ??= _plugin.initialize(
    // Sur Android l'identifiant client vient du package et du SHA-1 ;
    // seul le client Web est passé comme identifiant serveur.
    clientId: defaultTargetPlatform == TargetPlatform.iOS
        ? GoogleConfig.iosClientId
        : null,
    serverClientId: GoogleConfig.serverClientId,
  );

  void _set(GoogleAccount? account) {
    if (account == _current) return;
    _current = account;
    _changes.add(account);
  }

  @override
  Stream<GoogleAccount?> watch() =>
      currentThenChanges(() => _current, _changes.stream);

  @override
  Future<GoogleAccount?> signInSilently() async {
    if (!isSupported) return null;
    try {
      await _ensureInitialized();
      final account = await _plugin.attemptLightweightAuthentication();
      if (account != null) {
        _pluginAccount = account;
        _set(_toAccount(account));
      }
      return _current;
    } on Object {
      return _current;
    }
  }

  @override
  Future<GoogleAccount> signIn() async {
    try {
      await _ensureInitialized();
      final pluginAccount = await _plugin.authenticate();
      _pluginAccount = pluginAccount;
      final account = _toAccount(pluginAccount);
      _set(account);
      return account;
    } on Object catch (error) {
      throw translateGoogleSignInError(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await _plugin.signOut();
    } on Object {
      // Déconnecté localement quoi qu'il arrive.
    }
    _pluginAccount = null;
    _set(null);
  }

  @override
  DriveAuthorizationBackend? get driveAuthorization {
    final account = _pluginAccount;
    return account == null
        ? null
        : PluginDriveAuthorization(account.authorizationClient);
  }
}
