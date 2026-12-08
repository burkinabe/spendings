import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../data/reminder_providers.dart';
import '../domain/due_reminders.dart';

/// Tuile « Rappels d'échéance » des Réglages (D3 de l'étape 7.2) :
/// interrupteur, explication avant la permission, message en cas de refus.
/// Absente sur une plateforme sans notifications programmables.
class DueRemindersTile extends ConsumerWidget {
  const DueRemindersTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(dueRemindersSupportedProvider)) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final enabled = ref.watch(dueRemindersEnabledProvider).value ?? false;
    return SwitchListTile(
      key: const Key('dueRemindersTile'),
      secondary: const Icon(Icons.notifications_outlined),
      title: Text(l10n.dueRemindersTitle),
      subtitle: Text(l10n.dueRemindersSubtitle(reminderLeadDays, reminderHour)),
      isThreeLine: true,
      value: enabled,
      onChanged: (on) => on ? _activate(context, ref) : _deactivate(ref),
    );
  }

  Future<void> _activate(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dueRemindersExplainTitle),
        content: Text(l10n.dueRemindersExplainBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.dueRemindersExplainContinue),
          ),
        ],
      ),
    );
    if (proceed != true) return;
    final granted = await ref.read(dueReminderServiceProvider).enable(l10n);
    if (!granted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.dueRemindersDenied)));
    }
  }

  Future<void> _deactivate(WidgetRef ref) =>
      ref.read(dueReminderServiceProvider).disable();
}
