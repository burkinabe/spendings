import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';
import 'package:spendings/features/mobile_money/domain/sms_import.dart';

ParsedMobileMoneySms sms({
  MobileMoneyOperator mobileOperator = MobileMoneyOperator.orangeMoney,
  String? reference = 'PP261130.1329.10000001',
  int amount = 5000,
  Currency currency = Currency.xof,
  DateTime? occurredAt,
  String? counterparty = 'ISSOUFOU',
}) => ParsedMobileMoneySms(
  mobileOperator: mobileOperator,
  country: 'BF',
  kind: MobileMoneyKind.transferSent,
  direction: MobileMoneyDirection.outgoing,
  amount: Money(amount, currency),
  fees: Money(0, currency),
  counterparty: counterparty,
  reference: reference,
  occurredAt: occurredAt ?? DateTime.utc(2026, 11, 30, 13, 29, 12),
  parserVersion: 1,
);

void main() {
  group('avec référence', () {
    test('opérateur + référence en majuscules, espaces retirés', () {
      expect(
        smsDedupKey(sms(reference: ' pp261130.1329.10000001 ')),
        'orangeMoney|ref|PP261130.1329.10000001',
      );
    });

    test('le reste ne compte pas', () {
      expect(
        smsDedupKey(sms(amount: 1, counterparty: null)),
        smsDedupKey(sms()),
      );
    });

    test('même référence chez deux opérateurs → clés différentes', () {
      expect(
        smsDedupKey(sms(mobileOperator: MobileMoneyOperator.moovMoney)),
        isNot(smsDedupKey(sms())),
      );
    });
  });

  group('sans référence (empreinte)', () {
    test('format de l\'empreinte', () {
      expect(
        smsDedupKey(sms(reference: null)),
        'orangeMoney|fp|5000XOF|2026-11-30T13:29:00.000Z|issoufou',
      );
    });

    test('référence vide = pas de référence', () {
      expect(
        smsDedupKey(sms(reference: '  ')),
        smsDedupKey(sms(reference: null)),
      );
    });

    test('à la minute près, quel que soit le fuseau', () {
      final a = sms(
        reference: null,
        occurredAt: DateTime.utc(2026, 11, 30, 13, 29, 1),
      );
      final b = sms(
        reference: null,
        occurredAt: DateTime.utc(2026, 11, 30, 13, 29, 59),
      );
      final c = sms(
        reference: null,
        occurredAt: DateTime.utc(2026, 11, 30, 13, 30),
      );
      expect(smsDedupKey(a), smsDedupKey(b));
      expect(smsDedupKey(a), isNot(smsDedupKey(c)));
      expect(
        smsDedupKey(
          sms(
            reference: null,
            occurredAt: DateTime.utc(2026, 11, 30, 13, 29).toLocal(),
          ),
        ),
        smsDedupKey(a),
      );
    });

    test('contrepartie normalisée (casse, espaces)', () {
      expect(
        smsDedupKey(sms(reference: null, counterparty: '  Awa   KABORE ')),
        smsDedupKey(sms(reference: null, counterparty: 'awa kabore')),
      );
    });

    test('montant, devise, contrepartie ou opérateur différents → clés '
        'différentes', () {
      final base = smsDedupKey(sms(reference: null));
      expect(smsDedupKey(sms(reference: null, amount: 5001)), isNot(base));
      expect(
        smsDedupKey(sms(reference: null, currency: Currency.xaf)),
        isNot(base),
      );
      expect(
        smsDedupKey(sms(reference: null, counterparty: null)),
        isNot(base),
      );
      expect(
        smsDedupKey(
          sms(reference: null, mobileOperator: MobileMoneyOperator.moovMoney),
        ),
        isNot(base),
      );
    });
  });
}
