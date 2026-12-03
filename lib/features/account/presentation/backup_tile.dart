import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/drive/drive_exception.dart';
import '../data/backup_service.dart';
import '../data/drive_providers.dart';

/// Tuile « Sauvegarde » des Réglages (D5 de l'étape 6.3) : bouton
/// « Sauvegarder maintenant », dernière sauvegarde et erreurs. Absente sans
/// compte connecté (règle de l'étape 5.3).
class BackupTile extends ConsumerStatefulWidget {
  const BackupTile({super.key});

  @override
  ConsumerState<BackupTile> createState() => _BackupTileState();
}

class _BackupTileState extends ConsumerState<BackupTile> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(backupServiceProvider) == null) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final last = ref.watch(backupLastProvider).value;
    return ListTile(
      key: const Key('backupTile'),
      leading: const Icon(Icons.cloud_upload_outlined),
      title: Text(l10n.backupTitle),
      subtitle: Text(
        _busy
            ? l10n.backupSaving
            : last == null
            ? l10n.backupNever
            : l10n.backupLast(
                AppDateFormat.dateTime(context, last.savedAt.toLocal()),
              ),
      ),
      trailing: _busy
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : FilledButton.tonal(
              key: const Key('backupNowButton'),
              onPressed: _backup,
              child: Text(l10n.backupNow),
            ),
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

    setState(() => _busy = true);
    try {
      var outcome = await service.backup();
      if (outcome == BackupOutcome.confirmationRequired) {
        // L'indicateur s'arrête pendant la question posée à l'utilisateur.
        if (!mounted) return;
        setState(() => _busy = false);
        if (!await _confirmOverwrite() || !mounted) return;
        setState(() => _busy = true);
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
      if (mounted) setState(() => _busy = false);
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
}
