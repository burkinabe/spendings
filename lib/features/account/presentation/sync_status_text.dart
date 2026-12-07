import 'package:material_ui/material_ui.dart';

import '../../../core/format/date_format.dart';
import '../../../core/l10n/l10n.dart';
import '../data/auto_sync_coordinator.dart';

/// Texte de l'état de synchro (étape 6.8, D2).
///
/// [savedAt] : dernière synchro réussie (`null` = jamais) ; [now] : l'heure
/// de référence du texte relatif. Fixe, sans détail technique, e-mail ni
/// contenu (D6).
String syncStatusText(
  BuildContext context,
  SyncStatus status, {
  required DateTime? savedAt,
  required DateTime now,
}) {
  final l10n = context.l10n;
  switch (status) {
    case SyncStatus.syncing:
      return l10n.syncing;
    case SyncStatus.offline:
      return l10n.syncStatusOffline;
    case SyncStatus.retrying:
      return l10n.syncStatusRetrying;
    case SyncStatus.accessNeeded:
      return l10n.syncStatusAccess;
    case SyncStatus.fileProblem:
      return l10n.syncStatusFile;
    case SyncStatus.synced:
      if (savedAt == null) return l10n.syncNever;
      final elapsed = now.difference(savedAt);
      if (elapsed < const Duration(minutes: 1)) return l10n.syncStatusJustNow;
      if (elapsed < const Duration(hours: 1)) {
        return l10n.syncStatusMinutes(elapsed.inMinutes);
      }
      if (elapsed < const Duration(hours: 24)) {
        return l10n.syncStatusHours(elapsed.inHours);
      }
      return l10n.syncLast(AppDateFormat.dateTime(context, savedAt.toLocal()));
  }
}

/// L'état demande-t-il une action de l'utilisateur (« Réessayer », pastille) ?
bool syncStatusNeedsAction(SyncStatus status) =>
    status == SyncStatus.accessNeeded || status == SyncStatus.fileProblem;
