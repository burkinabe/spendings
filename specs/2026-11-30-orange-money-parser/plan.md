# Étape 4.2 — Parseur Orange Money : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Fixtures

1.1. ✅ SMS réels collés dans `real_orange_money_sms.md` (hors git) :
     envoi, réception, retrait, dépôt, paiement marchand, forfait
     internet, crédit pour soi, crédit pour un tiers. Expéditeur :
     `OrangeMoney`.
1.2. ✅ Anonymisés (D11) dans `test/fixtures/sms/orange_money/bf/cases.json`
     avec le résultat attendu de chacun.
1.3. ✅ 5 SMS réels d'échec (dont une annulation de paiement échoué)
     anonymisés et ajoutés avec `expected: null`. OTP, promo, autre
     opérateur et texte vide : cas synthétiques ajoutés au groupe 3.
1.4. ✅ L'utilisateur relit le tableau des résultats attendus.

## 2. Modèle

2.1. ✅ `lib/features/mobile_money/domain/parsed_mobile_money_sms.dart` :
     `MobileMoneyOperator`, `MobileMoneyKind`, `MobileMoneyDirection`,
     `ParsedMobileMoneySms` avec `==`, `hashCode`, `toString` (D2).
2.2. ✅ Tests : égalité, montant strictement positif, frais et montant dans
     la même devise (assertion).

## 3. Parseur

3.1. ✅ Lecture des montants XOF (D5) ; tests dédiés (`5,000.00`,
     `25000.0`, `1050`, frais vides ou `0.0`, décimales non nulles et
     montants illisibles → refus).
3.2. ✅ `parseOrangeMoneyBfSms` : nature par préfixe de référence (D12),
     frais, contrepartie, référence, date tirée de la référence (D3, D4,
     D6, D7).
3.3. ✅ Rejets explicites (D8) et absence d'exception sur toute entrée
     (texte vide, très long, caractères inattendus).
3.4. ✅ `orangeMoneyBfParserVersion` et `isOrangeMoneySender` (D9, D10).
3.5. ✅ Test piloté par `cases.json` : chaque fixture donne exactement le
     résultat attendu ; plus un test de robustesse sur des variations
     (majuscules, retours à la ligne, espaces multiples).

## 4. Finalisation

4.1. ✅ Cocher l'étape 4.2 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md), puis fusionner la PR dans `main`.
