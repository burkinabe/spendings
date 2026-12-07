import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/database/database_providers.dart';
import '../../../data/drive/drive_exception.dart';
import '../../../data/snapshot/snapshot_exception.dart';
import '../data/auto_sync_coordinator.dart';
import '../data/backup_state.dart';
import '../data/drive_providers.dart';
import '../data/restore_service.dart';
import '../data/sync_service.dart';
import 'sync_status_text.dart';

/// Tuiles « Synchronisation » et « Restaurer depuis Drive » des Réglages
/// (D4 de l'étape 6.6, D1 et D6 de l'étape 6.4) : bouton « Synchroniser »,
/// dernière synchronisation, bouton de restauration et invitation à restaurer
/// sur un appareil vide. Absentes sans compte connecté (règle de l'étape 5.3).
class SyncTile extends ConsumerStatefulWidget {
  const SyncTile({super.key});

  @override
  ConsumerState<SyncTile> createState() => _SyncTileState();
}

class _SyncTileState extends ConsumerState<SyncTile> {
  _Action? _action;

  bool get _busy => _action != null;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(syncServiceProvider) == null) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final last = ref.watch(syncLastProvider).value;
    final invite = ref.watch(restoreAvailableProvider).value ?? false;
    // État détaillé seulement quand la synchro automatique est active (D2 de
    // l'étape 6.8) ; sinon la tuile reste celle de la 6.6.
    final active = ref.watch(autoSyncActiveProvider);
    final status = active
        ? ref.watch(syncStatusProvider).value ?? SyncStatus.synced
        : SyncStatus.synced;
    if (active) ref.watch(minuteTickProvider);
    final retry = active && syncStatusNeedsAction(status);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          key: const Key('syncTile'),
          leading: const Icon(Icons.sync),
          title: Text(l10n.syncTitle),
          subtitle: Text(
            _action == _Action.sync
                ? l10n.syncing
                : active
                ? syncStatusText(
                    context,
                    status,
                    savedAt: last?.savedAt,
                    now: ref.watch(clockProvider)(),
                  )
                : last == null
                ? l10n.syncNever
                : l10n.syncLast(
                    AppDateFormat.dateTime(context, last.savedAt.toLocal()),
                  ),
          ),
          trailing: _action == _Action.sync
              ? const _Spinner()
              : FilledButton.tonal(
                  key: const Key('syncNowButton'),
                  onPressed: _busy ? null : _sync,
                  child: Text(retry ? l10n.syncRetry : l10n.syncNow),
                ),
        ),
        // Proposée seulement une fois la première synchro réussie (D2 de
        // l'étape 6.7) : le consentement Drive est alors déjà donné.
        if (last != null)
          SwitchListTile(
            key: const Key('autoSyncSwitch'),
            secondary: const Icon(Icons.autorenew),
            title: Text(l10n.autoSyncTitle),
            subtitle: Text(l10n.autoSyncSubtitle),
            value: !(ref.watch(autoSyncOffProvider).value ?? false),
            onChanged: (on) =>
                BackupStateStore(ref.read(appDatabaseProvider))
                    .setAutoSyncOff(!on),
          ),
        ListTile(
          key: const Key('restoreTile'),
          leading: const Icon(Icons.cloud_download_outlined),
          title: Text(l10n.restoreTitle),
          subtitle: Text(
            _action == _Action.restore
                ? l10n.restoring
                : invite
                ? l10n.restoreInviteSubtitle
                : l10n.restoreSubtitle,
          ),
          trailing: _action == _Action.restore
              ? const _Spinner()
              : (invite ? FilledButton.new : FilledButton.tonal)(
                  key: const Key('restoreButton'),
                  onPressed: _busy ? null : _restore,
                  child: Text(l10n.restoreButton),
                ),
        ),
      ],
    );
  }

  /// Synchro sur geste de l'utilisateur ; un second appui est ignoré pendant
  /// l'opération.
  Future<void> _sync() async {
    if (_busy) return;
    final service = ref.read(syncServiceProvider);
    if (service == null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    final coordinator = ref.read(autoSyncCoordinatorProvider);
    setState(() => _action = _Action.sync);
    coordinator.onManualSyncStarted();
    try {
      switch (await service.sync()) {
        case SyncOutcome.synced:
          ref.read(autoSyncCoordinatorProvider).onManualSync();
          ref
            ..invalidate(syncLastProvider)
            ..invalidate(restoreAvailableProvider);
          say(l10n.syncSuccess);
        case SyncOutcome.retryLater:
          coordinator.onManualSyncFailed(
            const DriveException(DriveFailure.other),
          );
          say(l10n.syncRetryLater);
        case SyncOutcome.accessDenied:
          coordinator.onManualSyncFailed();
          say(l10n.syncErrorDenied);
      }
    } on SnapshotException catch (error) {
      coordinator.onManualSyncFailed(error);
      say(switch (error.failure) {
        SnapshotFailure.unsupportedVersion => l10n.syncErrorNewer,
        SnapshotFailure.invalid => l10n.syncErrorInvalid,
      });
    } on DriveException catch (error) {
      coordinator.onManualSyncFailed(error);
      say(switch (error.failure) {
        DriveFailure.offline => l10n.syncErrorOffline,
        DriveFailure.quota => l10n.syncErrorQuota,
        DriveFailure.notAuthorized => l10n.syncErrorDenied,
        _ => l10n.syncErrorOther,
      });
    } on Object catch (error) {
      coordinator.onManualSyncFailed(error);
      say(l10n.syncErrorOther);
    } finally {
      if (mounted) setState(() => _action = null);
    }
  }

  /// Restauration sur geste de l'utilisateur (D1 de l'étape 6.4).
  Future<void> _restore() async {
    if (_busy) return;
    final service = ref.read(restoreServiceProvider);
    if (service == null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    setState(() => _action = _Action.restore);
    try {
      var outcome = await service.restore();
      if (outcome == RestoreOutcome.confirmationRequired) {
        if (!mounted) return;
        setState(() => _action = null);
        if (!await _confirmRestore() || !mounted) return;
        setState(() => _action = _Action.restore);
        outcome = await service.restore(confirmOverwrite: true);
      }
      switch (outcome) {
        case RestoreOutcome.restored:
          ref
            ..invalidate(syncLastProvider)
            ..invalidate(restoreAvailableProvider);
          say(l10n.restoreSuccess);
        case RestoreOutcome.noBackup:
          say(l10n.restoreNone);
        case RestoreOutcome.accessDenied:
          say(l10n.restoreErrorDenied);
        case RestoreOutcome.confirmationRequired:
          say(l10n.restoreErrorOther);
      }
    } on SnapshotException catch (error) {
      say(switch (error.failure) {
        SnapshotFailure.unsupportedVersion => l10n.restoreErrorNewer,
        SnapshotFailure.invalid => l10n.restoreErrorInvalid,
      });
    } on DriveException catch (error) {
      say(switch (error.failure) {
        DriveFailure.offline => l10n.restoreErrorOffline,
        DriveFailure.quota => l10n.restoreErrorQuota,
        DriveFailure.notAuthorized => l10n.restoreErrorDenied,
        _ => l10n.restoreErrorOther,
      });
    } on Object {
      say(l10n.restoreErrorOther);
    } finally {
      if (mounted) setState(() => _action = null);
    }
  }

  Future<bool> _confirmRestore() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.restoreConfirmTitle),
        content: Text(l10n.restoreConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('restoreConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.restoreConfirmButton),
          ),
        ],
      ),
    );
    return confirmed == true;
  }
}

enum _Action { sync, restore }

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 24,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
