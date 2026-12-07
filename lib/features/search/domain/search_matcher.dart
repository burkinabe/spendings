import '../../../core/money/currency.dart';

/// Moteur de correspondance de la recherche (étape 7.1, D3 et D4).
///
/// Fonctions pures, sans base ni interface. Ne journalisent rien : la requête
/// et les textes comparés sont des données personnelles (D7).

/// Lettres latines accentuées usuelles (français) et leur forme de base.
const _accents = <String, String>{
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', //
  'ç': 'c', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', //
  'ñ': 'n', //
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', //
  'ý': 'y', 'ÿ': 'y', //
  'œ': 'oe', 'æ': 'ae', //
};

/// Minuscules et sans accents : « Café » → `cafe`. Les autres caractères
/// (chiffres, ponctuation, lettres non latines) sont seulement mis en
/// minuscules.
String normalizeSearchText(String text) {
  final lower = text.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    out.write(_accents[char] ?? char);
  }
  return out.toString();
}

final _decimalToken = RegExp(r'^\d+[.,]\d+$');
final _spaces = RegExp(r'\s+');

/// Mots de la requête, normalisés. Une virgule décimale (« 12,50 ») devient un
/// point pour se comparer au texte des montants ([amountSearchText]). Vide si
/// la requête est vide ou ne contient que des espaces.
List<String> searchTerms(String query) => [
  for (final word in normalizeSearchText(query).trim().split(_spaces))
    if (word.isNotEmpty)
      _decimalToken.hasMatch(word) ? word.replaceFirst(',', '.') : word,
];

/// Texte d'un montant, en unités principales sans séparateur de milliers :
/// `5000` pour 5 000 F, `12.50` pour 12,50 EUR. [currencyCode] inconnu : le
/// montant est lu comme un entier.
String amountSearchText(int minorUnits, String currencyCode) {
  final digits = _digitsOf(currencyCode);
  final value = minorUnits.abs();
  if (digits == 0) return '$value';
  var scale = 1;
  for (var i = 0; i < digits; i++) {
    scale *= 10;
  }
  final fraction = (value % scale).toString().padLeft(digits, '0');
  return '${value ~/ scale}.$fraction';
}

int _digitsOf(String code) {
  try {
    return Currency.fromCode(code).decimalDigits;
  } on ArgumentError {
    return 0;
  }
}

/// `true` si **chaque** mot de [query] apparaît dans l'un des [fields] (D4).
///
/// Les champs vides ou `null` sont ignorés. Les mots peuvent venir de champs
/// différents, dans n'importe quel ordre. Requête vide : `false` (aucun
/// résultat, jamais « tout »).
bool matchesQuery(String query, Iterable<String?> fields) {
  final terms = searchTerms(query);
  if (terms.isEmpty) return false;
  final haystack = [
    for (final field in fields)
      if (field != null && field.isNotEmpty) normalizeSearchText(field),
  ].join('\n');
  return terms.every(haystack.contains);
}
