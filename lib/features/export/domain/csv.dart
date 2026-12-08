import 'dart:convert';
import 'dart:typed_data';

import '../../../core/money/currency.dart';

/// Séparateur de colonnes du format « Excel français » (D4 de l'étape 7.3).
const csvSeparator = ';';

/// Fin de ligne (D4).
const csvLineEnd = '\r\n';

/// Un caractère qui, en tête d'une cellule de texte, ferait exécuter une
/// formule par un tableur (D5).
final _formulaStart = RegExp(r'^[=+\-@\t\r]');

/// Une cellule de **texte** prête à écrire (D4, D5).
///
/// Une cellule qui commence par `=`, `+`, `-`, `@`, une tabulation ou un
/// retour chariot est précédée d'une apostrophe, pour qu'un tableur ne
/// l'exécute jamais. Elle est entourée de guillemets (doublés à l'intérieur)
/// si elle contient `;`, `"`, un saut de ligne ou des espaces de bord. `null`
/// donne une cellule vide. Ne pas l'utiliser pour un montant : voir
/// [csvAmount].
String csvCell(String? value) {
  if (value == null || value.isEmpty) return '';
  var text = value;
  if (_formulaStart.hasMatch(text)) text = "'$text";
  final needsQuotes =
      text.contains(csvSeparator) ||
      text.contains('"') ||
      text.contains('\n') ||
      text.contains('\r') ||
      text != text.trim();
  return needsQuotes ? '"${text.replaceAll('"', '""')}"' : text;
}

/// Un montant en unités principales, **valeur absolue**, virgule décimale,
/// sans séparateur de milliers (D4) : `5000` pour 5 000 XOF, `12,50` pour
/// 1250 centimes d'EUR. Calcul sur des entiers, jamais de `double`.
String csvAmount(int minorUnits, Currency currency) {
  final value = minorUnits.abs();
  final digits = currency.decimalDigits;
  if (digits == 0) return '$value';
  final scale = currency.minorPerMajor;
  final fraction = (value % scale).toString().padLeft(digits, '0');
  return '${value ~/ scale},$fraction';
}

/// Une ligne : cellules déjà préparées ([csvCell], [csvAmount]) jointes par
/// le séparateur.
String csvRow(Iterable<String> cells) => cells.join(csvSeparator);

/// Le document CSV : [header] puis [rows] (cellules de texte brutes, que
/// cette fonction protège), chaque ligne terminée par `\r\n`.
///
/// Les cellules de [rows] sont du **texte** : un montant doit déjà être
/// formaté ([csvAmount]) et passe tel quel via [CsvRawCell].
String csvDocument(List<String> header, Iterable<List<Object?>> rows) {
  final buffer = StringBuffer()
    ..write(csvRow(header.map(csvCell)))
    ..write(csvLineEnd);
  for (final row in rows) {
    buffer
      ..write(
        csvRow(
          row.map(
            (cell) => switch (cell) {
              CsvRawCell(:final text) => text,
              final String? text => csvCell(text),
              _ => throw ArgumentError.value(cell, 'cell', 'Type inconnu'),
            },
          ),
        ),
      )
      ..write(csvLineEnd);
  }
  return buffer.toString();
}

/// Un montant ([csvAmount]) ou une date déjà formatés par l'app : écrits tels
/// quels, sans protection contre les formules (D5).
final class CsvRawCell {
  const CsvRawCell(this.text);

  final String text;
}

/// Octets du fichier : UTF-8 précédé du BOM, pour que les tableurs lisent
/// correctement les accents (D4).
Uint8List csvBytes(String document) =>
    Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(document)]);
