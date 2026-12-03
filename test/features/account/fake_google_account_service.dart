import 'dart:async';

import 'package:spendings/data/drive/drive_access.dart';
import 'package:spendings/features/account/data/account_stream.dart';
import 'package:spendings/features/account/data/google_account_service.dart';
import 'package:spendings/features/account/domain/google_account.dart';

/// Faux service en mémoire pour les tests (D2 de l'étape 5.2).
class FakeGoogleAccountService implements GoogleAccountService {
  FakeGoogleAccountService({
    this.supported = true,
    this._silentAccount,
    this.signInResult,
    this.signInFailure,
    this.silentNeverCompletes = false,
  });

  final bool supported;

  /// La reconnexion silencieuse ne rend jamais la main (D4 de l'étape 5.3).
  final bool silentNeverCompletes;
  final GoogleAccount? _silentAccount;

  /// Une reconnexion silencieuse est possible (compte connu du faux).
  bool get hasSilentAccount => _silentAccount != null || silentNeverCompletes;

  /// Compte renvoyé par [signIn] ; ignoré si [signInFailure] est défini.
  GoogleAccount? signInResult;
  GoogleAccountFailure? signInFailure;

  int signInCalls = 0;
  int silentCalls = 0;
  int signOutCalls = 0;

  GoogleAccount? _current;
  final _changes = StreamController<GoogleAccount?>.broadcast();

  void _set(GoogleAccount? account) {
    _current = account;
    _changes.add(account);
  }

  @override
  bool get isSupported => supported;

  /// Autorisation Drive du faux ; `null` tant que non fournie.
  DriveAuthorizationBackend? backend;

  @override
  DriveAuthorizationBackend? get driveAuthorization =>
      _current == null ? null : backend;

  @override
  Stream<GoogleAccount?> watch() =>
      currentThenChanges(() => _current, _changes.stream);

  @override
  Future<GoogleAccount?> signInSilently() async {
    silentCalls++;
    if (silentNeverCompletes) return Completer<GoogleAccount?>().future;
    if (_current == null && _silentAccount != null) _set(_silentAccount);
    return _current;
  }

  @override
  Future<GoogleAccount> signIn() async {
    signInCalls++;
    final failure = signInFailure;
    if (failure != null) throw GoogleAccountException(failure);
    final account = signInResult;
    if (account == null) {
      throw const GoogleAccountException(GoogleAccountFailure.other);
    }
    _set(account);
    return account;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _set(null);
  }
}
