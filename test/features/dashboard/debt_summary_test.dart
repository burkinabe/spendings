import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/clock.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/data/database/database_providers.dart';
import 'package:spendings/features/dashboard/data/debt_summary.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/people/data/person_repository.dart';

Money xof(int minor) => Money(minor, Currency.xof);
Money eur(int minor) => Money(minor, Currency.eur);
Money usd(int minor) => Money(minor, Currency.usd);

final today = LocalDate(2026, 11, 30);
var _id = 0;

DebtWithPerson entry(
  DebtDirection direction,
  Money amount, {
  Money? repaid,
  LocalDate? due,
}) => (
  debt: Debt(
    id: 'd${_id++}',
    direction: direction,
    personId: 'p',
    amount: amount,
    date: LocalDate(2026, 11, 1),
    dueDate: due,
  ),
  person: null,
  repaid: repaid ?? Money(0, amount.currency),
);

void main() {
  group('openDebtSummary', () {
    const iOwe = DebtDirection.iOwe;
    const owedToMe = DebtDirection.owedToMe;

    test('sens séparés, restes additionnés par devise', () {
      final summary = openDebtSummary(
        [
          entry(iOwe, xof(5000)),
          entry(iOwe, xof(2000), repaid: xof(500)),
          entry(owedToMe, xof(10000)),
        ],
        today,
        Currency.xof,
      );

      expect(summary.iOwe.totals, [xof(6500)]);
      expect(summary.iOwe.count, 2);
      expect(summary.owedToMe.totals, [xof(10000)]);
      expect(summary.owedToMe.count, 1);
      expect(summary.isEmpty, isFalse);
      expect(summary.side(iOwe), same(summary.iOwe));
      expect(summary.side(owedToMe), same(summary.owedToMe));
    });

    test('devises jamais additionnées, devise par défaut d\'abord', () {
      final entries = [
        entry(owedToMe, usd(100)),
        entry(owedToMe, xof(3000)),
        entry(owedToMe, eur(250)),
        entry(owedToMe, eur(50)),
      ];

      expect(openDebtSummary(entries, today, Currency.xof).owedToMe.totals, [
        xof(3000),
        eur(300),
        usd(100),
      ]);
      expect(openDebtSummary(entries, today, Currency.usd).owedToMe.totals, [
        usd(100),
        eur(300),
        xof(3000),
      ]);
    });

    test('soldées et trop-perçus exclus', () {
      final summary = openDebtSummary(
        [
          entry(iOwe, xof(1000)),
          entry(iOwe, xof(4000), repaid: xof(4000)),
          // Trop-perçu : reste −500, ne diminue pas le total.
          entry(iOwe, xof(1000), repaid: xof(1500)),
          // Soldée dans une autre devise : la devise n'apparaît pas.
          entry(iOwe, eur(100), repaid: eur(100)),
        ],
        today,
        Currency.xof,
      );

      expect(summary.iOwe.totals, [xof(1000)]);
      expect(summary.iOwe.count, 1);
    });

    test('retard à partir du lendemain de l\'échéance', () {
      final summary = openDebtSummary(
        [
          entry(iOwe, xof(100), due: LocalDate(2026, 11, 29)),
          entry(iOwe, xof(100), due: today),
          entry(iOwe, xof(100), due: LocalDate(2026, 12, 1)),
          // Remboursement partiel : toujours en retard.
          entry(
            owedToMe,
            xof(100),
            repaid: xof(40),
            due: LocalDate(2026, 11, 2),
          ),
          // Soldée après l'échéance : pas en retard.
          entry(
            owedToMe,
            xof(100),
            repaid: xof(100),
            due: LocalDate(2026, 11, 2),
          ),
        ],
        today,
        Currency.xof,
      );

      expect(summary.iOwe.overdue, 1);
      expect(summary.iOwe.count, 3);
      expect(summary.owedToMe.overdue, 1);
      expect(summary.owedToMe.totals, [xof(60)]);
    });

    test('aucune dette ouverte', () {
      final none = openDebtSummary([], today, Currency.xof);
      expect(none.isEmpty, isTrue);
      expect(none.iOwe.totals, isEmpty);
      expect(none.owedToMe.overdue, 0);

      final settled = openDebtSummary(
        [entry(owedToMe, xof(100), repaid: xof(100))],
        today,
        Currency.xof,
      );
      expect(settled.isEmpty, isTrue);
    });

    test('totaux non modifiables', () {
      final summary = openDebtSummary(
        [entry(iOwe, xof(1))],
        today,
        Currency.xof,
      );
      expect(() => summary.iOwe.totals.add(xof(1)), throwsUnsupportedError);
    });
  });

  group('debtSummaryProvider', () {
    late AppDatabase db;
    late ProviderContainer container;
    var now = DateTime(2026, 11, 30, 10);

    setUp(() {
      now = DateTime(2026, 11, 30, 10);
      db = AppDatabase(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    Future<Debt> add(
      DebtDirection direction,
      Money amount, {
      LocalDate? due,
    }) async {
      final person = await container
          .read(personRepositoryProvider)
          .add(name: 'Ali');
      now = now.add(const Duration(seconds: 1));
      return container
          .read(debtRepositoryProvider)
          .add(
            direction: direction,
            personId: person.id,
            amount: amount,
            date: LocalDate(2026, 11, 20),
            dueDate: due,
          );
    }

    Future<DebtSummary> current() async {
      // Un provider sans abonné est mis en pause : on l'écoute.
      container.listen(debtSummaryProvider, (_, _) {});
      await container.read(debtsProvider.future);
      await pumpEventQueue();
      return container.read(debtSummaryProvider).requireValue;
    }

    test('supprimées exclues', () async {
      await add(DebtDirection.iOwe, xof(3000));
      final deleted = await add(DebtDirection.iOwe, xof(9000));
      await container.read(debtRepositoryProvider).delete(deleted.id);

      final summary = await current();

      expect(summary.iOwe.totals, [xof(3000)]);
      expect(summary.owedToMe.isEmpty, isTrue);
    });

    test('un remboursement qui solde retire la dette, en direct', () async {
      final late = await add(
        DebtDirection.owedToMe,
        xof(5000),
        due: LocalDate(2026, 11, 25),
      );
      await add(DebtDirection.owedToMe, xof(2000));

      var summary = await current();
      expect(summary.owedToMe.totals, [xof(7000)]);
      expect(summary.owedToMe.overdue, 1);

      await container
          .read(repaymentRepositoryProvider)
          .add(debtId: late.id, amount: xof(5000), date: today);

      summary = await current();
      expect(summary.owedToMe.totals, [xof(2000)]);
      expect(summary.owedToMe.count, 1);
      expect(summary.owedToMe.overdue, 0);
    });
  });
}
