import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/presentation/debt_detail_screen.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';

import '../../helpers.dart';
import 'fake_reminder_scheduler.dart';

Future<String> _debt(AppDatabase db) async {
  final person = await PersonRepository(db, () => testNow).add(name: 'Awa');
  final debt = await DebtRepository(db, () => testNow).add(
    direction: DebtDirection.owedToMe,
    personId: person.id,
    amount: Money(5000, Currency.xof),
    date: LocalDate(2026, 11, 20),
    dueDate: LocalDate(2026, 12, 20),
  );
  return debt.id;
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.text('Réglages').last);
  await tester.pumpAndSettle();
}

Finder get _tile => find.byKey(const Key('dueRemindersTile'));

void main() {
  testWidgets('tuile masquée sans plateforme compatible', (tester) async {
    await pumpApp(tester);
    await _openSettings(tester);
    expect(_tile, findsNothing);
  });

  testWidgets('désactivée par défaut, avec son explication', (tester) async {
    await pumpApp(tester, reminderScheduler: FakeReminderScheduler());
    await _openSettings(tester);

    expect(_tile, findsOneWidget);
    expect(tester.widget<SwitchListTile>(_tile).value, isFalse);
    expect(find.text("Rappels d'échéance"), findsOneWidget);
    expect(find.textContaining('3 jours avant'), findsOneWidget);
  });

  testWidgets('activation : explication, permission, rappels programmés', (
    tester,
  ) async {
    final scheduler = FakeReminderScheduler();
    final db = await pumpApp(tester, reminderScheduler: scheduler, seed: _debt);
    await _openSettings(tester);

    await tester.tap(_tile);
    await tester.pumpAndSettle();
    expect(find.text('Activer les rappels ?'), findsOneWidget);
    expect(scheduler.permissionRequests, 0);

    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();

    expect(scheduler.permissionRequests, 1);
    expect(tester.widget<SwitchListTile>(_tile).value, isTrue);
    expect(scheduler.scheduled, hasLength(2));
    expect(await SettingsRepository(db).dueRemindersEnabled(), isTrue);
  });

  testWidgets('explication annulée : aucune permission demandée', (
    tester,
  ) async {
    final scheduler = FakeReminderScheduler();
    await pumpApp(tester, reminderScheduler: scheduler);
    await _openSettings(tester);

    await tester.tap(_tile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    expect(scheduler.permissionRequests, 0);
    expect(tester.widget<SwitchListTile>(_tile).value, isFalse);
  });

  testWidgets('permission refusée : interrupteur désactivé et message', (
    tester,
  ) async {
    final scheduler = FakeReminderScheduler(grant: false, hasGrant: false);
    final db = await pumpApp(tester, reminderScheduler: scheduler, seed: _debt);
    await _openSettings(tester);

    await tester.tap(_tile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(_tile).value, isFalse);
    expect(find.textContaining('Notifications refusées'), findsOneWidget);
    expect(scheduler.scheduled, isEmpty);
    expect(await SettingsRepository(db).dueRemindersEnabled(), isFalse);
  });

  testWidgets('désactivation : tout est annulé', (tester) async {
    final scheduler = FakeReminderScheduler();
    await pumpApp(
      tester,
      reminderScheduler: scheduler,
      seed: (db) async {
        await _debt(db);
        await SettingsRepository(db).setDueRemindersEnabled(true);
      },
    );
    await _openSettings(tester);
    expect(tester.widget<SwitchListTile>(_tile).value, isTrue);
    expect(scheduler.scheduled, isNotEmpty);

    await tester.tap(_tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(_tile).value, isFalse);
    expect(scheduler.scheduled, isEmpty);
  });

  testWidgets('textes en anglais', (tester) async {
    await pumpApp(
      tester,
      locale: const Locale('en'),
      reminderScheduler: FakeReminderScheduler(),
    );
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    expect(find.text('Due date reminders'), findsOneWidget);
    expect(find.textContaining('3 days before'), findsOneWidget);
  });

  group('toucher une notification', () {
    testWidgets('ouvre le détail de la dette', (tester) async {
      final scheduler = FakeReminderScheduler();
      late String id;
      await pumpApp(
        tester,
        reminderScheduler: scheduler,
        seed: (db) async => id = await _debt(db),
      );

      scheduler.tapController.add(id);
      await tester.pumpAndSettle();

      expect(find.byType(DebtDetailScreen), findsOneWidget);
    });

    testWidgets('app lancée à froid par la notification', (tester) async {
      final scheduler = FakeReminderScheduler();
      late String id;
      await pumpApp(
        tester,
        reminderScheduler: scheduler,
        seed: (db) async {
          id = await _debt(db);
          scheduler.launchPayload = id;
        },
      );

      expect(find.byType(DebtDetailScreen), findsOneWidget);
    });

    testWidgets('dette introuvable : onglet Dettes', (tester) async {
      final scheduler = FakeReminderScheduler();
      await pumpApp(tester, reminderScheduler: scheduler);

      scheduler.tapController.add('inconnue');
      await tester.pumpAndSettle();

      expect(find.byType(DebtDetailScreen), findsNothing);
      expect(find.text('Je dois'), findsWidgets);
    });
  });
}
