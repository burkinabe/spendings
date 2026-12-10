import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../data/app_lock_controller.dart';
import '../data/secure_window.dart';

/// Place l'écran de verrou à la place de l'app tant qu'elle est verrouillée
/// (D4 de l'étape 7.5) : le contenu n'est pas construit, et le bouton retour
/// d'Android quitte l'app (aucun navigateur à dépiler). Suit aussi le cycle
/// de vie (D3) et le masquage de l'aperçu (D5).
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final controller = ref.read(appLockProvider.notifier);
        switch (state) {
          case AppLifecycleState.paused:
            controller.onPaused();
          case AppLifecycleState.resumed:
            controller.onResumed();
          default:
            break;
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Ouvre l'invite système. Annulée, l'écran reste et le bouton la relance.
  Future<void> _unlock() async {
    final reason = context.l10n.appLockReasonUnlock;
    await ref.read(appLockProvider.notifier).unlock(reason);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appLockProvider, (previous, next) {
      // Invite automatique à chaque passage à « verrouillé ».
      final wasLocked = previous != null && previous.ready && previous.locked;
      if (next.ready && next.locked && !wasLocked) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ref.read(appLockProvider).locked) _unlock();
        });
      }
      // Aperçu masqué seulement quand le réglage est lu et activé.
      if (next.ready && next.enabled != (previous?.enabled ?? false)) {
        ref.read(secureWindowProvider).setSecure(next.enabled);
      }
    });
    final state = ref.watch(appLockProvider);
    if (!state.locked) return widget.child;
    return _LockScreen(ready: state.ready, onUnlock: _unlock);
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.ready, required this.onUnlock});

  final bool ready;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      key: const Key('appLockScreen'),
      body: SafeArea(
        child: Center(
          child: ready
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.appLockLockedTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const Key('appLockUnlock'),
                      onPressed: onUnlock,
                      icon: const Icon(Icons.lock_open),
                      label: Text(l10n.appLockUnlockButton),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}
