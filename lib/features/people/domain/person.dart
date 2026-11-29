/// Une personne à qui l'on prête ou de qui l'on emprunte.
final class Person {
  const Person({required this.id, required this.name, this.phone});

  /// UUID v4.
  final String id;

  final String name;

  /// Téléphone tel que saisi, `null` s'il est absent.
  final String? phone;

  /// Longueur maximale d'un nom (contrainte de la colonne `name`).
  static const maxNameLength = 50;

  /// Longueur maximale d'un téléphone (contrainte de la colonne `phone`).
  static const maxPhoneLength = 30;
}

/// Nom saisi, sans espaces aux extrémités.
String normalizePersonName(String name) => name.trim();

const _accents = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'á': 'a',
  'ã': 'a',
  'å': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'í': 'i',
  'ì': 'i',
  'ñ': 'n',
  'ô': 'o',
  'ö': 'o',
  'ó': 'o',
  'ò': 'o',
  'õ': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ú': 'u',
  'ÿ': 'y',
  'œ': 'oe',
  'æ': 'ae',
};

/// Clé de tri et de comparaison d'un nom : sans espaces aux extrémités, en
/// minuscules, sans accents (D3 et D6 de la phase 2.1).
String personNameKey(String name) {
  final buffer = StringBuffer();
  for (final char in name.trim().toLowerCase().split('')) {
    buffer.write(_accents[char] ?? char);
  }
  return buffer.toString();
}

/// Téléphone lu dans la saisie (D7 de la phase 2.1) : `phone` nul si vide ;
/// `valid` faux si des caractères non permis, moins de 6 chiffres ou plus de
/// [Person.maxPhoneLength] caractères.
({String? phone, bool valid}) parsePhone(String input) {
  final text = input.trim();
  if (text.isEmpty) return (phone: null, valid: true);
  final allowed = RegExp(r'^[0-9 +\-().]+$').hasMatch(text);
  final digits = RegExp('[0-9]').allMatches(text).length;
  final valid = allowed && digits >= 6 && text.length <= Person.maxPhoneLength;
  return (phone: valid ? text : null, valid: valid);
}

/// Vrai si une personne de [people], autre que [exceptId], porte déjà ce
/// nom, sans casse ni accents ni espaces aux extrémités (D6 de la phase 2.1).
bool hasHomonymIn(Iterable<Person> people, String name, {String? exceptId}) {
  final wanted = personNameKey(name);
  return people.any((p) => p.id != exceptId && personNameKey(p.name) == wanted);
}

/// Initiales d'un nom (deux au plus), pour la pastille de la liste.
String personInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return words
      .take(2)
      .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
      .join();
}
