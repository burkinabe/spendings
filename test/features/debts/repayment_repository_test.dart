import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/data/database/app_database.dart';
import 'package:spendings/features/debts/data/debt_repository.dart';
import 'package:spendings/features/debts/data/repayment_repository.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/domain/debt_totals.dart';

void main() {
  late AppDatabase db;
  late DebtRepository debts;
  late RepaymentRepository repayments;
  final now = DateTime(2026, 11, 28, 10);
  final today = LocalDate(2026, 11, 28);
  final nov20 = LocalDate(2026, 11, 20);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    debts = DebtRepository(db, () => now);
    repayments = RepaymentRepository(db, () => now);
  });

  tearDown(() => db.close());

  Future<Debt> loan(int minor, [Currency currency = Currency.xof]) => debts.add(
    direction: DebtDirection.owedToMe,
    personId: 'p' * 36,
    amount: Money(minor, currency),
    date: nov20,
  );

  Future<Money> restOf(String id) async => (await debts.findById(id))!.rest;

  Matcher refusedFor(RepaymentRefusal reason) => throwsA(
    isA<RepaymentRefused>().having((e) => e.reason, 'reason', reason),
  );

  test('partiel puis total : le reste suit', () async {
    final d = await loan(15000);

    await repayments.add(
      debtId: d.id,
      amount: Money(5000, Currency.xof),
      date: today,
      note: '  espèces ',
    );
    expect(await restOf(d.id), Money(10000, Currency.xof));

    await repayments.add(
      debtId: d.id,
      amount: Money(10000, Currency.xof),
      date: nov20,
    );
    expect((await restOf(d.id)).isZero, isTrue);

    final rows = await db.select(db.repayments).get();
    expect(rows, hasLength(2));
    expect(rows.first.currency, 'XOF');
    expect(rows.first.note, 'espèces');
  });

  test('au-delà du reste : refusé, rien n\'est écrit', () async {
    final d = await loan(15000);
    await repayments.add(
      debtId: d.id,
      amount: Money(10000, Currency.xof),
      date: today,
    );

    expect(
      () => repayments.add(
        debtId: d.id,
        amount: Money(5001, Currency.xof),
        date: today,
      ),
      refusedFor(RepaymentRefusal.exceedsRemaining),
    );
    await pumpEventQueue();
    expect(await db.select(db.repayments).get(), hasLength(1));
  });

  test('autre devise ou montant nul : refusés', () async {
    final d = await loan(2000, Currency.eur);

    expect(
      () => repayments.add(
        debtId: d.id,
        amount: Money(100, Currency.xof),
        date: today,
      ),
      refusedFor(RepaymentRefusal.invalidAmount),
    );
    expect(
      () => repayments.add(
        debtId: d.id,
        amount: Money(0, Currency.eur),
        date: today,
      ),
      refusedFor(RepaymentRefusal.invalidAmount),
    );
  });

  test('date avant la dette ou dans le futur : refusée', () async {
    final d = await loan(1000);

    expect(
      () => repayments.add(
        debtId: d.id,
        amount: Money(100, Currency.xof),
        date: LocalDate(2026, 11, 19),
      ),
      refusedFor(RepaymentRefusal.invalidDate),
    );
    expect(
      () => repayments.add(
        debtId: d.id,
        amount: Money(100, Currency.xof),
        date: LocalDate(2026, 11, 29),
      ),
      refusedFor(RepaymentRefusal.invalidDate),
    );
  });

  test('dette absente ou supprimée : refusée', () async {
    expect(
      () => repayments.add(
        debtId: 'x' * 36,
        amount: Money(100, Currency.xof),
        date: today,
      ),
      refusedFor(RepaymentRefusal.debtGone),
    );
  });

  test('remboursement supprimé : exclu du reste et des totaux', () async {
    final a = await loan(15000);
    final b = await loan(3000);
    final r = await repayments.add(
      debtId: a.id,
      amount: Money(5000, Currency.xof),
      date: today,
    );
    await repayments.add(
      debtId: b.id,
      amount: Money(1000, Currency.xof),
      date: today,
    );

    var list = await debts.watchAll().first;
    expect(DebtTotals.of(list.map((e) => e.rest)).byCurrency, [
      Money(12000, Currency.xof),
    ]);

    expect(await repayments.delete(r.id), isTrue);
    expect(await repayments.delete(r.id), isFalse);
    expect(await restOf(a.id), Money(15000, Currency.xof));
    list = await debts.watchAll().first;
    expect(DebtTotals.of(list.map((e) => e.rest)).byCurrency, [
      Money(17000, Currency.xof),
    ]);
  });
}
