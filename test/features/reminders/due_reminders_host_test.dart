import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../helpers.dart';
import 'fake_reminder_scheduler.dart';

Future<void> _addDebt(AppDatabase db, String name, LocalDate due) async {
  final person = await PersonRepository(db, () => testNow).add(name: name);
  await DebtRepository(db, () => testNow).add(
    direction: DebtDirection.owedToMe,
    personId: person.id,
    amount: Money(5000, Currency.xof),
    date: LocalDate(2026, 11, 20),
    dueDate: due,
  );
}

Future<void> _seed(AppDatabase db) async {
  await SettingsRepository(db).setDueRemindersEnabled(true);
  await _addDebt(db, 'Awa', LocalDate(2026, 12, 20));
}

void main() {
  testWidgets('au démarrage, les rappels sont programmés', (tester) async {
    final scheduler = FakeReminderScheduler();
    await pumpApp(tester, reminderScheduler: scheduler, seed: _seed);

    expect(scheduler.scheduled, hasLength(2));
    expect(scheduler.scheduled.first.body, 'Awa : échéance dans 3 jours');
  });

  testWidgets('réglage désactivé : rien n\'est programmé', (tester) async {
    final scheduler = FakeReminderScheduler();
    await pumpApp(
      tester,
      reminderScheduler: scheduler,
      seed: (db) => _addDebt(db, 'Awa', LocalDate(2026, 12, 20)),
    );

    expect(scheduler.replaceCalls, 0);
    expect(scheduler.scheduled, isEmpty);
  });

  testWidgets('une dette ajoutée est reprogrammée après l\'attente', (
    tester,
  ) async {
    final scheduler = FakeReminderScheduler();
    final db = await pumpApp(tester, reminderScheduler: scheduler, seed: _seed);
    final before = scheduler.replaceCalls;

    await _addDebt(db, 'Moussa', LocalDate(2026, 12, 25));
    await tester.pump(const Duration(milliseconds: 500));
    expect(scheduler.replaceCalls, before);

    await tester.pump(const Duration(seconds: 2));
    expect(scheduler.replaceCalls, greaterThan(before));
    expect(scheduler.scheduled, hasLength(4));
  });

  testWidgets('retour au premier plan : recalcul', (tester) async {
    final scheduler = FakeReminderScheduler();
    await pumpApp(tester, reminderScheduler: scheduler, seed: _seed);
    final before = scheduler.replaceCalls;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(scheduler.replaceCalls, greaterThan(before));
  });

  testWidgets('textes en anglais', (tester) async {
    final scheduler = FakeReminderScheduler();
    await pumpApp(
      tester,
      locale: const Locale('en'),
      reminderScheduler: scheduler,
      seed: _seed,
    );

    expect(scheduler.scheduled.first.body, 'Awa: due in 3 days');
  });

  testWidgets('plateforme sans notifications : aucune action', (tester) async {
    final db = await pumpApp(tester, seed: _seed);
    await _addDebt(db, 'Moussa', LocalDate(2026, 12, 25));
    await tester.pump(const Duration(seconds: 3));
    // Aucun minuteur en attente : le test se termine sans erreur.
  });
}
