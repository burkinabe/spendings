import 'package:flutter_test/flutter_test.dart';

import 'package:spendings/features/mobile_money/domain/sms_import_period.dart';

void main() {
  final now = DateTime(2026, 12, 1, 15, 42);

  group('choix rapides', () {
    test('7 jours : aujourd\'hui et les 6 jours précédents', () {
      final p = SmsImportPeriod.preset(SmsImportPreset.last7Days, now);

      expect(p.start, DateTime(2026, 11, 25));
      expect(p.end, DateTime(2026, 12, 2));
      expect(p.lastDay, DateTime(2026, 12, 1));
    });

    test('30 jours', () {
      final p = SmsImportPeriod.preset(SmsImportPreset.last30Days, now);

      expect(p.start, DateTime(2026, 11, 2));
      expect(p.end, DateTime(2026, 12, 2));
    });

    test('3 mois : même jour il y a 3 mois', () {
      final p = SmsImportPeriod.preset(SmsImportPreset.last3Months, now);

      expect(p.start, DateTime(2026, 9, 1));
      expect(p.end, DateTime(2026, 12, 2));
    });

    test('3 mois depuis le 31 mai : ramené au dernier jour de février', () {
      expect(
        SmsImportPeriod.preset(
          SmsImportPreset.last3Months,
          DateTime(2026, 5, 31, 8),
        ).start,
        DateTime(2026, 2, 28),
      );
      expect(
        SmsImportPeriod.preset(
          SmsImportPreset.last3Months,
          DateTime(2028, 5, 31),
        ).start,
        DateTime(2028, 2, 29),
      );
    });

    test('3 mois en début d\'année : année précédente', () {
      expect(
        SmsImportPeriod.preset(
          SmsImportPreset.last3Months,
          DateTime(2027, 1, 15),
        ).start,
        DateTime(2026, 10, 15),
      );
    });

    test('30 jours à cheval sur deux mois et une fin d\'année', () {
      final p = SmsImportPeriod.preset(
        SmsImportPreset.last30Days,
        DateTime(2027, 1, 10, 23, 59),
      );

      expect(p.start, DateTime(2026, 12, 12));
      expect(p.end, DateTime(2027, 1, 11));
    });
  });

  group('dates choisies', () {
    test('jours entiers, du premier au dernier inclus', () {
      final p = SmsImportPeriod.custom(
        DateTime(2026, 10, 3, 18),
        DateTime(2026, 10, 9, 7),
        now,
      );

      expect(p.start, DateTime(2026, 10, 3));
      expect(p.end, DateTime(2026, 10, 10));
    });

    test('un seul jour', () {
      final p = SmsImportPeriod.custom(
        DateTime(2026, 11, 5),
        DateTime(2026, 11, 5),
        now,
      );

      expect(p.start, DateTime(2026, 11, 5));
      expect(p.end, DateTime(2026, 11, 6));
    });

    test('dates inversées : échangées', () {
      final p = SmsImportPeriod.custom(
        DateTime(2026, 10, 9),
        DateTime(2026, 10, 3),
        now,
      );

      expect(p.start, DateTime(2026, 10, 3));
      expect(p.lastDay, DateTime(2026, 10, 9));
    });

    test('pas avant 12 mois', () {
      expect(SmsImportPeriod.earliest(now), DateTime(2025, 12, 1));

      final p = SmsImportPeriod.custom(
        DateTime(2024, 1, 1),
        DateTime(2026, 1, 15),
        now,
      );

      expect(p.start, DateTime(2025, 12, 1));
      expect(p.lastDay, DateTime(2026, 1, 15));
    });

    test('pas de futur : fin ramenée à aujourd\'hui', () {
      final p = SmsImportPeriod.custom(
        DateTime(2026, 11, 20),
        DateTime(2027, 3, 1),
        now,
      );

      expect(p.lastDay, DateTime(2026, 12, 1));
      expect(p.end, DateTime(2026, 12, 2));
    });

    test('entièrement dans le futur : aujourd\'hui seulement', () {
      final p = SmsImportPeriod.custom(
        DateTime(2027, 1, 1),
        DateTime(2027, 2, 1),
        now,
      );

      expect(p.start, DateTime(2026, 12, 1));
      expect(p.end, DateTime(2026, 12, 2));
    });
  });
}
