import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../debts/data/debt_repository.dart';
import '../../settings/data/settings_repository.dart';
import 'due_reminder_service.dart';
import 'reminder_scheduler.dart';

/// Service de programmation des rappels d'échéance (étape 7.2).
final dueReminderServiceProvider = Provider<DueReminderService>((ref) {
  return DueReminderService(
    scheduler: ref.watch(reminderSchedulerProvider),
    loadDebts: ref.watch(debtRepositoryProvider).listAll,
    settings: ref.watch(settingsRepositoryProvider),
    now: ref.watch(clockProvider),
  );
});

/// Les rappels d'échéance sont disponibles sur cette plateforme (D3).
final dueRemindersSupportedProvider = Provider<bool>(
  (ref) => ref.watch(reminderSchedulerProvider).supported,
);

/// Réglage « Rappels d'échéance » en direct (D3).
final dueRemindersEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchDueRemindersEnabled(),
);
