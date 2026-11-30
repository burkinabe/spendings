import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/mobile_money/data/parsers/orange_money_bf_parser.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';

const _fixturePath = 'test/fixtures/sms/orange_money/bf/cases.json';

final class _Case {
  _Case(Map<String, dynamic> json)
    : id = json['id'] as String,
      sender = json['sender'] as String,
      body = json['body'] as String,
      receivedAt = DateTime.parse(json['receivedAt'] as String),
      expected = json['expected'] as Map<String, dynamic>?;

  final String id;
  final String sender;
  final String body;
  final DateTime receivedAt;
  final Map<String, dynamic>? expected;

  ParsedMobileMoneySms? expectedResult(int version) {
    final e = expected;
    if (e == null) return null;
    final kind = MobileMoneyKind.values.byName(e['kind'] as String);
    return ParsedMobileMoneySms(
      mobileOperator: MobileMoneyOperator.orangeMoney,
      country: 'BF',
      kind: kind,
      direction: MobileMoneyDirection.values.byName(e['direction'] as String),
      amount: Money(e['amount'] as int, Currency.xof),
      fees: Money(e['fees'] as int, Currency.xof),
      counterparty: e['counterparty'] as String?,
      reference: e['reference'] as String?,
      occurredAt: DateTime.parse(e['occurredAt'] as String),
      parserVersion: version,
    );
  }
}

ParsedMobileMoneySms? parse(String body, [DateTime? receivedAt]) =>
    parseOrangeMoneyBfSms(
      body,
      receivedAt: receivedAt ?? DateTime.utc(2026, 11, 30, 12),
    );

void main() {
  final fixture =
      jsonDecode(File(_fixturePath).readAsStringSync()) as Map<String, dynamic>;
  final cases = [
    for (final c in fixture['cases'] as List<dynamic>)
      _Case(c as Map<String, dynamic>),
  ];

  test('la version des fixtures est celle du parseur', () {
    expect(fixture['parserVersion'], orangeMoneyBfParserVersion);
  });

  test('les fixtures couvrent chaque nature d\'opération', () {
    final kinds = {
      for (final c in cases)
        if (c.expected != null) c.expected!['kind'],
    };
    expect(kinds, {for (final k in MobileMoneyKind.values) k.name});
  });

  group('fixtures réelles anonymisées', () {
    for (final c in cases) {
      test(c.id, () {
        expect(
          parseOrangeMoneyBfSms(c.body, receivedAt: c.receivedAt),
          c.expectedResult(orangeMoneyBfParserVersion),
        );
      });
    }
  });

  group('robustesse', () {
    for (final c in cases) {
      test('${c.id} : retours à la ligne et espaces multiples', () {
        final noisy = '  ${c.body.replaceAll(' ', '  \n ')}\n';
        expect(
          parseOrangeMoneyBfSms(noisy, receivedAt: c.receivedAt),
          c.expectedResult(orangeMoneyBfParserVersion),
        );
      });

      test('${c.id} : tout en majuscules', () {
        final result = parseOrangeMoneyBfSms(
          c.body.toUpperCase(),
          receivedAt: c.receivedAt,
        );
        final expected = c.expectedResult(orangeMoneyBfParserVersion);
        if (expected == null) {
          expect(result, isNull);
          return;
        }
        expect(result, isNotNull);
        expect(result!.kind, expected.kind);
        expect(result.amount, expected.amount);
        expect(result.fees, expected.fees);
        expect(result.reference, expected.reference);
        expect(result.occurredAt, expected.occurredAt);
        expect(
          result.counterparty?.toUpperCase(),
          expected.counterparty?.toUpperCase(),
        );
      });
    }

    test('aucune entrée ne lève d\'exception', () {
      final inputs = [
        '',
        '   ',
        '\u0000  ',
        'Trans ID: PP261399.9999.1',
        'Vous avez recu ${'9' * 40} FCFA du 70000001,X. ID Trans: PP261130.1329.1',
        'x' * 100000,
        for (final c in cases) c.body.substring(0, c.body.length ~/ 2),
      ];
      for (final input in inputs) {
        expect(() => parse(input), returnsNormally, reason: input);
      }
    });
  });

  group('rejets', () {
    test('texte vide', () {
      expect(parse(''), isNull);
    });

    test('code de confirmation (synthétique)', () {
      expect(
        parse(
          'Votre code de confirmation Orange Money est 482913. Ne le '
          'communiquez a personne.',
        ),
        isNull,
      );
    });

    test('promotion (synthétique)', () {
      expect(
        parse(
          'Orange Money : profitez de 10% de bonus sur vos transferts de '
          '5,000.00 FCFA et plus jusqu au 31/12. Composez *144#.',
        ),
        isNull,
      );
    });

    test('SMS d\'un autre opérateur (synthétique)', () {
      expect(
        parse(
          'Vous avez recu 2000 FCFA de 60000001 via Moov Money. '
          'Solde : 5000 FCFA.',
        ),
        isNull,
      );
    });

    test('préfixe de référence et texte en désaccord', () {
      expect(
        parse(
          'Vous avez retire 5,000.00 FCFA aupres de l agent 7000006 X, '
          'Trans ID : PP261006.1548.10000006.',
        ),
        isNull,
      );
    });

    test('sans référence', () {
      expect(
        parse(
          'Votre paiement de 1,000.00 FCFA a UNITE AIRTIME a ete effectue '
          'avec succes.',
        ),
        isNull,
      );
    });
  });

  group('montants', () {
    String payment(String amount) =>
        'Votre paiement de $amount FCFA a BOUTIQUE a ete effectue avec '
        'succes. Trans id: MP261130.0740.1.';

    String transfer(String fees) =>
        'Cher client, vous avez transfere 5,000.00 FCFA, Frais: $fees FCFA, '
        'Taxe:  FCFA au numero 70000001,X. ID Trans: PP261130.1329.1.';

    test('formats réels acceptés', () {
      expect(parse(payment('5,000.00'))!.amount.minorUnits, 5000);
      expect(parse(payment('120,000.00'))!.amount.minorUnits, 120000);
      expect(parse(payment('1,234,567.00'))!.amount.minorUnits, 1234567);
      expect(parse(payment('25000.0'))!.amount.minorUnits, 25000);
      expect(parse(payment('1050'))!.amount.minorUnits, 1050);
    });

    test('décimales non nulles ou montant illisible → null', () {
      expect(parse(payment('5,000.50')), isNull);
      expect(parse(payment('5,00.00')), isNull);
      expect(parse(payment('5,0000')), isNull);
      expect(parse(payment('0')), isNull);
      expect(parse(payment('9' * 20)), isNull);
    });

    test('frais vides, nuls ou présents', () {
      expect(parse(transfer(''))!.fees.minorUnits, 0);
      expect(parse(transfer('0.0'))!.fees.minorUnits, 0);
      expect(parse(transfer('100.00'))!.fees.minorUnits, 100);
      expect(parse(transfer('1.5')), isNull);
    });

    test('la taxe s\'ajoute aux frais', () {
      final sms =
          'Cher client, vous avez transfere 5,000.00 FCFA, Frais: 50.00 FCFA, '
          'Taxe: 25.00 FCFA au numero 70000001,X. ID Trans: PP261130.1329.1.';
      expect(parse(sms)!.fees.minorUnits, 75);
    });
  });

  group('contrepartie', () {
    test('numéro seul quand le nom manque', () {
      expect(
        parse(
          'Cher client, vous avez transfere 5,000.00 FCFA, Frais: 0.0 FCFA, '
          'Taxe:  FCFA au numero 70000001. ID Trans: PP261130.1329.1.',
        )!.counterparty,
        '70000001',
      );
    });

    test('nom de marchand non répété gardé tel quel', () {
      expect(
        parse(
          'Votre paiement de 2,625.00 FCFA a SONABEL a ete effectue avec '
          'succes. Trans id: MP261130.0740.1.',
        )!.counterparty,
        'SONABEL',
      );
    });
  });

  group('date', () {
    final receivedAt = DateTime.utc(2026, 12, 1, 8);

    test('lue dans la référence', () {
      expect(
        parse(
          'Votre paiement de 1,000.00 FCFA a UNITE AIRTIME a ete effectue '
          'avec succes. Trans id: MP261114.0849.1.',
          receivedAt,
        )!.occurredAt,
        DateTime.utc(2026, 11, 14, 8, 49),
      );
    });

    test('date impossible dans la référence → receivedAt', () {
      expect(
        parse(
          'Votre paiement de 1,000.00 FCFA a UNITE AIRTIME a ete effectue '
          'avec succes. Trans id: MP261399.2561.1.',
          receivedAt,
        )!.occurredAt,
        receivedAt,
      );
    });
  });

  group('isOrangeMoneySender', () {
    test('reconnaît les expéditeurs des fixtures', () {
      for (final c in cases) {
        expect(isOrangeMoneySender(c.sender), isTrue, reason: c.id);
      }
    });

    test('variantes acceptées, autres refusés', () {
      expect(isOrangeMoneySender('Orange Money'), isTrue);
      expect(isOrangeMoneySender('ORANGEMONEY'), isTrue);
      expect(isOrangeMoneySender('Orange'), isFalse);
      expect(isOrangeMoneySender('MoovMoney'), isFalse);
      expect(isOrangeMoneySender(''), isFalse);
    });
  });
}
