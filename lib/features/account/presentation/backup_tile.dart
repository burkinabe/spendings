import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/drive/drive_exception.dart';
import '../../../data/snapshot/snapshot_exception.dart';
import '../data/backup_service.dart';
import '../data/drive_providers.dart';
import '../data/restore_service.dart';

/// Tuiles « Sauvegarde » et « Restaurer depuis Drive » des Réglages (D5 de
/// l'étape 6.3, D1 et D6 de l'étape 6.4) : bouton « Sauvegarder maintenant »,
/// dernière sauvegarde, bouton de restauration et invitation à restaurer sur
/// un appareil vide. Absentes sans compte connecté (règle de l'étape 5.3).
class BackupTile extends ConsumerStatefulWidget {
  const BackupTile({super.key});

  @override
  ConsumerState<BackupTile> createState() => _BackupTileState();
}

class _BackupTileState extends ConsumerState<BackupTile> {
  _Action? _action;

  bool get _busy => _action != null;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(backupServiceProvider) == null) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final last = ref.watch(backupLastProvider).value;
    final invite = ref.watch(restoreAvailableProvider).value ?? false;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          key: const Key('backupTile'),
          leading: const Icon(Icons.cloud_upload_outlined),
          title: Text(l10n.backupTitle),
          subtitle: Text(
            _action == _Action.backup
                ? l10n.backupSaving
                : last == null
                ? l10n.backupNever
                : l10n.backupLast(
                    AppDateFormat.dateTime(context, last.savedAt.toLocal()),
                  ),
          ),
          trailing: _action == _Action.backup
              ? const _Spinner()
              : FilledButton.tonal(
                  key: const Key('backupNowButton'),
                  onPressed: _busy ? null : _backup,
                  child: Text(l10n.backupNow),
                ),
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

  /// Sauvegarde sur geste de l'utilisateur ; un second appui est ignoré
  /// pendant l'envoi.
  Future<void> _backup() async {
    if (_busy) return;
    final service = ref.read(backupServiceProvider);
    if (service == null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    setState(() => _action = _Action.backup);
    try {
      var outcome = await service.backup();
      if (outcome == BackupOutcome.confirmationRequired) {
        // L'indicateur s'arrête pendant la question posée à l'utilisateur.
        if (!mounted) return;
        setState(() => _action = null);
        if (!await _confirmOverwrite() || !mounted) return;
        setState(() => _action = _Action.backup);
        outcome = await service.backup(confirmOverwrite: true);
      }
      switch (outcome) {
        case BackupOutcome.saved:
          ref.invalidate(backupLastProvider);
          say(l10n.backupSuccess);
        case BackupOutcome.accessDenied:
          say(l10n.backupErrorDenied);
        case BackupOutcome.confirmationRequired:
          // Modifié une seconde fois pendant la confirmation : on ne boucle
          // pas, l'utilisateur relance.
          say(l10n.backupErrorOther);
      }
    } on DriveException catch (error) {
      say(switch (error.failure) {
        DriveFailure.offline => l10n.backupErrorOffline,
        DriveFailure.quota => l10n.backupErrorQuota,
        DriveFailure.notAuthorized => l10n.backupErrorDenied,
        _ => l10n.backupErrorOther,
      });
    } on Object {
      say(l10n.backupErrorOther);
    } finally {
      if (mounted) setState(() => _action = null);
    }
  }

  Future<bool> _confirmOverwrite() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupOverwriteTitle),
        content: Text(l10n.backupOverwriteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('backupOverwriteConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.backupOverwriteConfirm),
          ),
        ],
      ),
    );
    return confirmed == true;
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
            ..invalidate(backupLastProvider)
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

enum _Action { backup, restore }

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 24,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
