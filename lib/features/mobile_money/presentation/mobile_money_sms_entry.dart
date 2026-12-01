import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';

import '../../../core/l10n/l10n.dart';
import '../../settings/data/settings_repository.dart';
import '../data/mobile_money_sms_providers.dart';
import '../data/sms_permission_service.dart';
import '../domain/mobile_money_sms_state.dart';
import 'mobile_money_sms_screen.dart';
import 'sms_history_import_screen.dart';

/// Tuile « Mobile Money (SMS) » des Réglages : interrupteur et état (D1, D6,
/// D7 de la phase 4.6). Absente hors Android ou tant que l'état est inconnu.
class MobileMoneySmsTile extends ConsumerWidget {
  const MobileMoneySmsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mobileMoneySmsStateProvider).value;
    if (state == null || state == MobileMoneySmsState.unavailable) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    return SwitchListTile(
      key: const Key('mobileMoneySmsTile'),
      secondary: const Icon(Icons.sms_outlined),
      title: Text(l10n.mobileMoneySmsTitle),
      subtitle: Text(switch (state) {
        MobileMoneySmsState.enabled => l10n.mobileMoneySmsStateEnabled,
        MobileMoneySmsState.permissionRevoked =>
          l10n.mobileMoneySmsStateRevoked,
        _ => l10n.mobileMoneySmsStateDisabled,
      }),
      isThreeLine: state == MobileMoneySmsState.enabled,
      value: state == MobileMoneySmsState.enabled,
      onChanged: (on) => on
          ? _activate(context, ScaffoldMessenger.of(context))
          : _deactivate(context, ref),
    );
  }

  Future<void> _activate(
    BuildContext context,
    ScaffoldMessengerState messenger,
  ) async {
    final message = context.l10n.mobileMoneySmsActivated;
    if (await openMobileMoneySmsActivation(context)) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
      // Proposition d'import des 30 derniers jours (D3 de l'étape 4.8).
      if (context.mounted) await offerSmsHistoryImport(context);
    }
  }

  /// Désactiver : confirmation, réglage à `false`, rien d'autre supprimé.
  /// Android ne permet pas à l'app de retirer sa permission : si elle est
  /// toujours accordée, le message propose d'ouvrir les réglages Android
  /// (D7).
  Future<void> _deactivate(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.mobileMoneySmsDisableTitle),
        content: Text(l10n.mobileMoneySmsDisableBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.mobileMoneySmsDisable),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(settingsRepositoryProvider).setMobileMoneySmsEnabled(false);
    final permissions = ref.read(smsPermissionServiceProvider);
    final stillGranted =
        await permissions.status() == SmsPermissionStatus.granted;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.mobileMoneySmsDisabled),
          action: stillGranted
              ? SnackBarAction(
                  label: l10n.mobileMoneySmsAndroidSettings,
                  onPressed: permissions.openSettings,
                )
              : null,
        ),
      );
  }
}

/// Carte d'invitation en tête de la boîte « À valider », tant que la
/// lecture n'est pas active (D2 de la phase 4.6). [onActivated] est appelé
/// une fois la lecture activée.
class MobileMoneySmsInboxCard extends ConsumerWidget {
  const MobileMoneySmsInboxCard({required this.onActivated, super.key});

  final VoidCallback onActivated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mobileMoneySmsStateProvider).value;
    if (state != MobileMoneySmsState.disabled &&
        state != MobileMoneySmsState.permissionRevoked) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Card(
      key: const Key('mobileMoneySmsInboxCard'),
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.sms_outlined,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    state == MobileMoneySmsState.permissionRevoked
                        ? l10n.mobileMoneySmsInboxRevoked
                        : l10n.mobileMoneySmsHeadline,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () async {
                  if (await openMobileMoneySmsActivation(context)) {
                    onActivated();
                    // Proposition d'import (D3 de l'étape 4.8).
                    if (context.mounted) await offerSmsHistoryImport(context);
                  }
                },
                child: Text(l10n.mobileMoneySmsActivate),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tuile « Importer d'anciens SMS » des Réglages, sous l'interrupteur, seulement
/// quand la lecture est active (D1 de l'étape 4.8).
class SmsHistoryImportTile extends ConsumerWidget {
  const SmsHistoryImportTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mobileMoneySmsStateProvider).value;
    if (state != MobileMoneySmsState.enabled) return const SizedBox.shrink();
    final l10n = context.l10n;
    return ListTile(
      key: const Key('smsHistoryImportTile'),
      leading: const Icon(Icons.history),
      title: Text(l10n.smsHistoryTitle),
      subtitle: Text(l10n.smsHistoryTileSubtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push<void>(AppRoutes.smsHistoryImport),
    );
  }
}
