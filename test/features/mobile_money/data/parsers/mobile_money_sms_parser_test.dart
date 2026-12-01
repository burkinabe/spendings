import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/features/mobile_money/data/parsers/mobile_money_sms_parser.dart';
import 'package:spendings/features/mobile_money/data/parsers/moov_money_bf_parser.dart';
import 'package:spendings/features/mobile_money/data/parsers/orange_money_bf_parser.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';

import '../../fixture_cases.dart';

void main() {
  final orange = FixtureFile.load(
    orangeFixturesPath,
    MobileMoneyOperator.orangeMoney,
  );
  final moov = FixtureFile.load(
    moovFixturesPath,
    MobileMoneyOperator.moovMoney,
  );

  group('chaque fixture passe par le point d\'entrée', () {
    for (final (file, version) in [
      (orange, orangeMoneyBfParserVersion),
      (moov, moovMoneyBfParserVersion),
    ]) {
      for (final c in file.cases) {
        test('${c.mobileOperator.name} ${c.id}', () {
          expect(
            parseMobileMoneySms(
              sender: c.sender,
              body: c.body,
              receivedAt: c.receivedAt,
            ),
            c.expected(version),
          );
        });
      }
    }
  });

  test('expéditeur inconnu → null, même pour un SMS valide', () {
    for (final c in [...orange.cases, ...moov.cases]) {
      for (final sender in ['Orange', 'MOOV', 'Wave', '+22670000001', '']) {
        expect(
          parseMobileMoneySms(
            sender: sender,
            body: c.body,
            receivedAt: c.receivedAt,
          ),
          isNull,
          reason: '$sender / ${c.id}',
        );
      }
    }
  });

  test('texte d\'un opérateur avec l\'expéditeur de l\'autre → null', () {
    for (final c in orange.cases) {
      expect(
        parseMobileMoneySms(
          sender: 'Moov Money',
          body: c.body,
          receivedAt: c.receivedAt,
        ),
        isNull,
        reason: c.id,
      );
    }
    for (final c in moov.cases) {
      expect(
        parseMobileMoneySms(
          sender: 'OrangeMoney',
          body: c.body,
          receivedAt: c.receivedAt,
        ),
        isNull,
        reason: c.id,
      );
    }
  });

  test('isMobileMoneySender', () {
    expect(isMobileMoneySender('OrangeMoney'), isTrue);
    expect(isMobileMoneySender('Moov Money'), isTrue);
    expect(isMobileMoneySender('Orange'), isFalse);
    expect(isMobileMoneySender('MOOV'), isFalse);
    expect(isMobileMoneySender('Wave'), isFalse);
  });

  test('isMobileMoneySender : liste partagée avec le filtre Kotlin', () {
    // Même fichier que MobileMoneySendersTest.kt (D2 de l'étape 4.7).
    final senders = jsonDecode(
      File('test/fixtures/sms/senders.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final sender in senders['accepted'] as List<dynamic>) {
      expect(isMobileMoneySender(sender as String), isTrue, reason: sender);
    }
    for (final sender in senders['rejected'] as List<dynamic>) {
      expect(isMobileMoneySender(sender as String), isFalse, reason: sender);
    }
  });
}
