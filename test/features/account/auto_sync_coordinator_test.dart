import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/data/snapshot/snapshot_exception.dart';
import 'package:spendings/features/account/data/auto_sync_coordinator.dart';
import 'package:spendings/features/account/data/sync_service.dart';

/// Banc d'essai : une synchro factice qui compte ses appels, une empreinte
/// locale et une empreinte mémorisée réglables.
class _Bench {
  _Bench(FakeAsync async) {
    final clock = async.getClock(DateTime.utc(2026, 12, 7, 10));
    coordinator = AutoSyncCoordinator(
      sync: _sync,
      currentFingerprint: () async => local,
      lastFingerprint: () async => saved,
      now: clock.now,
      onFinished: () => finished++,
    );
    coordinator.statusChanges.listen(statuses.add);
  }

  /// Changements d'état reçus, dans l'ordre.
  final statuses = <SyncStatus>[];

  late final AutoSyncCoordinator coordinator;
  int syncs = 0;
  int finished = 0;
  String local = 'a';
  String? saved = 'a';

  /// Issue de la prochaine synchro : une valeur, ou une erreur à lever.
  Object next = SyncOutcome.synced;

  /// Si non nul, la synchro attend ce signal avant de répondre.
  Completer<void>? gate;

  /// Mémorise l'empreinte locale quand la synchro réussit, comme le vrai.
  Future<SyncOutcome> _sync() async {
    syncs++;
    await gate?.future;
    final outcome = next;
    if (outcome is SyncOutcome) {
      if (outcome == SyncOutcome.synced) saved = local;
      return outcome;
    }
    throw outcome;
  }
}

void _run(
  String name,
  void Function(FakeAsync async, _Bench bench, AutoSyncCoordinator c) body,
) {
  test(name, () {
    fakeAsync((async) {
      final bench = _Bench(async);
      body(async, bench, bench.coordinator);
      bench.coordinator.dispose();
    });
  });
}

void _tick(FakeAsync async, Duration d) {
  async.elapse(d);
  async.flushMicrotasks();
}

const _s = Duration(seconds: 1);
const _min = Duration(minutes: 1);

void main() {
  group('démarrage', () {
    _run('synchro 5 s après l\'activation, pas avant', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 4));
      expect(b.syncs, 0);

      _tick(async, _s);
      expect(b.syncs, 1);
      expect(b.finished, 1);
    });

    _run('désactivé : rien ne se passe', (async, b, c) {
      _tick(async, const Duration(minutes: 10));
      c.onResumed();
      c.onNetworkRestored();
      c.onLocalChange();
      _tick(async, const Duration(minutes: 10));
      expect(b.syncs, 0);
    });

    _run('coupé avant l\'échéance : annulée', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 2));
      c.enabled = false;
      _tick(async, const Duration(minutes: 5));
      expect(b.syncs, 0);
    });

    _run('activation juste après une synchro manuelle : pas de doublon', (
      async,
      b,
      c,
    ) {
      c.onManualSync();
      c.enabled = true;
      _tick(async, const Duration(minutes: 1));
      expect(b.syncs, 0);
    });
  });

  group('reprise', () {
    _run('moins de 5 min après la dernière tentative : rien', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(b.syncs, 1);

      _tick(async, const Duration(minutes: 4));
      c.onResumed();
      _tick(async, _s);
      expect(b.syncs, 1);
    });

    _run('5 min ou plus après : une synchro', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      _tick(async, const Duration(minutes: 5));
      c.onResumed();
      _tick(async, _s);
      expect(b.syncs, 2);
    });

    _run('une synchro manuelle compte comme dernière tentative', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      _tick(async, const Duration(minutes: 10));
      c.onManualSync();
      _tick(async, const Duration(minutes: 2));
      c.onResumed();
      _tick(async, _s);
      expect(b.syncs, 1);
    });
  });

  group('modification', () {
    _run('synchro 30 s après, si le contenu a changé', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      b.local = 'b';

      c.onLocalChange();
      _tick(async, const Duration(seconds: 29));
      expect(b.syncs, 1);
      _tick(async, _s);
      expect(b.syncs, 2);
    });

    _run('modifications rapprochées : une seule synchro', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      b.local = 'b';

      for (var i = 0; i < 5; i++) {
        c.onLocalChange();
        _tick(async, const Duration(seconds: 10));
      }
      expect(b.syncs, 1);
      _tick(async, const Duration(seconds: 30));
      expect(b.syncs, 2);
    });

    _run('contenu identique à la dernière synchro : aucune synchro', (
      async,
      b,
      c,
    ) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      // Écriture de la synchro elle-même : la table bouge, pas le contenu.
      c.onLocalChange();
      _tick(async, const Duration(minutes: 2));
      expect(b.syncs, 1);
      expect(b.finished, 1);
    });

    _run('aucune empreinte mémorisée : le changement compte', (async, b, c) {
      b.saved = null;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      b.saved = null;
      c.onLocalChange();
      _tick(async, const Duration(seconds: 30));
      expect(b.syncs, 2);
    });
  });

  group('retour du réseau', () {
    _run('hors-ligne : attente sans minuteur, puis synchro au retour', (
      async,
      b,
      c,
    ) {
      b.next = const DriveException(DriveFailure.offline);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(b.syncs, 1);

      b.next = SyncOutcome.synced;
      _tick(async, const Duration(hours: 3));
      expect(b.syncs, 1);

      c.onNetworkRestored();
      _tick(async, _s);
      expect(b.syncs, 2);
    });

    _run('réseau qui revient sans coupure vue : rien', (async, b, c) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      c.onNetworkRestored();
      _tick(async, _s);
      expect(b.syncs, 1);
    });

    _run('hors-ligne : reprise et modification ne relancent rien', (
      async,
      b,
      c,
    ) {
      b.next = const DriveException(DriveFailure.offline);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      _tick(async, const Duration(minutes: 10));
      c.onResumed();
      b.local = 'z';
      c.onLocalChange();
      _tick(async, const Duration(minutes: 2));
      expect(b.syncs, 1);
    });
  });

  group('une synchro à la fois', () {
    _run('demandes pendant une synchro : regroupées en une seule', (
      async,
      b,
      c,
    ) {
      b.gate = Completer<void>();
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(b.syncs, 1);

      c.onNetworkRestored();
      c.onResumed();
      c.onNetworkRestored();
      _tick(async, const Duration(minutes: 1));
      expect(b.syncs, 1);

      final gate = b.gate!;
      b.gate = null;
      gate.complete();
      _tick(async, _s);
      expect(b.syncs, 2);
      _tick(async, const Duration(minutes: 1));
      expect(b.syncs, 2);
    });

    _run('modification arrivée pendant la synchro : prise en compte après', (
      async,
      b,
      c,
    ) {
      b.gate = Completer<void>();
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      b.local = 'saisie';
      c.onLocalChange();
      _tick(async, const Duration(seconds: 30));
      expect(b.syncs, 1);

      final gate = b.gate!;
      b.gate = null;
      gate.complete();
      _tick(async, _s);
      // Le premier envoi a mémorisé la nouvelle valeur : plus rien à faire.
      expect(b.syncs, 1);
    });
  });

  group('échecs', () {
    _run('accès refusé : arrêt jusqu\'à la synchro manuelle', (async, b, c) {
      b.next = SyncOutcome.accessDenied;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(b.syncs, 1);

      b.next = SyncOutcome.synced;
      _tick(async, const Duration(hours: 2));
      c.onResumed();
      c.onNetworkRestored();
      b.local = 'x';
      c.onLocalChange();
      _tick(async, const Duration(hours: 1));
      expect(b.syncs, 1);

      c.onManualSync();
      _tick(async, const Duration(minutes: 10));
      c.onResumed();
      _tick(async, _s);
      expect(b.syncs, 2);
    });

    _run('jeton refusé : arrêt', (async, b, c) {
      b.next = const DriveException(DriveFailure.notAuthorized);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      _tick(async, const Duration(hours: 3));
      expect(b.syncs, 1);
    });

    _run('fichier distant illisible : arrêt', (async, b, c) {
      b.next = const SnapshotException(SnapshotFailure.invalid);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      _tick(async, const Duration(hours: 3));
      expect(b.syncs, 1);
    });

    _run('désactiver puis réactiver relève l\'arrêt', (async, b, c) {
      b.next = SyncOutcome.accessDenied;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      b.next = SyncOutcome.synced;
      c.enabled = false;
      _tick(async, const Duration(minutes: 5));
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(b.syncs, 2);
    });

    _run('délais 1, 2, 4 min, plafonnés à 30 min', (async, b, c) {
      b.next = SyncOutcome.retryLater;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(b.syncs, 1);

      for (final (index, wait) in [1, 2, 4, 8, 16, 30, 30].indexed) {
        _tick(async, Duration(minutes: wait) - _s);
        expect(b.syncs, index + 1, reason: 'avant $wait min');
        _tick(async, _s);
        expect(b.syncs, index + 2, reason: 'après $wait min');
      }
    });

    _run('quota et erreur inconnue : même politique de délais', (async, b, c) {
      b.next = const DriveException(DriveFailure.quota);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      _tick(async, _min);
      expect(b.syncs, 2);

      b.next = StateError('inattendu');
      _tick(async, const Duration(minutes: 2));
      expect(b.syncs, 3);
    });

    _run('un succès remet les délais à zéro', (async, b, c) {
      b.next = SyncOutcome.retryLater;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      _tick(async, _min);
      expect(b.syncs, 2);

      b.next = SyncOutcome.synced;
      _tick(async, const Duration(minutes: 2));
      expect(b.syncs, 3);

      b.next = SyncOutcome.retryLater;
      _tick(async, const Duration(minutes: 5));
      c.onResumed();
      _tick(async, _s);
      expect(b.syncs, 4);
      _tick(async, _min);
      expect(b.syncs, 5);
    });

    _run('en attente de nouvel essai : reprise et modification absorbées', (
      async,
      b,
      c,
    ) {
      b.next = SyncOutcome.retryLater;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      b.local = 'y';
      c.onLocalChange();
      _tick(async, const Duration(seconds: 40));
      expect(b.syncs, 1);
    });

    _run('la synchro manuelle annule l\'attente et remet les délais à zéro', (
      async,
      b,
      c,
    ) {
      b.next = SyncOutcome.retryLater;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      c.onManualSync();
      _tick(async, const Duration(minutes: 3));
      expect(b.syncs, 1);
    });
  });

  group('état affiché (6.8)', () {
    _run('état initial : synced, sans émission', (async, b, c) {
      expect(c.status, SyncStatus.synced);
      c.enabled = true;
      _tick(async, const Duration(seconds: 4));
      expect(b.statuses, isEmpty);
    });

    _run('synchro réussie : syncing puis synced', (async, b, c) {
      b.gate = Completer<void>();
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(c.status, SyncStatus.syncing);

      final gate = b.gate!;
      b.gate = null;
      gate.complete();
      _tick(async, _s);
      expect(c.status, SyncStatus.synced);
      expect(b.statuses, [SyncStatus.syncing, SyncStatus.synced]);
    });

    _run('modification sans changement réel : aucun changement detat', (
      async,
      b,
      c,
    ) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      b.statuses.clear();

      c.onLocalChange();
      _tick(async, const Duration(minutes: 1));
      expect(b.statuses, isEmpty);
    });

    _run('hors-ligne : offline, puis synced au retour du réseau', (
      async,
      b,
      c,
    ) {
      b.next = const DriveException(DriveFailure.offline);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(c.status, SyncStatus.offline);

      b.next = SyncOutcome.synced;
      c.onNetworkRestored();
      _tick(async, _s);
      expect(c.status, SyncStatus.synced);
    });

    for (final failure in [
      const DriveException(DriveFailure.quota),
      const DriveException(DriveFailure.other),
      StateError('inattendu'),
      SyncOutcome.retryLater,
    ]) {
      _run('échec temporaire ($failure) : retrying, puis synced', (
        async,
        b,
        c,
      ) {
        b.next = failure;
        c.enabled = true;
        _tick(async, const Duration(seconds: 5));
        expect(c.status, SyncStatus.retrying);

        b.next = SyncOutcome.synced;
        _tick(async, _min);
        expect(c.status, SyncStatus.synced);
      });
    }

    _run('accès refusé : accessNeeded, levé par une synchro manuelle', (
      async,
      b,
      c,
    ) {
      b.next = SyncOutcome.accessDenied;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(c.status, SyncStatus.accessNeeded);

      _tick(async, const Duration(hours: 1));
      expect(c.status, SyncStatus.accessNeeded);

      c.onManualSync();
      _tick(async, _s);
      expect(c.status, SyncStatus.synced);
    });

    _run('jeton refusé : accessNeeded', (async, b, c) {
      b.next = const DriveException(DriveFailure.notAuthorized);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(c.status, SyncStatus.accessNeeded);
    });

    _run('fichier illisible ou plus récent : fileProblem', (async, b, c) {
      b.next = const SnapshotException(SnapshotFailure.unsupportedVersion);
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(c.status, SyncStatus.fileProblem);

      c.onManualSync();
      _tick(async, _s);
      expect(c.status, SyncStatus.synced);
    });

    _run('synchro manuelle : syncing au départ', (async, b, c) {
      c.onManualSyncStarted();
      expect(c.status, SyncStatus.syncing);
      c.onManualSync();
      _tick(async, _s);
      expect(c.status, SyncStatus.synced);
    });

    _run('synchro manuelle échouée : même politique que automatique', (
      async,
      b,
      c,
    ) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));

      c.onManualSyncStarted();
      c.onManualSyncFailed(const DriveException(DriveFailure.offline));
      expect(c.status, SyncStatus.offline);

      c.onManualSyncStarted();
      c.onManualSyncFailed();
      expect(c.status, SyncStatus.accessNeeded);

      c.onManualSyncStarted();
      c.onManualSyncFailed(const SnapshotException(SnapshotFailure.invalid));
      expect(c.status, SyncStatus.fileProblem);

      c.onManualSyncStarted();
      c.onManualSyncFailed(const DriveException(DriveFailure.quota));
      expect(c.status, SyncStatus.retrying);
    });

    _run('échec manuel hors-ligne : le retour du réseau relance', (
      async,
      b,
      c,
    ) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      final before = b.syncs;

      c.onManualSyncFailed(const DriveException(DriveFailure.offline));
      c.onNetworkRestored();
      _tick(async, _s);
      expect(b.syncs, before + 1);
      expect(c.status, SyncStatus.synced);
    });

    _run('échec manuel acces : la synchro automatique reste arrêtée', (
      async,
      b,
      c,
    ) {
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      final before = b.syncs;

      c.onManualSyncFailed();
      _tick(async, const Duration(hours: 1));
      c.onResumed();
      c.onNetworkRestored();
      _tick(async, _s);
      expect(b.syncs, before);
    });

    _run('désactivation : retour à synced', (async, b, c) {
      b.next = SyncOutcome.accessDenied;
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      expect(c.status, SyncStatus.accessNeeded);

      c.enabled = false;
      _tick(async, _s);
      expect(c.status, SyncStatus.synced);
    });
  });

  group('fin de vie', () {
    _run('dispose : plus aucune synchro', (async, b, c) {
      c.enabled = true;
      c.dispose();
      _tick(async, const Duration(minutes: 10));
      c.onResumed();
      expect(b.syncs, 0);
    });

    _run('coupé pendant une synchro : pas de suite', (async, b, c) {
      b.gate = Completer<void>();
      c.enabled = true;
      _tick(async, const Duration(seconds: 5));
      c.onNetworkRestored();
      c.enabled = false;

      final gate = b.gate!;
      b.gate = null;
      gate.complete();
      _tick(async, const Duration(minutes: 1));
      expect(b.syncs, 1);
    });
  });
}
