import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/data/drive/drive_exception.dart';
import 'package:spendings/features/account/data/auto_sync_coordinator.dart';
import 'package:spendings/features/account/data/drive_providers.dart';
import 'package:spendings/features/account/data/sync_service.dart';

AutoSyncCoordinator _coordinator() => AutoSyncCoordinator(
  sync: () async => SyncOutcome.synced,
  currentFingerprint: () async => 'a',
  lastFingerprint: () async => 'a',
);

void main() {
  test('syncStatusProvider : valeur initiale puis changements', () async {
    final coordinator = _coordinator();
    final container = ProviderContainer(
      overrides: [autoSyncCoordinatorProvider.overrideWithValue(coordinator)],
    );
    addTearDown(container.dispose);
    final seen = <SyncStatus>[];
    container.listen(
      syncStatusProvider,
      (_, next) => next.whenData(seen.add),
      fireImmediately: true,
    );

    await Future<void>.delayed(Duration.zero);
    expect(container.read(syncStatusProvider).value, SyncStatus.synced);

    coordinator.onManualSyncStarted();
    await Future<void>.delayed(Duration.zero);
    expect(container.read(syncStatusProvider).value, SyncStatus.syncing);

    coordinator.onManualSyncFailed(const DriveException(DriveFailure.offline));
    await Future<void>.delayed(Duration.zero);
    expect(container.read(syncStatusProvider).value, SyncStatus.offline);
    expect(seen, [SyncStatus.synced, SyncStatus.syncing, SyncStatus.offline]);
  });

  test('minuteTickProvider : un tic par minute, arrêté sans écouteur', () {
    fakeAsync((async) {
      final container = ProviderContainer();
      final ticks = <DateTime>[];
      final subscription = container.listen(
        minuteTickProvider,
        (_, next) => next.whenData(ticks.add),
      );

      async.elapse(const Duration(seconds: 59));
      expect(ticks, isEmpty);
      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(ticks, hasLength(1));
      async.elapse(const Duration(minutes: 1));
      async.flushMicrotasks();
      expect(ticks.length, greaterThanOrEqualTo(2));

      subscription.close();
      async.flushMicrotasks();
      container.dispose();
      expect(async.pendingTimers, isEmpty);
    });
  });
}
