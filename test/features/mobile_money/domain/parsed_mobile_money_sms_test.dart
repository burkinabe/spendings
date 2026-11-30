import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';

void main() {
  ParsedMobileMoneySms build({
    Money amount = const Money(5000, Currency.xof),
    Money fees = const Money(0, Currency.xof),
    String? counterparty = 'ISSOUFOU',
  }) => ParsedMobileMoneySms(
    mobileOperator: MobileMoneyOperator.orangeMoney,
    country: 'BF',
    kind: MobileMoneyKind.transferSent,
    direction: MobileMoneyDirection.outgoing,
    amount: amount,
    fees: fees,
    counterparty: counterparty,
    reference: 'PP261130.1329.10000001',
    occurredAt: DateTime.utc(2026, 11, 30, 13, 29),
    parserVersion: 1,
  );

  test('deux résultats identiques sont égaux, avec le même hashCode', () {
    expect(build(), build());
    expect(build().hashCode, build().hashCode);
  });

  test('un champ différent rend les résultats différents', () {
    expect(build(), isNot(build(counterparty: 'AWA KABORE')));
    expect(build(), isNot(build(fees: const Money(100, Currency.xof))));
  });

  test('refuse un montant nul ou négatif', () {
    expect(
      () => build(amount: const Money(0, Currency.xof)),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => build(amount: const Money(-5, Currency.xof)),
      throwsA(isA<AssertionError>()),
    );
  });

  test('refuse des frais négatifs ou dans une autre devise', () {
    expect(
      () => build(fees: const Money(-1, Currency.xof)),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => build(fees: const Money(0, Currency.eur)),
      throwsA(isA<AssertionError>()),
    );
  });

  test('toString ne contient que les champs du modèle', () {
    expect(build().toString(), contains('transferSent'));
    expect(build().toString(), contains('PP261130.1329.10000001'));
  });
}
