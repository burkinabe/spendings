import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';
import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/transactions/domain/transaction.dart';

Transaction _withAmount(int minor) => Transaction(
  id: 'id',
  type: TransactionType.expense,
  amount: Money(minor, Currency.xof),
  date: LocalDate(2026, 11, 28),
  categoryId: 'cat',
);

void main() {
  test('les noms stockés des enums ne changent pas', () {
    expect(TransactionType.values.map((t) => t.name), ['expense', 'income']);
    expect(TransactionSource.values.map((s) => s.name), ['manual', 'sms']);
  });

  test('montant positif et borné', () {
    expect(_withAmount(1).amount.minorUnits, 1);
    expect(_withAmount(maxAmountMinorUnits).source, TransactionSource.manual);
    expect(() => _withAmount(0), throwsArgumentError);
    expect(() => _withAmount(-5), throwsArgumentError);
    expect(() => _withAmount(maxAmountMinorUnits + 1), throwsArgumentError);
  });

  test('normalisation de la note', () {
    expect(normalizeNote(null), isNull);
    expect(normalizeNote('   '), isNull);
    expect(normalizeNote('  marché  '), 'marché');
  });
}
