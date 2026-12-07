import 'dart:async';

import '../../../data/drive/drive_exception.dart';
import '../../../data/snapshot/snapshot_exception.dart';
import 'sync_service.dart';

/// Quand et pourquoi lancer une synchro automatique (étape 6.7, D1 à D5).
///
/// Dart pur : les minuteurs sont ceux de la zone courante et l'horloge est
/// injectée, ce qui permet de tester avec un temps simulé. Ne connaît ni
/// l'interface ni Drive ; il appelle [sync] (toujours en mode non interactif)
/// et réagit à son issue. Silencieux : il ne journalise ni n'affiche rien
/// (D3, D8).
class AutoSyncCoordinator {
  AutoSyncCoordinator({
    required this.sync,
    required this.currentFingerprint,
    required this.lastFingerprint,
    DateTime Function()? now,
    this.onFinished,
    this.startupDelay = const Duration(seconds: 5),
    this.debounce = const Duration(seconds: 30),
    this.resumeMinGap = const Duration(minutes: 5),
    this.baseBackoff = const Duration(minutes: 1),
    this.maxBackoff = const Duration(minutes: 30),
  }) : _now = now ?? DateTime.now;

  /// Une synchro non interactive (`SyncService.sync(interactive: false)`).
  final Future<SyncOutcome> Function() sync;

  /// Empreinte du contenu local actuel.
  final Future<String> Function() currentFingerprint;

  /// Empreinte mémorisée après la dernière synchro réussie, sinon `null`.
  final Future<String?> Function() lastFingerprint;

  /// Appelé après chaque tentative de synchro (réussie ou non), pour que
  /// l'interface rafraîchisse « Dernière synchronisation ».
  final void Function()? onFinished;

  final Duration startupDelay;
  final Duration debounce;
  final Duration resumeMinGap;
  final Duration baseBackoff;
  final Duration maxBackoff;
  final DateTime Function() _now;

  bool _enabled = false;
  bool _disposed = false;
  bool _running = false;

  /// Arrêt jusqu'à la prochaine synchro manuelle ou au prochain lancement
  /// (accès refusé, fichier distant illisible).
  bool _halted = false;

  /// Hors-ligne : on attend le retour du réseau, sans minuteur.
  bool _waitingNetwork = false;

  int _failures = 0;
  DateTime? _lastAttempt;
  _Request? _pending;

  Timer? _startupTimer;
  Timer? _debounceTimer;
  Timer? _backoffTimer;

  bool get enabled => _enabled;

  /// Active ou coupe la synchro automatique (compte connecté, déjà
  /// synchronisé une fois, interrupteur sur « activé »).
  ///
  /// Passer à `false` annule tout minuteur. Passer à `true` repart de zéro et
  /// programme une synchro après [startupDelay], sauf si une synchro vient
  /// d'avoir lieu (moins de [resumeMinGap]).
  set enabled(bool value) {
    if (_disposed || value == _enabled) return;
    _enabled = value;
    _cancelTimers();
    _pending = null;
    if (!value) return;
    _halted = false;
    _waitingNetwork = false;
    _failures = 0;
    if (!_recentlyAttempted()) {
      _startupTimer = Timer(startupDelay, () => _request(_Request.always));
    }
  }

  /// Retour de l'app au premier plan : synchro si la dernière tentative date
  /// de [resumeMinGap] ou plus.
  void onResumed() {
    if (_recentlyAttempted()) return;
    _request(_Request.always);
  }

  /// Le réseau revient après une coupure : repart tout de suite si on
  /// attendait le réseau.
  void onNetworkRestored() {
    if (!_enabled || _halted || _disposed) return;
    if (_running) {
      _pending = _Request.always;
      return;
    }
    if (!_waitingNetwork) return;
    _waitingNetwork = false;
    _request(_Request.always);
  }

  /// Une des cinq tables a changé : nouvelle attente de [debounce] ; à
  /// l'échéance, on ne synchronise que si l'empreinte a vraiment changé (D5).
  void onLocalChange() {
    if (!_enabled || _halted || _disposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      _debounceTimer = null;
      _request(_Request.ifChanged);
    });
  }

  /// L'utilisateur vient de synchroniser à la main : c'est la dernière synchro,
  /// les attentes sont annulées et les échecs oubliés (D1).
  void onManualSync() {
    if (_disposed) return;
    _cancelTimers();
    _pending = null;
    _halted = false;
    _waitingNetwork = false;
    _failures = 0;
    _lastAttempt = _now();
  }

  void dispose() {
    _disposed = true;
    _cancelTimers();
    _pending = null;
  }

  bool _recentlyAttempted() {
    final last = _lastAttempt;
    return last != null && _now().difference(last) < resumeMinGap;
  }

  void _cancelTimers() {
    _startupTimer?.cancel();
    _debounceTimer?.cancel();
    _backoffTimer?.cancel();
    _startupTimer = _debounceTimer = _backoffTimer = null;
  }

  void _request(_Request request) {
    if (!_enabled || _halted || _disposed) return;
    if (_running) {
      // Regroupées : une seule synchro supplémentaire (D4).
      _pending = _pending == _Request.always ? _pending : request;
      return;
    }
    if (_waitingNetwork || _backoffTimer != null) return;
    unawaited(_run(request));
  }

  Future<void> _run(_Request first) async {
    var request = first;
    while (true) {
      _running = true;
      var finished = false;
      try {
        finished = await _attempt(request);
      } finally {
        _running = false;
      }
      if (_disposed) return;
      if (finished) onFinished?.call();
      final next = _pending;
      _pending = null;
      if (next == null || !_enabled || _halted || _disposed) return;
      if (_waitingNetwork || _backoffTimer != null) return;
      request = next;
    }
  }

  /// `true` si une synchro a réellement été tentée.
  Future<bool> _attempt(_Request request) async {
    if (request == _Request.ifChanged) {
      try {
        if (await currentFingerprint() == await lastFingerprint()) {
          return false;
        }
      } on Object {
        return false;
      }
      if (!_enabled || _disposed) return false;
    }
    _lastAttempt = _now();
    try {
      final outcome = await sync();
      switch (outcome) {
        case SyncOutcome.synced:
          _failures = 0;
        case SyncOutcome.accessDenied:
          _halted = true;
          _cancelTimers();
        case SyncOutcome.retryLater:
          _scheduleRetry();
      }
    } on SnapshotException {
      _halted = true;
      _cancelTimers();
    } on DriveException catch (error) {
      switch (error.failure) {
        case DriveFailure.notAuthorized:
          _halted = true;
          _cancelTimers();
        case DriveFailure.offline:
          _waitingNetwork = true;
        case _:
          _scheduleRetry();
      }
    } on Object {
      _scheduleRetry();
    }
    return true;
  }

  /// 1, 2, 4 … minutes, plafonné à [maxBackoff].
  void _scheduleRetry() {
    _failures++;
    var delay = baseBackoff;
    for (var i = 1; i < _failures && delay < maxBackoff; i++) {
      delay *= 2;
    }
    if (delay > maxBackoff) delay = maxBackoff;
    _backoffTimer = Timer(delay, () {
      _backoffTimer = null;
      _request(_Request.always);
    });
  }
}

enum _Request { ifChanged, always }
