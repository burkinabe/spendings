# Étape 4.3 — Parseur Moov Money et point d'entrée : exigences

Branche : `feat/mobile-money-parsers` · Roadmap : étape 4.3 · Date : 2026-11-30

## Contexte

L'étape 4.2 a livré le modèle commun `ParsedMobileMoneySms` et le parseur
**Orange Money Burkina Faso**, testé sur des SMS réels anonymisés. Les
utilisateurs visés (mission) paient aussi par **Moov Money**, l'autre
grand opérateur Mobile Money du Burkina.

La roadmap prévoyait aussi **Wave** et **MTN MoMo**. Aucun SMS réel n'est
disponible pour eux (MTN n'opère pas au Burkina) : sans SMS réels,
impossible de les écrire et de les tester sérieusement. Ils sont reportés
(D9).

Cette étape ajoute aussi un **point d'entrée unique** qui choisit le bon
parseur d'après l'expéditeur : les étapes 4.4 à 4.8 n'appelleront que lui.

## Périmètre

### Inclus

1. Parseur **Moov Money Burkina Faso** (XOF) : envoi, réception, dépôt
   chez un agent, paiement marchand, paiement de facture (SONABEL), achat
   de forfait data, recharge de crédit pour un numéro.
2. Point d'entrée `parseMobileMoneySms` et `isMobileMoneySender` pour
   Orange Money et Moov Money.
3. Fixtures anonymisées `test/fixtures/sms/moov_money/bf/cases.json`,
   même format qu'en 4.2.
4. Roadmap : 4.3 renommée, Wave et MTN MoMo reportés.

### Exclus (phases suivantes)

- Wave, MTN MoMo, autres pays (D9).
- Retrait Moov Money chez un agent : aucun SMS réel fourni ; un tel SMS
  est rejeté (`null`) jusqu'à ce qu'une fixture existe.
- Table `sms_imports`, empreinte, dédoublonnage → 4.4 ; boîte « À
  valider » → 4.5 ; permissions, canal natif, import → 4.6–4.8.
- Aucune modification du schéma de la base, aucun écran, aucun texte ARB,
  aucune dépendance ajoutée.
- Aucun changement de comportement du parseur Orange Money (version 1).

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Nouveaux fichiers dans `lib/features/mobile_money/data/parsers/` : `moov_money_bf_parser.dart` et `mobile_money_sms_parser.dart` (point d'entrée). Aucune dépendance à Flutter, Drift ou Riverpod. | Même structure qu'en 4.2. |
| D2 | `MobileMoneyOperator` gagne `moovMoney`. Natures et sens inchangés : les opérations Moov entrent toutes dans ceux de 4.2 (facture SONABEL = `merchantPayment`, forfait data et recharge = `airtime`). | Modèle commun stable pour 4.4 et 4.5. |
| D3 | Même contrat qu'en 4.2 : `parseMoovMoneyBfSms(body, {receivedAt})` renvoie `ParsedMobileMoneySms?`, ne lève jamais d'exception, ne contient pas le texte brut ; constante `moovMoneyBfParserVersion = 1`. | Comportement uniforme entre opérateurs. |
| D4 | Montants Moov : `15 000,00 FCFA` (espace = milliers, virgule = décimales), espace insécable accepté. Décimales nulles seulement ; décimales non nulles ou montant illisible → `null`. Jamais de `double`. Montant : ligne `Montant:`, sinon `Cout:` (forfait), sinon le montant de la phrase (recharge, réception). Le `4200 F` du nom de forfait est ignoré. | Formats réels ; exactitude des montants. |
| D5 | Frais : ligne `Frais:` (ex. `150,00 FCFA` sur la facture SONABEL), 0 si absente. Les lignes `TOTAL:` et `Solde:`, la mention « dont 5% reverse au FSP » et la `Reference:` du marchand sont ignorées. | Le total se déduit, le solde est ignoré comme en 4.2. |
| D6 | Référence : le `TID:` ou le `Ref:` de Moov (10 caractères alphanumériques). Date : ligne `Date: JJ/MM/AAAA HH:MM[:SS]` (heure du Burkina, UTC+0), sinon `receivedAt`. La référence Moov ne contient pas de date. | Formats réels ; repli sûr. |
| D7 | Nature d'après la phrase : « Transfert National reussi pour X » → envoi ; « Vous avez reçu … de X » → réception ; « Depot d'argent reussi aupres de: X » → dépôt ; « Paiement reussi auprès du marchand X » → paiement marchand ; « SONABEL Recharge reussie » → paiement de facture (contrepartie `SONABEL`) ; « Vous venez de souscrire … pour le N … Cout: » → forfait ; « Vous avez rechargé le N via Moov Money avec … de crédit » → recharge. Contrepartie : nom écrit, sinon numéro bénéficiaire tel qu'écrit. Une référence est **obligatoire** : sans `TID`/`Ref` → `null`. | Chaque opération Moov a une phrase propre ; la référence sert au dédoublonnage (4.4). |
| D8 | Rejets (→ `null`), vérifiés **avant** toute reconnaissance : échec (« echec », « echoue », « annul »), code de confirmation, promotion, SMS sans montant (ex. réabonnement fibre), et **« Vous avez recu … de credit du N via MOOV Money »** : ce SMS est identique que l'utilisateur ait payé sa propre recharge ou qu'un tiers l'ait rechargé (portefeuille inchangé) ; il est donc rejeté. | Aucune proposition fausse ; décision de l'utilisateur. |
| D9 | Wave et MTN MoMo reportés : la roadmap renomme 4.3 en « Parseur Moov Money et point d'entrée » et ajoute en étape 7 une ligne « Autres opérateurs et pays Mobile Money (Wave, MTN MoMo, Orange et Moov hors Burkina) », à faire quand des SMS réels seront disponibles. | Pas de parseur sans SMS réels pour le tester. |
| D10 | Expéditeur : `isMoovMoneySender` reconnaît **`Moov Money`** (expéditeur confirmé par l'utilisateur), sans tenir compte de la casse ni des espaces (`MoovMoney` accepté). `MOOV` seul n'est pas reconnu (promos, réseau). | Seuls les SMS d'expéditeurs Mobile Money reconnus sont analysés (mission). |
| D11 | Point d'entrée : `ParsedMobileMoneySms? parseMobileMoneySms({required String sender, required String body, required DateTime receivedAt})` choisit le parseur **uniquement** d'après l'expéditeur (Orange ou Moov) ; expéditeur inconnu → `null` sans lire le texte. `bool isMobileMoneySender(String sender)` = l'un des deux. Jamais d'essai successif de tous les parseurs. | Un SMS d'un autre expéditeur n'est jamais analysé ; comportement prévisible. |
| D12 | Fixtures : SMS **réels fournis par l'utilisateur** (dans `real_orange_money_sms.md`, hors git), anonymisés **avant tout commit** : noms fictifs, numéros `2267000000X`, TID et `Ref` de même forme (3 premiers caractères gardés), codes marchand, agent, compteur et **code de recharge SONABEL** remplacés, soldes modifiés. | Tests sur la vraie forme des messages ; aucune donnée personnelle dans le dépôt. |
| D13 | Code partagé : Moov n'écrit pas les montants comme Orange (`15 000,00` contre `5,000.00`) ; seule la vérification « décimales nulles, au plus 15 chiffres, sans `double` » est commune. Elle peut être extraite dans un fichier commun **sans changer** le résultat du parseur Orange (ses 13 fixtures passent à l'identique). | Pas de duplication inutile, aucune régression. |

## Contraintes héritées (mission et stack)

- Les SMS ne quittent jamais le téléphone : cette étape ne lit aucun SMS
  de l'appareil ; seules des fixtures anonymisées entrent dans le dépôt.
- Seuls les SMS d'expéditeurs Mobile Money reconnus sont analysés.
- Montants en unités mineures entières, devise explicite, jamais de
  `double`.
- Parseurs versionnés et testés sur fixtures anonymisées
  (`test/fixtures/sms/`).

## Ajustements après lecture des SMS réels (avant implémentation)

- **Wave retiré** de 4.3 : aucun SMS réel (D9).
- **Formats Moov** (D4–D7) : montants `15 000,00`, référence `TID`/`Ref`
  sans date, ligne `Date:` sur la plupart des SMS.
- **Recharge de crédit reçue rejetée** (D8), décision de l'utilisateur.
- **Retrait Moov** : pas de SMS réel, reporté.
- Aucun SMS d'échec Moov fourni : le réabonnement fibre (sans montant) est
  le rejet réel ; échec, code et promo sont testés sur des textes
  synthétiques marqués `origin: "synthetic"`.

## Ajustements pendant l'implémentation

- **D13** : rien n'est extrait. Le seul code commun (décimales nulles, au
  plus 15 chiffres) tient en quelques lignes et dépend du séparateur de
  chaque opérateur ; l'extraire aurait touché le parseur Orange sans
  gain. À revoir au troisième parseur.
- **Tests** : un chargeur de fixtures partagé
  (`test/features/mobile_money/fixture_cases.dart`) sert aux tests Moov
  et du point d'entrée ; le test Orange de 4.2 reste inchangé.
