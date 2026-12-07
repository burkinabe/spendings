import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendings/features/search/domain/search_matcher.dart';

void main() {
  group('normalizeSearchText', () {
    test('minuscules', () {
      expect(normalizeSearchText('MARCHÉ Ouaga'), 'marche ouaga');
    });

    test('accents français', () {
      expect(
        normalizeSearchText('àâä çé èêë îï ôö ùûü ÿ œuvre æ'),
        'aaa ce eee ii oo uuu y oeuvre ae',
      );
    });

    test('majuscules accentuées', () {
      expect(normalizeSearchText('ÉCOLE À Ç'), 'ecole a c');
    });

    test('chiffres, ponctuation et lettres non latines conservés', () {
      expect(normalizeSearchText('12,50 € - Ωmega'), '12,50 € - ωmega');
    });

    test('texte vide', () {
      expect(normalizeSearchText(''), '');
    });
  });

  group('searchTerms', () {
    test('coupe sur les espaces, normalise', () {
      expect(searchTerms('  Ouaga   Marché '), ['ouaga', 'marche']);
    });

    test('tabulations et retours à la ligne comptent comme des espaces', () {
      expect(searchTerms('a\tb\nc'), ['a', 'b', 'c']);
    });

    test('requête vide ou d\'espaces : aucun mot', () {
      expect(searchTerms(''), isEmpty);
      expect(searchTerms('   \t '), isEmpty);
    });

    test('virgule décimale devient un point', () {
      expect(searchTerms('12,50'), ['12.50']);
      expect(searchTerms('12.50'), ['12.50']);
    });

    test('virgule dans un mot non numérique conservée', () {
      expect(searchTerms('a,b'), ['a,b']);
    });
  });

  group('amountSearchText', () {
    test('devise sans décimale : entier', () {
      expect(amountSearchText(5000, 'XOF'), '5000');
      expect(amountSearchText(0, 'XOF'), '0');
    });

    test('deux décimales', () {
      expect(amountSearchText(1250, 'EUR'), '12.50');
      expect(amountSearchText(5, 'EUR'), '0.05');
      expect(amountSearchText(100, 'EUR'), '1.00');
    });

    test('valeur absolue', () {
      expect(amountSearchText(-1250, 'EUR'), '12.50');
    });

    test('devise inconnue : entier', () {
      expect(amountSearchText(1250, 'ZZZ'), '1250');
    });
  });

  group('matchesQuery', () {
    test('casse et accents ignorés', () {
      expect(matchesQuery('cafe', ['Café du matin']), isTrue);
      expect(matchesQuery('CAFÉ', ['cafe']), isTrue);
    });

    test('sous-chaîne', () {
      expect(matchesQuery('arch', ['Marché']), isTrue);
    });

    test('tous les mots requis, dans le désordre', () {
      expect(matchesQuery('ouaga marche', ['Marché de Ouagadougou']), isTrue);
      expect(matchesQuery('marche ouaga', ['Marché de Ouagadougou']), isTrue);
    });

    test('un mot absent écarte', () {
      expect(matchesQuery('ouaga taxi', ['Marché de Ouagadougou']), isFalse);
    });

    test('mots répartis sur plusieurs champs', () {
      expect(matchesQuery('moussa loyer', ['Loyer', 'Moussa']), isTrue);
    });

    test('un mot ne se compose pas à cheval sur deux champs', () {
      expect(matchesQuery('ab', ['a', 'b']), isFalse);
    });

    test('champs nuls ou vides ignorés', () {
      expect(matchesQuery('loyer', [null, '', 'Loyer']), isTrue);
      expect(matchesQuery('loyer', [null, '']), isFalse);
      expect(matchesQuery('loyer', const []), isFalse);
    });

    test('requête vide ou d\'espaces : jamais « tout »', () {
      expect(matchesQuery('', ['Loyer']), isFalse);
      expect(matchesQuery('   ', ['Loyer']), isFalse);
    });

    test('montant entier : 5000 trouve 5 000 F', () {
      final amount = amountSearchText(5000, 'XOF');
      expect(matchesQuery('5000', [amount]), isTrue);
      expect(matchesQuery('500', [amount]), isTrue);
      expect(matchesQuery('6000', [amount]), isFalse);
    });

    test('montant décimal : virgule et point', () {
      final amount = amountSearchText(1250, 'EUR');
      expect(matchesQuery('12,50', [amount]), isTrue);
      expect(matchesQuery('12.50', [amount]), isTrue);
      expect(matchesQuery('12,5', [amount]), isTrue);
      expect(matchesQuery('12,51', [amount]), isFalse);
    });

    test('code de devise', () {
      expect(matchesQuery('xof', ['XOF']), isTrue);
      expect(matchesQuery('eur', ['XOF']), isFalse);
    });

    test('mot et montant combinés', () {
      expect(
        matchesQuery('loyer 5000', ['Loyer', amountSearchText(5000, 'XOF')]),
        isTrue,
      );
    });

    test('caractères non latins comparés tels quels', () {
      expect(matchesQuery('ωmega', ['Ωmega']), isTrue);
      expect(matchesQuery('δ', ['Ωmega']), isFalse);
    });
  });

  group('périmètre (étape 7.1)', () {
    test('le moteur ne dépend que de la monnaie', () {
      final source = File('lib/features/search/domain/search_matcher.dart')
          .readAsStringSync();
      final imports = RegExp(
        r'^import .*$',
        multiLine: true,
      ).allMatches(source).map((m) => m.group(0)!).toList();
      expect(imports, ["import '../../../core/money/currency.dart';"]);
    });

    test('ne journalise rien', () {
      final source = File('lib/features/search/domain/search_matcher.dart')
          .readAsStringSync();
      expect(source, isNot(contains('print(')));
      expect(source, isNot(contains('debugPrint')));
    });
  });
}
