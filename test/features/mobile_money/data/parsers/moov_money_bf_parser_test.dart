import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/features/mobile_money/data/parsers/moov_money_bf_parser.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';

import '../../fixture_cases.dart';

ParsedMobileMoneySms? parse(String body, [DateTime? receivedAt]) =>
    parseMoovMoneyBfSms(
      body,
      receivedAt: receivedAt ?? DateTime.utc(2026, 11, 30, 12),
    );

String merchant(String amount, {String fees = '0,00'}) =>
    'Paiement reussi auprès du marchand BOUTIQUE\nCode marchand: 60000001\n'
    'Montant: $amount FCFA\nFrais: $fees FCFA\nTOTAL: $amount FCFA\n'
    'Date: 12/11/2026 20:57\nTID: DKC0000002\nSolde: 5 000,00 FCFA';

void main() {
  final fixture = FixtureFile.load(
    moovFixturesPath,
    MobileMoneyOperator.moovMoney,
  );

  test('la version des fixtures est celle du parseur', () {
    expect(fixture.parserVersion, moovMoneyBfParserVersion);
  });

  group('fixtures réelles anonymisées', () {
    for (final c in fixture.cases) {
      test(c.id, () {
        expect(
          parseMoovMoneyBfSms(c.body, receivedAt: c.receivedAt),
          c.expected(moovMoneyBfParserVersion),
        );
      });
    }
  });

  group('robustesse', () {
    for (final c in fixture.cases) {
      test('${c.id} : retours à la ligne et espaces multiples', () {
        final noisy = '  ${c.body.replaceAll(' ', '  \n ')}\n';
        expect(
          parseMoovMoneyBfSms(noisy, receivedAt: c.receivedAt),
          c.expected(moovMoneyBfParserVersion),
        );
      });

      test('${c.id} : tout en majuscules', () {
        final result = parseMoovMoneyBfSms(
          c.body.toUpperCase(),
          receivedAt: c.receivedAt,
        );
        final expected = c.expected(moovMoneyBfParserVersion);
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
        'TID: DKC0000002 Date: 31/02/2026 25:61:99',
        'Montant: ${'9 999' * 20},00 FCFA TID: DKC0000002',
        'x' * 100000,
        for (final c in fixture.cases) c.body.substring(0, c.body.length ~/ 2),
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

    test('échec (synthétique)', () {
      expect(
        parse(
          'Echec du transfert de 5 000,00 FCFA vers 22670000004 : solde '
          'insuffisant. TID: DKC0000010',
        ),
        isNull,
      );
      expect(
        parse(merchant('5 000,00').replaceFirst('reussi', 'annule')),
        isNull,
      );
    });

    test('code de confirmation (synthétique)', () {
      expect(
        parse('Votre code de validation Moov Money est 482913. Valable 5 min.'),
        isNull,
      );
    });

    test('promotion (synthétique)', () {
      expect(
        parse(
          'Moov Money : 100% de bonus sur vos recharges de 1 000,00 FCFA et '
          'plus ce week-end !',
        ),
        isNull,
      );
    });

    test('sans référence', () {
      expect(parse(merchant('5 000,00').replaceAll('TID:', 'ID')), isNull);
    });

    test('retrait (aucun SMS réel encore) : non reconnu', () {
      expect(
        parse(
          'Retrait reussi aupres de: AGENT 01000001\nMontant: 5 000,00 FCFA\n'
          'TID: DKC0000011',
        ),
        isNull,
      );
    });
  });

  group('montants', () {
    test('formats réels acceptés', () {
      expect(parse(merchant('15 525,00'))!.amount.minorUnits, 15525);
      expect(parse(merchant('1 234 567,00'))!.amount.minorUnits, 1234567);
      expect(parse(merchant('500,00'))!.amount.minorUnits, 500);
      expect(parse(merchant('150'))!.amount.minorUnits, 150);
      expect(parse(merchant('15 525,00'))!.amount.minorUnits, 15525);
      expect(parse(merchant('15 525,00'))!.amount.minorUnits, 15525);
    });

    test('décimales non nulles ou montant illisible → null', () {
      expect(parse(merchant('15 525,50')), isNull);
      expect(parse(merchant('0,00')), isNull);
      expect(parse(merchant('9' * 20)), isNull);
    });

    test('frais', () {
      expect(parse(merchant('5 000,00', fees: '150,00'))!.fees.minorUnits, 150);
      expect(parse(merchant('5 000,00', fees: '1,50')), isNull);
      expect(
        parse(merchant('5 000,00').replaceAll(RegExp('Frais: .*?\n'), ''))!
            .fees
            .minorUnits,
        0,
      );
    });

    test('le prix dans le nom du forfait est ignoré', () {
      final c = fixture.cases.firstWhere((c) => c.id == 'data_bundle');
      expect(c.body, contains('4200 F'));
      expect(parse(c.body)!.amount.minorUnits, 4200);
    });
  });

  group('date', () {
    test('sans secondes, avec secondes, absente', () {
      final receivedAt = DateTime.utc(2026, 12, 1, 8);
      expect(
        parse(merchant('5 000,00'), receivedAt)!.occurredAt,
        DateTime.utc(2026, 11, 12, 20, 57),
      );
      expect(
        parse(
          merchant('5 000,00').replaceFirst('20:57', '20:57:42'),
          receivedAt,
        )!.occurredAt,
        DateTime.utc(2026, 11, 12, 20, 57, 42),
      );
      expect(
        parse(
          merchant('5 000,00').replaceFirst('Date: 12/11/2026 20:57\n', ''),
          receivedAt,
        )!.occurredAt,
        receivedAt,
      );
    });

    test('date impossible → receivedAt', () {
      final receivedAt = DateTime.utc(2026, 12, 1, 8);
      expect(
        parse(
          merchant('5 000,00').replaceFirst('12/11/2026', '31/02/2026'),
          receivedAt,
        )!.occurredAt,
        receivedAt,
      );
    });
  });

  group('isMoovMoneySender', () {
    test('reconnaît les expéditeurs des fixtures', () {
      for (final c in fixture.cases) {
        expect(isMoovMoneySender(c.sender), isTrue, reason: c.id);
      }
    });

    test('variantes acceptées, autres refusés', () {
      expect(isMoovMoneySender('Moov Money'), isTrue);
      expect(isMoovMoneySender('MoovMoney'), isTrue);
      expect(isMoovMoneySender('MOOV MONEY'), isTrue);
      expect(isMoovMoneySender('MOOV'), isFalse);
      expect(isMoovMoneySender('OrangeMoney'), isFalse);
      expect(isMoovMoneySender(''), isFalse);
    });
  });
}
