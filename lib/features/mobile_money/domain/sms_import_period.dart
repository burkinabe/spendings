import 'package:flutter/foundation.dart' show visibleForTesting;

/// Choix rapides de période pour l'import des anciens SMS (D2 de
/// l'étape 4.8).
enum SmsImportPreset { last7Days, last30Days, last3Months }

/// Période d'import : jours entiers en heure de l'appareil, de [start]
/// (inclus, minuit) à [end] (exclu, minuit du lendemain du dernier jour).
class SmsImportPeriod {
  const SmsImportPeriod._(this.start, this.end);

  /// Nombre de mois en arrière au plus pour des dates choisies.
  static const maxMonthsBack = 12;

  final DateTime start;
  final DateTime end;

  /// Dernier jour inclus (minuit).
  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  /// Choix rapide, jusqu'à aujourd'hui inclus. « 7 jours » = aujourd'hui et
  /// les 6 jours précédents ; « 3 mois » = depuis le même jour il y a 3 mois.
  factory SmsImportPeriod.preset(SmsImportPreset preset, DateTime now) {
    final today = _day(now);
    final start = switch (preset) {
      SmsImportPreset.last7Days => DateTime(
        today.year,
        today.month,
        today.day - 6,
      ),
      SmsImportPreset.last30Days => DateTime(
        today.year,
        today.month,
        today.day - 29,
      ),
      SmsImportPreset.last3Months => _monthsBefore(today, 3),
    };
    return SmsImportPeriod._(start, _nextDay(today));
  }

  /// Dates choisies : du jour [first] au jour [last] inclus. Ramenées dans
  /// les bornes : pas avant [earliest], pas après aujourd'hui ; [first] et
  /// [last] échangés s'ils sont inversés.
  factory SmsImportPeriod.custom(DateTime first, DateTime last, DateTime now) {
    var a = _day(first);
    var b = _day(last);
    if (b.isBefore(a)) (a, b) = (b, a);
    final min = earliest(now);
    final today = _day(now);
    if (a.isBefore(min)) a = min;
    if (a.isAfter(today)) a = today;
    if (b.isAfter(today)) b = today;
    if (b.isBefore(a)) b = a;
    return SmsImportPeriod._(a, _nextDay(b));
  }

  /// Période brute `[start, end[`, sans bornes (tests sur des fixtures
  /// étalées sur plusieurs années).
  @visibleForTesting
  const SmsImportPeriod.raw(this.start, this.end);

  /// Premier jour qu'on peut choisir : il y a [maxMonthsBack] mois.
  static DateTime earliest(DateTime now) =>
      _monthsBefore(_day(now), maxMonthsBack);

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _nextDay(DateTime day) =>
      DateTime(day.year, day.month, day.day + 1);

  /// Même jour [months] mois plus tôt, ramené au dernier jour du mois s'il
  /// n'existe pas (31 mai → 28 ou 29 février).
  static DateTime _monthsBefore(DateTime day, int months) {
    final firstOfTarget = DateTime(day.year, day.month - months);
    final lastDayOfTarget = DateTime(
      firstOfTarget.year,
      firstOfTarget.month + 1,
      0,
    ).day;
    return DateTime(
      firstOfTarget.year,
      firstOfTarget.month,
      day.day > lastDayOfTarget ? lastDayOfTarget : day.day,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SmsImportPeriod && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'SmsImportPeriod($start, $end)';
}
