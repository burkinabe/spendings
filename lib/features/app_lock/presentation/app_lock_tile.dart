import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../data/app_authenticator.dart';
import '../data/app_lock_controller.dart';

/// Tuile « Verrouiller l'app » des Réglages (D1 et D6 de l'étape 7.5).
/// Absente sur une plateforme sans écran de verrouillage.
class AppLockTile extends ConsumerWidget {
  const AppLockTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(appAuthenticatorProvider).supported) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final enabled = ref.watch(appLockProvider.select((s) => s.enabled));
    return SwitchListTile(
      key: const Key('appLockTile'),
      secondary: const Icon(Icons.lock_outline),
      title: Text(l10n.appLockTitle),
      subtitle: Text(l10n.appLockSubtitle),
      isThreeLine: true,
      value: enabled,
      onChanged: (on) => _toggle(context, ref, on),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool on) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(appLockProvider.notifier);
    final outcome = on
        ? await controller.enable(l10n.appLockReasonEnable)
        : await controller.disable(l10n.appLockReasonDisable);
    if (outcome == AuthOutcome.unavailable) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.appLockUnavailable)));
    }
  }
}
