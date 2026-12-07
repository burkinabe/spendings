import 'dart:async';

import '../../../data/drive/drive_exception.dart';
import '../../../data/snapshot/snapshot_exception.dart';
import 'sync_service.dart';

/// État de la synchro, tel que l'utilisateur doit le voir (étape 6.8, D1).
enum SyncStatus {
  /// La dernière tentative a réussi (ou rien n'a encore été tenté).
  synced,

  /// Une synchro, automatique ou manuelle, est en cours.
  syncing,

  /// Hors-ligne : on attend le retour du réseau.
  offline,

  /// Échec temporaire : un nouvel essai est programmé.
  retrying,

  /// Accès Drive refusé ou jeton refusé : synchro automatique arrêtée.
  accessNeeded,

  /// Fichier distant illisible ou plus récent : synchro automatique arrêtée.
  fileProblem,
}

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

  SyncStatus _status = SyncStatus.synced;
  final _statusChanges = StreamController<SyncStatus>.broadcast();

  /// État courant (étape 6.8, D1) : `synced` au départ.
  SyncStatus get status => _status;

  /// Émet à chaque **changement** d'état.
  Stream<SyncStatus> get statusChanges => _statusChanges.stream;

  void _setStatus(SyncStatus value) {
    if (_disposed || value == _status) return;
    _status = value;
    _statusChanges.add(value);
  }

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
    _setStatus(SyncStatus.synced);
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
    _setStatus(SyncStatus.synced);
    _cancelTimers();
    _pending = null;
    _halted = false;
    _waitingNetwork = false;
    _failures = 0;
    _lastAttempt = _now();
  }

  /// L'utilisateur lance une synchro à la main : l'état passe à `syncing`.
  void onManualSyncStarted() => _setStatus(SyncStatus.syncing);

  /// La synchro manuelle a échoué ([error] : l'exception levée, ou `null`
  /// pour un accès refusé ou une nouvelle tentative demandée). L'état suit la
  /// même politique que la synchro automatique (étape 6.8, D1, D3).
  void onManualSyncFailed([Object? error]) {
    if (_disposed) return;
    switch (error) {
      case null:
        _fail(SyncStatus.accessNeeded);
      case SnapshotException():
        _fail(SyncStatus.fileProblem);
      case DriveException(failure: DriveFailure.notAuthorized):
        _fail(SyncStatus.accessNeeded);
      case DriveException(failure: DriveFailure.offline):
        _waitingNetwork = _enabled;
        _setStatus(SyncStatus.offline);
      case _:
        if (_enabled && _backoffTimer == null) _scheduleRetry();
        _setStatus(SyncStatus.retrying);
    }
  }

  /// Un problème qui arrête la synchro automatique.
  void _fail(SyncStatus problem) {
    _halted = _enabled;
    _cancelTimers();
    _setStatus(problem);
  }

  void dispose() {
    _disposed = true;
    _cancelTimers();
    _pending = null;
    unawaited(_statusChanges.close());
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
    _setStatus(SyncStatus.syncing);
    try {
      final outcome = await sync();
      switch (outcome) {
        case SyncOutcome.synced:
          _failures = 0;
          _setStatus(SyncStatus.synced);
        case SyncOutcome.accessDenied:
          _halted = true;
          _cancelTimers();
          _setStatus(SyncStatus.accessNeeded);
        case SyncOutcome.retryLater:
          _scheduleRetry();
      }
    } on SnapshotException {
      _halted = true;
      _cancelTimers();
      _setStatus(SyncStatus.fileProblem);
    } on DriveException catch (error) {
      switch (error.failure) {
        case DriveFailure.notAuthorized:
          _halted = true;
          _cancelTimers();
          _setStatus(SyncStatus.accessNeeded);
        case DriveFailure.offline:
          _waitingNetwork = true;
          _setStatus(SyncStatus.offline);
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
    _setStatus(SyncStatus.retrying);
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
