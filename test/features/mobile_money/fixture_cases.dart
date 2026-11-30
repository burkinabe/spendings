import 'dart:convert';
import 'dart:io';

import 'package:spendings/core/money/money.dart';
import 'package:spendings/features/mobile_money/domain/parsed_mobile_money_sms.dart';

/// Fixtures d'un opérateur (`test/fixtures/sms/<operateur>/bf/cases.json`).
final class FixtureFile {
  FixtureFile._(this.parserVersion, this.cases);

  factory FixtureFile.load(String path, MobileMoneyOperator mobileOperator) {
    final json =
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    return FixtureFile._(json['parserVersion'] as int, [
      for (final c in json['cases'] as List<dynamic>)
        FixtureCase(c as Map<String, dynamic>, mobileOperator),
    ]);
  }

  final int parserVersion;
  final List<FixtureCase> cases;
}

/// Un SMS anonymisé et le résultat attendu (`null` pour un rejet).
final class FixtureCase {
  FixtureCase(Map<String, dynamic> json, this.mobileOperator)
    : id = json['id'] as String,
      sender = json['sender'] as String,
      body = json['body'] as String,
      receivedAt = DateTime.parse(json['receivedAt'] as String),
      expectedJson = json['expected'] as Map<String, dynamic>?;

  final MobileMoneyOperator mobileOperator;
  final String id;
  final String sender;
  final String body;
  final DateTime receivedAt;
  final Map<String, dynamic>? expectedJson;

  ParsedMobileMoneySms? expected(int version) {
    final e = expectedJson;
    if (e == null) return null;
    return ParsedMobileMoneySms(
      mobileOperator: mobileOperator,
      country: 'BF',
      kind: MobileMoneyKind.values.byName(e['kind'] as String),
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

const orangeFixturesPath = 'test/fixtures/sms/orange_money/bf/cases.json';
const moovFixturesPath = 'test/fixtures/sms/moov_money/bf/cases.json';
