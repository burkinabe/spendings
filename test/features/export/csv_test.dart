import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/core/money/currency.dart';
import 'package:spendings/features/export/domain/csv.dart';

void main() {
  group('csvCell', () {
    test('texte simple, accents, vide et null', () {
      expect(csvCell('Marché de Zogona'), 'Marché de Zogona');
      expect(csvCell(''), '');
      expect(csvCell(null), '');
    });

    test('séparateur, guillemets et sauts de ligne', () {
      expect(csvCell('a;b'), '"a;b"');
      expect(csvCell('dit "oui"'), '"dit ""oui"""');
      expect(csvCell('ligne1\nligne2'), '"ligne1\nligne2"');
      expect(csvCell('a\r\nb'), '"a\r\nb"');
    });

    test('une virgule ne force pas les guillemets', () {
      expect(csvCell('riz, huile'), 'riz, huile');
    });

    test('espaces de bord : entre guillemets', () {
      expect(csvCell(' riz'), '" riz"');
      expect(csvCell('riz '), '"riz "');
      expect(csvCell('riz huile'), 'riz huile');
    });

    test('injection de formule : apostrophe en tête', () {
      expect(csvCell('=1+1'), "'=1+1");
      expect(csvCell('+33612345678'), "'+33612345678");
      expect(csvCell('-5 euros'), "'-5 euros");
      expect(csvCell('@SUM(A1)'), "'@SUM(A1)");
      expect(csvCell('\tcmd'), "'\tcmd");
      expect(csvCell('\rcmd'), '"\'\rcmd"');
    });

    test('injection protégée puis citée si besoin', () {
      expect(csvCell('=HYPERLINK("x";"y")'), '"\'=HYPERLINK(""x"";""y"")"');
    });

    test('un signe au milieu du texte est laissé tel quel', () {
      expect(csvCell('a=b'), 'a=b');
      expect(csvCell('x-y'), 'x-y');
      expect(csvCell("'déjà"), "'déjà");
    });
  });

  group('csvAmount', () {
    test('devise sans décimale : entier', () {
      expect(csvAmount(5000, Currency.xof), '5000');
      expect(csvAmount(0, Currency.xof), '0');
      expect(csvAmount(1234567, Currency.jpy), '1234567');
    });

    test('devise à deux décimales : virgule', () {
      expect(csvAmount(1250, Currency.eur), '12,50');
      expect(csvAmount(5, Currency.eur), '0,05');
      expect(csvAmount(100, Currency.eur), '1,00');
      expect(csvAmount(123456789, Currency.usd), '1234567,89');
    });

    test('valeur absolue, jamais de séparateur de milliers', () {
      expect(csvAmount(-1250, Currency.eur), '12,50');
      expect(csvAmount(-5000, Currency.xof), '5000');
      expect(csvAmount(100000000, Currency.xof), '100000000');
    });

    test('zéro dans la partie décimale conservé', () {
      expect(csvAmount(1005, Currency.eur), '10,05');
      expect(csvAmount(1000, Currency.eur), '10,00');
    });
  });

  group('csvDocument', () {
    test('en-tête, lignes, \\r\\n et dernière ligne terminée', () {
      final document = csvDocument(
        ['Date', 'Note', 'Montant'],
        [
          ['2026-12-01', 'Marché', const CsvRawCell('2500')],
          ['2026-12-02', 'a;b', const CsvRawCell('12,50')],
        ],
      );
      expect(
        document,
        'Date;Note;Montant\r\n'
        '2026-12-01;Marché;2500\r\n'
        '2026-12-02;"a;b";12,50\r\n',
      );
    });

    test('les montants ne sont pas modifiés, les textes sont protégés', () {
      final document = csvDocument(
        ['Note', 'Montant'],
        [
          ['=2+2', const CsvRawCell('12,50')],
          [null, const CsvRawCell('0')],
        ],
      );
      expect(document, "Note;Montant\r\n'=2+2;12,50\r\n;0\r\n");
    });

    test("l'en-tête est aussi protégé", () {
      expect(csvDocument(['=x', 'b'], []), "'=x;b\r\n");
    });

    test('sans ligne : seulement l\'en-tête', () {
      expect(csvDocument(['A', 'B'], []), 'A;B\r\n');
    });

    test('type de cellule inconnu : erreur', () {
      expect(
        () => csvDocument(
          ['A'],
          [
            [42],
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  group('csvBytes', () {
    test('BOM UTF-8 puis le texte encodé', () {
      final bytes = csvBytes('é;\r\n');
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)), 'é;\r\n');
    });

    test('document vide : le BOM seul', () {
      expect(csvBytes(''), [0xEF, 0xBB, 0xBF]);
    });
  });
}
