import 'dart:async';

import '../../../l10n/app_localizations.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/domain/debt.dart';
import '../../settings/data/settings_repository.dart';
import '../domain/due_reminders.dart';
import 'reminder_scheduler.dart';

/// Programme les rappels d'échéance (étape 7.2, D1 à D6).
///
/// Adaptateur fin entre les dettes, [computeDueReminders] et le
/// [ReminderScheduler]. Toutes les opérations passent l'une après l'autre
/// pour qu'un recalcul ne coupe pas un autre en cours. Ne journalise rien :
/// ni nom, ni montant (D7).
class DueReminderService {
  DueReminderService({
    required this.scheduler,
    required this.loadDebts,
    required this.settings,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ReminderScheduler scheduler;

  /// Dettes non supprimées avec leur personne et le total remboursé.
  final Future<List<DebtWithPerson>> Function() loadDebts;

  final SettingsRepository settings;
  final DateTime Function() _now;

  Future<void> _tail = Future.value();

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Recalcule et reprogramme tous les rappels : annule l'existant puis
  /// programme l'ensemble, donc idempotent (D2). Sans effet si le réglage
  /// est désactivé ou la plateforme ne programme pas de notifications ; si
  /// la permission a été retirée dans le système, les rappels sont annulés.
  Future<void> resync(AppLocalizations l10n) => _serialize(() => _resync(l10n));

  Future<void> _resync(AppLocalizations l10n) async {
    if (!scheduler.supported || !await settings.dueRemindersEnabled()) return;
    if (!await scheduler.hasPermission()) {
      await scheduler.cancelAll();
      return;
    }
    final reminders = computeDueReminders(await loadDebts(), _now());
    await scheduler.replaceAll([
      for (final reminder in reminders)
        ScheduledReminder(
          id: reminder.notificationId,
          at: reminder.at,
          title: l10n.reminderTitle(
            reminder.direction == DebtDirection.iOwe ? 'iOwe' : 'owedToMe',
          ),
          body: _body(l10n, reminder),
          payload: reminder.debtId,
        ),
    ], channelName: l10n.reminderChannelName);
  }

  String _body(AppLocalizations l10n, DueReminder reminder) {
    final name = reminder.personName ?? l10n.reminderNoPerson;
    return switch (reminder.kind) {
      ReminderKind.soon => l10n.reminderBodySoon(name, reminderLeadDays),
      ReminderKind.today => l10n.reminderBodyToday(name),
    };
  }

  /// Active les rappels (D3) : demande la permission, puis mémorise le
  /// réglage et programme. `false` si la permission est refusée : le
  /// réglage reste désactivé et rien n'est programmé.
  Future<bool> enable(AppLocalizations l10n) => _serialize(() async {
    if (!scheduler.supported) return false;
    if (!await scheduler.requestPermission()) return false;
    await settings.setDueRemindersEnabled(true);
    await _resync(l10n);
    return true;
  });

  /// Désactive les rappels et annule tous ceux qui sont en attente.
  Future<void> disable() => _serialize(() async {
    await settings.setDueRemindersEnabled(false);
    if (scheduler.supported) await scheduler.cancelAll();
  });
}
