/// Une devise ISO 4217 et son nombre de décimales (unités mineures).
///
/// Exemple : EUR a 2 décimales (1 € = 100 centimes), XOF n'en a aucune.
final class Currency {
  const Currency._(this.code, this.decimalDigits);

  /// Code ISO 4217 en majuscules, ex. `XOF`.
  final String code;

  /// Nombre de décimales de l'unité mineure (0 à 3).
  final int decimalDigits;

  /// Nombre d'unités mineures dans une unité (100 pour EUR, 1 pour XOF).
  int get minorPerMajor => _pow10(decimalDigits);

  static const xof = Currency._('XOF', 0); // Franc CFA (UEMOA)
  static const xaf = Currency._('XAF', 0); // Franc CFA (CEMAC)
  static const eur = Currency._('EUR', 2);
  static const usd = Currency._('USD', 2);
  static const gbp = Currency._('GBP', 2);
  static const chf = Currency._('CHF', 2);
  static const cad = Currency._('CAD', 2);
  static const mad = Currency._('MAD', 2);
  static const ngn = Currency._('NGN', 2);
  static const ghs = Currency._('GHS', 2);
  static const gnf = Currency._('GNF', 0);
  static const jpy = Currency._('JPY', 0);

  /// Devises proposées dans l'application.
  static const all = [
    xof,
    xaf,
    eur,
    usd,
    gbp,
    chf,
    cad,
    mad,
    ngn,
    ghs,
    gnf,
    jpy,
  ];

  static final Map<String, Currency> _byCode = {for (final c in all) c.code: c};

  /// Retrouve une devise connue par son code, insensible à la casse.
  ///
  /// Lève [ArgumentError] si le code n'est pas pris en charge.
  factory Currency.fromCode(String code) {
    final currency = _byCode[code.toUpperCase()];
    if (currency == null) {
      throw ArgumentError.value(code, 'code', 'Devise non prise en charge');
    }
    return currency;
  }

  @override
  bool operator ==(Object other) =>
      other is Currency &&
      other.code == code &&
      other.decimalDigits == decimalDigits;

  @override
  int get hashCode => Object.hash(code, decimalDigits);

  @override
  String toString() => code;
}

int _pow10(int exponent) {
  var result = 1;
  for (var i = 0; i < exponent; i++) {
    result *= 10;
  }
  return result;
}
