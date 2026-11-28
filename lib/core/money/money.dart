import 'package:intl/intl.dart';

import 'currency.dart';

export 'currency.dart';

/// Un montant exact dans une devise donnée.
///
/// Stocké en **unités mineures entières** (centimes pour EUR, francs pour XOF) :
/// aucun calcul ne passe par un `double`, donc aucune erreur d'arrondi.
/// Les opérations entre devises différentes lèvent [CurrencyMismatchError].
final class Money implements Comparable<Money> {
  const Money(this.minorUnits, this.currency);

  const Money.zero(this.currency) : minorUnits = 0;

  /// Construit un montant à partir d'unités entières (ex. 15 € → 1500 centimes).
  Money.major(int units, this.currency)
    : minorUnits = units * currency.minorPerMajor;

  /// Montant en unités mineures.
  final int minorUnits;

  final Currency currency;

  bool get isZero => minorUnits == 0;
  bool get isPositive => minorUnits > 0;
  bool get isNegative => minorUnits < 0;

  Money abs() => isNegative ? -this : this;

  Money operator +(Money other) =>
      Money(minorUnits + _sameCurrency(other).minorUnits, currency);

  Money operator -(Money other) =>
      Money(minorUnits - _sameCurrency(other).minorUnits, currency);

  Money operator -() => Money(-minorUnits, currency);

  /// Multiplie par un entier (ex. quantité).
  Money operator *(int factor) => Money(minorUnits * factor, currency);

  bool operator <(Money other) => compareTo(other) < 0;
  bool operator <=(Money other) => compareTo(other) <= 0;
  bool operator >(Money other) => compareTo(other) > 0;
  bool operator >=(Money other) => compareTo(other) >= 0;

  @override
  int compareTo(Money other) =>
      minorUnits.compareTo(_sameCurrency(other).minorUnits);

  /// Somme de montants ; renvoie zéro dans [currency] si [amounts] est vide.
  static Money sum(Iterable<Money> amounts, Currency currency) =>
      amounts.fold(Money.zero(currency), (total, m) => total + m);

  /// Lit un montant saisi par l'utilisateur, ou `null` s'il est invalide.
  ///
  /// Accepte espaces, `,` ou `.` comme séparateurs : `1 500`, `1.500,50`,
  /// `1,500.50`, `12,5`, `-3`. Un séparateur unique suivi de plus de chiffres
  /// que la devise n'a de décimales est lu comme séparateur de milliers
  /// (`1.500` en XOF = 1500, `1,234` en EUR = 1234). Les groupes de milliers
  /// doivent faire 3 chiffres : `1,2345` ou `1.5` en XOF sont refusés.
  static Money? tryParse(String input, Currency currency) {
    var text = input.replaceAll(RegExp(r'[\s  ]'), '');
    var negative = false;
    if (text.startsWith('-')) {
      negative = true;
      text = text.substring(1);
    }
    if (text.isEmpty || !RegExp(r'^[0-9.,]+$').hasMatch(text)) return null;

    final lastSeparator = text.lastIndexOf(RegExp('[.,]'));
    var integerPart = text;
    var fractionPart = '';
    if (lastSeparator >= 0) {
      final separator = text[lastSeparator];
      final after = text.substring(lastSeparator + 1);
      final otherKind = separator == ',' ? '.' : ',';
      final separatorCount = separator.allMatches(text).length;
      final isDecimal =
          // Deux types de séparateurs : le dernier est décimal (1.500,50).
          text.contains(otherKind) ||
          // Un seul séparateur, suivi d'au plus `decimalDigits` chiffres.
          (separatorCount == 1 && after.length <= currency.decimalDigits);
      if (isDecimal) {
        integerPart = text.substring(0, lastSeparator);
        fractionPart = after;
        if (integerPart.contains(separator)) return null;
      }
    }

    // Ce qui reste comme séparateurs groupe les milliers : chaque groupe après
    // le premier fait exactement 3 chiffres (refuse « 1.5.6 », « 1,2345 »).
    final groups = integerPart.split(RegExp('[.,]'));
    if (groups.skip(1).any((group) => group.length != 3)) return null;

    final digits = groups.join();
    if (fractionPart.length > currency.decimalDigits) return null;
    if (digits.isEmpty && fractionPart.isEmpty) return null;

    final paddedFraction = fractionPart.padRight(currency.decimalDigits, '0');
    final minor = int.tryParse(
      '${digits.isEmpty ? '0' : digits}$paddedFraction',
    );
    if (minor == null) return null;
    return Money(negative ? -minor : minor, currency);
  }

  /// Formate le montant pour l'affichage, ex. `1 500 F CFA`, `12,50 €`.
  ///
  /// [locale] est un tag de langue (`fr`, `en-US`…). La conversion en `double`
  /// n'a lieu qu'ici, pour l'affichage, et reste exacte jusqu'à ~9×10¹³.
  String format(String locale, {bool withSymbol = true}) {
    final formatter = withSymbol
        ? NumberFormat.simpleCurrency(
            locale: locale,
            name: currency.code,
            decimalDigits: currency.decimalDigits,
          )
        : NumberFormat.decimalPatternDigits(
            locale: locale,
            decimalDigits: currency.decimalDigits,
          );
    return formatter.format(minorUnits / currency.minorPerMajor);
  }

  /// Représentation JSON stable, utilisée pour la synchronisation.
  Map<String, Object> toJson() => {
    'minorUnits': minorUnits,
    'currency': currency.code,
  };

  factory Money.fromJson(Map<String, Object?> json) => Money(
    json['minorUnits']! as int,
    Currency.fromCode(json['currency']! as String),
  );

  Money _sameCurrency(Money other) {
    if (other.currency != currency) {
      throw CurrencyMismatchError(currency, other.currency);
    }
    return other;
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(minorUnits, currency);

  @override
  String toString() => 'Money($minorUnits ${currency.code})';
}

/// Levée quand on combine des montants de devises différentes.
final class CurrencyMismatchError extends ArgumentError {
  CurrencyMismatchError(this.left, this.right)
    : super('Devises différentes : ${left.code} et ${right.code}');

  final Currency left;
  final Currency right;
}
