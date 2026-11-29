import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/debts/domain/debt.dart';
import 'package:spendings/features/debts/domain/debt_status.dart';

void main() {
  final today = LocalDate(2026, 11, 28);

  Debt debt({LocalDate? due, LocalDate? date}) => Debt(
    id: 'd' * 36,
    direction: DebtDirection.owedToMe,
    personId: 'p' * 36,
    amount: Money(15000, Currency.xof),
    date: date ?? LocalDate(2026, 11, 1),
    dueDate: due,
  );

  Money xof(int minor) => Money(minor, Currency.xof);

  DebtStatus statusOf(int repaid, {LocalDate? due}) =>
      debtStatus(debt(due: due), xof(repaid), today);

  final yesterday = LocalDate(2026, 11, 27);
  final tomorrow = LocalDate(2026, 11, 29);

  test('sans remboursement : en cours (sans échéance ou à venir)', () {
    expect(statusOf(0), DebtStatus.ongoing);
    expect(statusOf(0, due: tomorrow), DebtStatus.ongoing);
  });

  test('échéance aujourd\'hui : encore à temps', () {
    expect(statusOf(0, due: today), DebtStatus.ongoing);
    expect(statusOf(5000, due: today), DebtStatus.partiallyRepaid);
  });

  test('échéance passée : en retard dès le lendemain', () {
    expect(statusOf(0, due: yesterday), DebtStatus.overdue);
  });

  test('remboursement partiel : partiel, sauf en retard', () {
    expect(statusOf(5000), DebtStatus.partiallyRepaid);
    expect(statusOf(14999, due: tomorrow), DebtStatus.partiallyRepaid);
    expect(statusOf(5000, due: yesterday), DebtStatus.overdue);
  });

  test('reste nul ou négatif : soldée, même en retard', () {
    expect(statusOf(15000), DebtStatus.settled);
    expect(statusOf(16000), DebtStatus.settled);
    expect(statusOf(15000, due: yesterday), DebtStatus.settled);
  });

  test('dette du jour avec échéance le jour même', () {
    expect(
      debtStatus(debt(date: today, due: today), xof(0), today),
      DebtStatus.ongoing,
    );
  });

  test('en retard selon le jour donné, pas l\'horloge', () {
    final d = debt(due: LocalDate(2026, 12, 15));
    expect(debtStatus(d, xof(0), LocalDate(2026, 12, 15)), DebtStatus.ongoing);
    expect(debtStatus(d, xof(0), LocalDate(2026, 12, 16)), DebtStatus.overdue);
  });
}
