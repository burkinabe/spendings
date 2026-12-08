import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';
import 'package:spendings/features/reminders/data/due_reminder_service.dart';
import 'package:spendings/features/reminders/data/reminder_scheduler.dart';
import 'package:spendings/features/settings/data/settings_repository.dart';
import 'package:spendings/l10n/app_localizations.dart';

import '../../helpers.dart';
import 'fake_reminder_scheduler.dart';

void main() {
  late AppDatabase db;
  late DebtRepository debts;
  late RepaymentRepository repayments;
  late PersonRepository people;
  late SettingsRepository settings;
  late FakeReminderScheduler scheduler;
  late DueReminderService service;
  final now = DateTime(2026, 12, 10, 8);
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() {
    db = memoryDatabase();
    debts = DebtRepository(db, () => now);
    repayments = RepaymentRepository(db, () => now);
    people = PersonRepository(db, () => now);
    settings = SettingsRepository(db);
    scheduler = FakeReminderScheduler();
    service = DueReminderService(
      scheduler: scheduler,
      loadDebts: debts.listAll,
      settings: settings,
      now: () => now,
    );
  });

  tearDown(() => db.close());

  Future<Debt> lend(
    String name,
    int minor, {
    LocalDate? due,
    DebtDirection direction = DebtDirection.owedToMe,
  }) async {
    final person = await people.add(name: name);
    return debts.add(
      direction: direction,
      personId: person.id,
      amount: Money(minor, Currency.xof),
      date: LocalDate(2026, 12, 1),
      dueDate: due,
    );
  }

  group('désactivé par défaut', () {
    test('resync ne programme rien', () async {
      await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await service.resync(fr);
      expect(scheduler.replaceCalls, 0);
      expect(scheduler.scheduled, isEmpty);
      expect(await settings.dueRemindersEnabled(), isFalse);
    });

    test('plateforme sans notifications : activation impossible', () async {
      final unsupported = DueReminderService(
        scheduler: const UnsupportedReminderScheduler(),
        loadDebts: debts.listAll,
        settings: settings,
        now: () => now,
      );
      expect(await unsupported.enable(fr), isFalse);
      expect(await settings.dueRemindersEnabled(), isFalse);
    });
  });

  group('activation', () {
    test(
      'permission accordée : réglage mémorisé et rappels programmés',
      () async {
        await lend('Awa', 5000, due: LocalDate(2026, 12, 20));

        expect(await service.enable(fr), isTrue);

        expect(scheduler.permissionRequests, 1);
        expect(await settings.dueRemindersEnabled(), isTrue);
        expect(scheduler.scheduled, hasLength(2));
        expect(scheduler.scheduled.map((r) => r.at), [
          DateTime(2026, 12, 17, 9),
          DateTime(2026, 12, 20, 9),
        ]);
      },
    );

    test('permission refusée : réglage désactivé, rien de programmé', () async {
      scheduler.grant = false;
      scheduler.hasGrant = false;
      await lend('Awa', 5000, due: LocalDate(2026, 12, 20));

      expect(await service.enable(fr), isFalse);

      expect(await settings.dueRemindersEnabled(), isFalse);
      expect(scheduler.replaceCalls, 0);
      expect(scheduler.scheduled, isEmpty);
    });

    test('désactiver annule tout et mémorise le réglage', () async {
      await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await service.enable(fr);

      await service.disable();

      expect(await settings.dueRemindersEnabled(), isFalse);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.cancelCalls, 1);
      await service.resync(fr);
      expect(scheduler.scheduled, isEmpty);
    });

    test('permission retirée dans le système : tout est annulé', () async {
      await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await service.enable(fr);
      scheduler.hasGrant = false;

      await service.resync(fr);

      expect(scheduler.scheduled, isEmpty);
      expect(await settings.dueRemindersEnabled(), isTrue);
    });
  });

  group('recalcul', () {
    setUp(() async {
      scheduler.grant = true;
      await service.enable(fr);
    });

    test('idempotent', () async {
      await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await service.resync(fr);
      final first = scheduler.scheduled.map((r) => (r.id, r.at)).toList();
      await service.resync(fr);
      expect(scheduler.scheduled.map((r) => (r.id, r.at)).toList(), first);
      expect(scheduler.scheduled, hasLength(2));
    });

    test('échéance modifiée : anciens rappels remplacés', () async {
      final debt = await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await service.resync(fr);
      await debts.update(
        id: debt.id,
        direction: debt.direction,
        personId: debt.personId,
        amount: debt.amount,
        date: debt.date,
        dueDate: LocalDate(2026, 12, 30),
      );

      await service.resync(fr);

      expect(scheduler.scheduled.map((r) => r.at), [
        DateTime(2026, 12, 27, 9),
        DateTime(2026, 12, 30, 9),
      ]);
    });

    test('dette soldée par un remboursement : plus de rappel', () async {
      final debt = await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await service.resync(fr);
      await repayments.add(
        debtId: debt.id,
        amount: Money(5000, Currency.xof),
        date: LocalDate(2026, 12, 9),
      );

      await service.resync(fr);

      expect(scheduler.scheduled, isEmpty);
    });

    test('dette supprimée : plus de rappel', () async {
      final debt = await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await service.resync(fr);
      await debts.delete(debt.id);

      await service.resync(fr);

      expect(scheduler.scheduled, isEmpty);
    });

    test('dette sans échéance : aucun rappel', () async {
      await lend('Awa', 5000);
      await service.resync(fr);
      expect(scheduler.scheduled, isEmpty);
    });

    test('appels simultanés : exécutés les uns après les autres', () async {
      await lend('Awa', 5000, due: LocalDate(2026, 12, 20));
      await Future.wait([service.resync(fr), service.resync(fr)]);
      expect(scheduler.scheduled, hasLength(2));
    });
  });

  group('contenu', () {
    setUp(() async => service.enable(fr));

    test('français : sans montant, avec personne et jours', () async {
      final debt = await lend('Moussa', 123456, due: LocalDate(2026, 12, 20));
      await lend(
        'Awa',
        7000,
        due: LocalDate(2026, 12, 20),
        direction: DebtDirection.iOwe,
      );
      await service.resync(fr);

      final soon = scheduler.scheduled.firstWhere((r) => r.payload == debt.id);
      expect(soon.title, 'Échéance de créance');
      expect(soon.body, 'Moussa : échéance dans 3 jours');
      final today = scheduler.scheduled.lastWhere((r) => r.payload == debt.id);
      expect(today.body, "Moussa : échéance aujourd'hui");
      final iOwe = scheduler.scheduled.firstWhere(
        (r) => r.title == 'Échéance de dette',
      );
      expect(iOwe.body, startsWith('Awa'));
      for (final r in scheduler.scheduled) {
        expect('${r.title} ${r.body}', isNot(contains('123')));
        expect('${r.title} ${r.body}', isNot(contains('7')));
      }
      expect(scheduler.channelName, "Rappels d'échéance");
    });

    test('anglais', () async {
      await lend('Moussa', 5000, due: LocalDate(2026, 12, 20));
      await service.resync(en);

      expect(scheduler.scheduled.first.title, 'Loan due');
      expect(scheduler.scheduled.first.body, 'Moussa: due in 3 days');
      expect(scheduler.scheduled.last.body, 'Moussa: due today');
    });

    test('personne introuvable : texte générique', () async {
      final debt = await lend('Moussa', 5000, due: LocalDate(2026, 12, 20));
      await people.delete(debt.personId);
      await service.resync(fr);

      expect(scheduler.scheduled.first.body, startsWith('Une dette : '));
    });
  });
}
