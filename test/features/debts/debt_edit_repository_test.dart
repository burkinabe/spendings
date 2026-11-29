import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';

void main() {
  late AppDatabase db;
  late DebtRepository debts;
  late RepaymentRepository repayments;
  late DateTime now;
  final today = LocalDate(2026, 11, 28);
  final nov20 = LocalDate(2026, 11, 20);
  const ali = 'a1a1a1a1-0000-4000-8000-000000000001';
  const awa = 'a2a2a2a2-0000-4000-8000-000000000002';

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 11, 28, 10);
    debts = DebtRepository(db, () => now);
    repayments = RepaymentRepository(db, () => now);
  });

  tearDown(() => db.close());

  Money xof(int minor) => Money(minor, Currency.xof);

  Future<Debt> loan([int minor = 15000]) => debts.add(
    direction: DebtDirection.owedToMe,
    personId: ali,
    amount: xof(minor),
    date: nov20,
  );

  Future<String> repay(String debtId, int minor, LocalDate date) async =>
      (await repayments.add(debtId: debtId, amount: xof(minor), date: date)).id;

  Future<DebtRow> debtRow(String id) =>
      (db.select(db.debts)..where((t) => t.id.equals(id))).getSingle();

  Future<RepaymentRow> repaymentRow(String id) =>
      (db.select(db.repayments)..where((t) => t.id.equals(id))).getSingle();

  Matcher refusedFor(DebtUpdateRefusal reason) => throwsA(
    isA<DebtUpdateRefused>().having((e) => e.reason, 'reason', reason),
  );

  group('modifier', () {
    test('sans remboursement : tout change, updatedAt croissant', () async {
      final d = await loan();

      await debts.update(
        id: d.id,
        direction: DebtDirection.iOwe,
        personId: awa,
        amount: Money(2050, Currency.eur),
        date: LocalDate(2026, 11, 25),
        dueDate: LocalDate(2026, 12, 25),
        note: ' Loyer ',
      );

      final row = await debtRow(d.id);
      expect(row.direction, DebtDirection.iOwe);
      expect(row.personId, awa);
      expect(row.amountMinor, 2050);
      expect(row.currency, 'EUR');
      expect(row.date, LocalDate(2026, 11, 25));
      expect(row.dueDate, LocalDate(2026, 12, 25));
      expect(row.note, 'Loyer');
      // L'horloge n'a pas bougé : +1 ms.
      expect(row.updatedAt, now.toUtc().add(const Duration(milliseconds: 1)));
    });

    test('avec remboursements : montant, devise et date gardés', () async {
      final d = await loan();
      await repay(d.id, 5000, LocalDate(2026, 11, 22));
      Future<void> update({
        int minor = 15000,
        Currency currency = Currency.xof,
        LocalDate? date,
      }) => debts.update(
        id: d.id,
        direction: DebtDirection.owedToMe,
        personId: ali,
        amount: Money(minor, currency),
        date: date ?? nov20,
      );

      expect(
        () => update(minor: 4999),
        refusedFor(DebtUpdateRefusal.belowRepaid),
      );
      expect(
        () => update(currency: Currency.eur),
        refusedFor(DebtUpdateRefusal.currencyLocked),
      );
      expect(
        () => update(date: LocalDate(2026, 11, 23)),
        refusedFor(DebtUpdateRefusal.dateAfterFirstRepayment),
      );
      await pumpEventQueue();
      expect((await debtRow(d.id)).amountMinor, 15000);

      // Les bornes elles-mêmes sont permises.
      await update(minor: 5000, date: LocalDate(2026, 11, 22));
      final row = await debtRow(d.id);
      expect(row.amountMinor, 5000);
      expect(row.date, LocalDate(2026, 11, 22));
    });

    test('échéance avant la date ou dette absente : refusées', () async {
      final d = await loan();
      expect(
        () => debts.update(
          id: d.id,
          direction: DebtDirection.owedToMe,
          personId: ali,
          amount: xof(100),
          date: nov20,
          dueDate: LocalDate(2026, 11, 19),
        ),
        throwsArgumentError,
      );
      expect(
        () => debts.update(
          id: 'x' * 36,
          direction: DebtDirection.owedToMe,
          personId: ali,
          amount: xof(100),
          date: nov20,
        ),
        refusedFor(DebtUpdateRefusal.debtGone),
      );
    });
  });

  group('supprimer et restaurer', () {
    test(
      'la dette et ses remboursements actifs, puis exactement eux',
      () async {
        final d = await loan();
        final kept = await repay(d.id, 1000, today);
        final earlier = await repay(d.id, 2000, today);
        // Supprimé avant la dette : doit le rester après « Annuler ».
        await repayments.delete(earlier);

        expect(await debts.delete(d.id), isTrue);
        expect(await debts.delete(d.id), isFalse);
        expect(await debts.findById(d.id), isNull);
        final deletedAt = (await debtRow(d.id)).deletedAt;
        expect(deletedAt, isNotNull);
        expect((await repaymentRow(kept)).deletedAt, deletedAt);

        now = now.add(const Duration(minutes: 1));
        expect(await debts.restore(d.id), isTrue);
        expect(await debts.restore(d.id), isFalse);
        expect((await debtRow(d.id)).deletedAt, isNull);
        expect((await debtRow(d.id)).updatedAt, now.toUtc());
        expect((await repaymentRow(kept)).deletedAt, isNull);
        expect((await repaymentRow(earlier)).deletedAt, isNotNull);
        expect((await debts.findById(d.id))!.repaid, xof(1000));
      },
    );

    test(
      'une personne sans dette active peut de nouveau être supprimée',
      () async {
        final d = await loan();
        expect(await debts.hasDebts(ali), isTrue);
        await debts.delete(d.id);
        expect(await debts.hasDebts(ali), isFalse);
      },
    );
  });

  group('remboursements', () {
    test('historique : le plus récent d\'abord, supprimés exclus', () async {
      final d = await loan();
      final a = await repay(d.id, 1000, LocalDate(2026, 11, 21));
      final b = await repay(d.id, 2000, LocalDate(2026, 11, 25));
      now = now.add(const Duration(minutes: 1));
      final c = await repay(d.id, 3000, LocalDate(2026, 11, 25));
      final gone = await repay(d.id, 500, today);
      await repayments.delete(gone);

      final history = await repayments.watchForDebt(d.id).first;
      expect(history.map((r) => r.id), [c, b, a]);
      expect(history.first.amount, xof(3000));
    });

    test('restaurer : refusé si le reste ne le permet plus', () async {
      final d = await loan(10000);
      final first = await repay(d.id, 6000, today);
      await repayments.delete(first);
      await repay(d.id, 8000, today);

      expect(
        () => repayments.restore(first),
        throwsA(
          isA<RepaymentRefused>().having(
            (e) => e.reason,
            'reason',
            RepaymentRefusal.exceedsRemaining,
          ),
        ),
      );
      await pumpEventQueue();
      expect((await repaymentRow(first)).deletedAt, isNotNull);
    });

    test('restaurer : permis sinon, updatedAt croissant', () async {
      final d = await loan();
      final r = await repay(d.id, 5000, today);
      await repayments.delete(r);
      expect(await repayments.restore(r), isTrue);
      expect(await repayments.restore(r), isFalse);
      final row = await repaymentRow(r);
      expect(row.deletedAt, isNull);
      expect(row.updatedAt, now.toUtc().add(const Duration(milliseconds: 2)));
    });
  });
}
