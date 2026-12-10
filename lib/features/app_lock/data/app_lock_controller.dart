import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../settings/data/settings_repository.dart';
import 'app_authenticator.dart';

/// Temps passé en arrière-plan au-delà duquel l'app se reverrouille (D3 de
/// l'étape 7.5).
const appLockDelay = Duration(seconds: 60);

/// État du verrouillage. Tant que le réglage n'est pas lu ([ready] faux),
/// l'app est considérée verrouillée : aucun flash du contenu (D1).
final class AppLockState {
  const AppLockState({
    required this.ready,
    required this.enabled,
    required this.locked,
  });

  const AppLockState.loading() : ready = false, enabled = false, locked = true;

  final bool ready;

  /// Verrouillage activé dans les réglages.
  final bool enabled;

  /// Le contenu de l'app est masqué par l'écran de verrou.
  final bool locked;

  AppLockState copyWith({bool? ready, bool? enabled, bool? locked}) =>
      AppLockState(
        ready: ready ?? this.ready,
        enabled: enabled ?? this.enabled,
        locked: locked ?? this.locked,
      );

  @override
  bool operator ==(Object other) =>
      other is AppLockState &&
      other.ready == ready &&
      other.enabled == enabled &&
      other.locked == locked;

  @override
  int get hashCode => Object.hash(ready, enabled, locked);

  @override
  String toString() =>
      'AppLockState(ready: $ready, enabled: $enabled, locked: $locked)';
}

/// Verrouillage de l'app (étape 7.5) : état, délai en arrière-plan,
/// activation et désactivation avec authentification.
class AppLockController extends Notifier<AppLockState> {
  DateTime? _pausedAt;
  var _authenticating = false;

  @override
  AppLockState build() {
    unawaited(_load());
    return const AppLockState.loading();
  }

  SettingsRepository get _settings => ref.read(settingsRepositoryProvider);
  AppAuthenticator get _authenticator => ref.read(appAuthenticatorProvider);

  /// Lit le réglage : verrouillé au lancement s'il est activé (D3).
  Future<void> _load() async {
    final enabled = await _settings.appLockEnabled();
    if (!ref.mounted) return;
    state = AppLockState(ready: true, enabled: enabled, locked: enabled);
  }

  /// L'appareil peut authentifier (D6).
  Future<bool> isAvailable() => _authenticator.isAvailable();

  /// Ouvre l'invite système ; déverrouille en cas de réussite. Sans effet
  /// si une invite est déjà ouverte.
  Future<AuthOutcome> unlock(String reason) async {
    final outcome = await _authenticate(reason);
    if (outcome == AuthOutcome.success) {
      _pausedAt = null;
      state = state.copyWith(locked: false);
    }
    return outcome;
  }

  /// Active le verrouillage après une authentification réussie ; refusé si
  /// l'appareil n'a pas d'écran de verrouillage (D1, D6). L'app reste
  /// déverrouillée : l'utilisateur vient de s'authentifier.
  Future<AuthOutcome> enable(String reason) async {
    if (!await _authenticator.isAvailable()) return AuthOutcome.unavailable;
    final outcome = await _authenticate(reason);
    if (outcome == AuthOutcome.success) {
      await _settings.setAppLockEnabled(true);
      _pausedAt = null;
      state = state.copyWith(enabled: true, locked: false);
    }
    return outcome;
  }

  /// Désactive le verrouillage après une authentification réussie (D1). Si
  /// l'appareil n'a plus d'écran de verrouillage, la désactivation est
  /// permise sans authentification : pas de blocage définitif (D6).
  Future<AuthOutcome> disable(String reason) async {
    var outcome = AuthOutcome.success;
    if (await _authenticator.isAvailable()) {
      outcome = await _authenticate(reason);
    }
    if (outcome != AuthOutcome.cancelled) {
      await _settings.setAppLockEnabled(false);
      _pausedAt = null;
      state = state.copyWith(enabled: false, locked: false);
      return AuthOutcome.success;
    }
    return outcome;
  }

  Future<AuthOutcome> _authenticate(String reason) async {
    if (_authenticating) return AuthOutcome.cancelled;
    _authenticating = true;
    try {
      return await _authenticator.authenticate(reason);
    } finally {
      _authenticating = false;
    }
  }

  /// L'app passe en arrière-plan : mémorise l'instant (D3). Ignoré pendant
  /// une invite système, qui met aussi l'app en pause.
  void onPaused() {
    if (!state.enabled || state.locked || _authenticating) return;
    _pausedAt ??= ref.read(clockProvider)();
  }

  /// L'app revient au premier plan : se verrouille si [appLockDelay] est
  /// écoulé (D3).
  void onResumed() {
    final pausedAt = _pausedAt;
    if (pausedAt == null || _authenticating) return;
    _pausedAt = null;
    final elapsed = ref.read(clockProvider)().difference(pausedAt);
    if (state.enabled && elapsed >= appLockDelay) {
      state = state.copyWith(locked: true);
    }
  }
}

final appLockProvider = NotifierProvider<AppLockController, AppLockState>(
  AppLockController.new,
);
