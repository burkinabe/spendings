import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/local_date.dart';

void main() {
  test('aller-retour YYYY-MM-DD', () {
    final date = LocalDate(2026, 3, 7);
    expect(date.toIso(), '2026-03-07');
    expect(LocalDate.parse('2026-03-07'), date);
  });

  test('fin de mois et année bissextile', () {
    expect(LocalDate.parse('2028-02-29').day, 29);
    expect(() => LocalDate(2026, 2, 29), throwsArgumentError);
    expect(() => LocalDate(2026, 4, 31), throwsArgumentError);
    expect(() => LocalDate.parse('2026-13-01'), throwsFormatException);
    expect(() => LocalDate.parse('2026-1-1'), throwsFormatException);
  });

  test('depuis un DateTime : garde le jour civil', () {
    expect(
      LocalDate.fromDateTime(DateTime(2026, 11, 28, 23, 59)).toIso(),
      '2026-11-28',
    );
    expect(LocalDate(2026, 11, 28).toDateTime(), DateTime(2026, 11, 28));
  });

  test('comparaison', () {
    final a = LocalDate(2026, 1, 31);
    final b = LocalDate(2026, 2, 1);
    expect(a.isBefore(b), isTrue);
    expect(b.isAfter(a), isTrue);
    expect(a.compareTo(LocalDate(2026, 1, 31)), 0);
  });
}
