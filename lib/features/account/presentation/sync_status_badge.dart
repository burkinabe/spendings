import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/drive_providers.dart';
import 'sync_status_text.dart';

/// Pastille discrète sur [child] (l'icône de l'onglet Réglages) quand la
/// synchro automatique est arrêtée et demande une action (accès à renouveler
/// ou fichier illisible) ; étape 6.8, D5. Rien dans les autres états, ni sans
/// compte.
class SyncStatusBadge extends ConsumerWidget {
  const SyncStatusBadge({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(autoSyncActiveProvider);
    final status = ref.watch(syncStatusProvider).value;
    final show = active && status != null && syncStatusNeedsAction(status);
    return Badge(
      key: const Key('syncStatusBadge'),
      isLabelVisible: show,
      smallSize: 8,
      child: child,
    );
  }
}
