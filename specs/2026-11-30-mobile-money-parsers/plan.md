# Étape 4.3 — Parseur Moov Money et point d'entrée : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Fixtures

1.1. ✅ SMS réels Moov Money collés (dans `real_orange_money_sms.md`, hors
     git) ; expéditeur `Moov Money`. Aucun SMS Wave : Wave reporté (D9).
1.2. ✅ Formats lus ; ajustements notés dans requirements.md.
1.3. ✅ Anonymisés (D12) dans `test/fixtures/sms/moov_money/bf/cases.json` :
     8 opérations, 2 rejets réels.
1.4. ✅ L'utilisateur relit le tableau des résultats attendus.

## 2. Socle commun

2.1. ✅ `MobileMoneyOperator.moovMoney` (D2).
2.2. ✅ Si utile, extraire la vérification commune des montants (D13) ; les
     tests Orange passent à l'identique.

## 3. Moov Money

3.1. ✅ Lecture des montants Moov (D4) ; tests dédiés (`15 000,00`, espace
     insécable, `0,00`, décimales non nulles, illisible).
3.2. ✅ `parseMoovMoneyBfSms` : nature par phrase, montant, frais,
     contrepartie, référence, date (D3, D5–D7).
3.3. ✅ Rejets (D8) et absence d'exception sur toute entrée ; cas
     synthétiques échec, code, promo, texte vide, sans référence.
3.4. ✅ `moovMoneyBfParserVersion` et `isMoovMoneySender` (D10).
3.5. ✅ Test piloté par `cases.json` ; robustesse (majuscules, retours à la
     ligne, espaces multiples).

## 4. Point d'entrée

4.1. ✅ `parseMobileMoneySms` et `isMobileMoneySender` (D11).
4.2. ✅ Tests : chaque fixture Orange et Moov passe par le point d'entrée
     avec son expéditeur ; expéditeur inconnu → `null` ; texte d'un
     opérateur avec l'expéditeur de l'autre → `null` ; chaque parseur
     renvoie `null` sur les fixtures de l'autre.

## 5. Finalisation

5.1. ✅ `specs/roadmap.md` : 4.3 renommée et cochée avec le lien vers ce
     dossier ; ligne « autres opérateurs et pays » en étape 7 (D9).
5.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md), puis fusionner la PR dans `main`.
