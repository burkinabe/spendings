# Étape 4.2 — Parseur Orange Money : exigences

Branche : `feat/orange-money-parser` · Roadmap : étape 4.2 · Date : 2026-11-30

## Contexte

L'étape 4 propose, sur Android, des transactions détectées dans les SMS de
confirmation Mobile Money (mission, problème 5). L'étape 4.1 a préparé les
données (source `sms`, référence opérateur, catégorie « Frais Mobile
Money »). Il faut maintenant **comprendre un SMS** : transformer son texte
en une transaction détectée.

Cette étape livre le **premier parseur**, pour **Orange Money Burkina
Faso** : une fonction pure, sans interface, sans base de données, sans
lecture de SMS. Elle fixe aussi le **modèle commun** (`ParsedMobileMoneySms`)
que réutiliseront les parseurs Moov Money, Wave et MTN MoMo (4.3).

Les formats de SMS varient selon le pays et changent dans le temps
(tech-stack) : le parseur est **versionné** et **testé sur des SMS réels
anonymisés** fournis par l'utilisateur.

## Périmètre

### Inclus

1. Modèle `ParsedMobileMoneySms` et ses énumérations (opérateur, nature de
   l'opération, sens).
2. Parseur **Orange Money Burkina Faso** (XOF) reconnaissant :
   - envoi d'argent / réception d'argent ;
   - retrait / dépôt (point Orange Money) ;
   - paiement marchand ou de facture (même format) ;
   - achat de crédit / forfait (pour soi ou pour un tiers).
3. Lecture des montants en **unités mineures entières**, frais,
   contrepartie, référence, date.
4. Liste des **expéditeurs** Orange Money reconnus (fonction pure).
5. Jeu de **fixtures anonymisées** dans `test/fixtures/sms/orange_money/bf/`
   et tests unitaires couvrant chaque opération et chaque cas de rejet.

### Exclus (phases suivantes)

- Autres pays Orange Money (Côte d'Ivoire, Sénégal, Mali…) : ajoutés plus
  tard, au fil des fixtures.
- Moov Money, Wave, MTN MoMo → 4.3.
- Table `sms_imports`, empreinte et dédoublonnage → 4.4.
- Choix de la catégorie, conversion en dépense/revenu, frais en dépense
  séparée → 4.5.
- Permissions, canal natif, réception et import → 4.6–4.8.
- Aucune modification du schéma de la base, aucun écran, aucun texte ARB.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Nouveau dossier `lib/features/mobile_money/` (structure de la tech-stack) : `domain/parsed_mobile_money_sms.dart` pour le modèle, `data/parsers/orange_money_bf_parser.dart` pour le parseur. Aucune dépendance à Flutter, Drift ou Riverpod dans ces fichiers. | Fonctions pures, testables en Dart seul ; prêt pour 4.3. |
| D2 | Modèle `ParsedMobileMoneySms`, classe immuable (`final class`, comme les autres modèles du domaine) avec `==` / `hashCode` : `operator` (`MobileMoneyOperator.orangeMoney`), `country` (`'BF'`), `kind` (`transferSent`, `transferReceived`, `cashOut`, `cashIn`, `merchantPayment`, `airtime`), `direction` (`incoming` / `outgoing`, vu depuis le portefeuille), `amount` (`Money`, > 0), `fees` (`Money`, 0 si absents), `counterparty` (`String?`), `reference` (`String?`), `occurredAt` (`DateTime`), `parserVersion` (`int`). Pas de texte brut dans le modèle. | Tout ce dont 4.4 (dédoublonnage) et 4.5 (validation) ont besoin, rien de plus ; le texte brut reste du ressort de `sms_imports`. |
| D3 | Signature : `ParsedMobileMoneySms? parseOrangeMoneyBfSms(String body, {required DateTime receivedAt})`. Renvoie `null` pour tout SMS non reconnu ou incomplet (pas de montant, pas de sens) ; **ne lève jamais d'exception**. | Le flux SMS est imprévisible : un échec ne doit jamais casser la réception. |
| D4 | Le parseur ne tranche pas entre dépense et revenu : il rapporte la **nature** et le **sens** fidèlement. Dépôt = `incoming`, retrait = `outgoing`, même si ces opérations ne sont ni un revenu ni une dépense. La traduction (et le traitement des dépôts/retraits) appartient à 4.5. | Garder le parseur factuel ; la règle métier reste à un seul endroit. |
| D5 | Montants : devise **XOF**, 0 décimale. Formats réels : `5,000.00` (virgule = milliers, point = décimales), `25000.0`, `1050`, suffixe `FCFA`. Partie décimale acceptée seulement si elle est nulle (`.0`, `.00`). Frais : `Frais: 0.0 FCFA` ou `Frais:  FCFA` (vide) → 0 ; absents → 0. Jamais de `double` : lecture du texte en `int`. Un montant illisible ou avec des décimales non nulles → `null` pour tout le SMS. | Exactitude des montants (mission) ; mieux vaut ne rien proposer que proposer faux. |
| D6 | Date : aucun SMS réel n'écrit de date, mais la référence la contient : `PP261130.1329.…` = 30/11/2026 à 13:29 (`AAMMJJ.HHMM`, heure du Burkina, UTC+0). `occurredAt` vient de la référence ; si elle est absente ou illisible, `receivedAt`. | La date de l'opération, pas celle de réception (utile pour l'import ponctuel en 4.8). |
| D7 | Contrepartie : nom s'il est présent (`70000001,ISSOUFOU` → `ISSOUFOU` ; `7000003 AGENT …` → `AGENT …`), sinon numéro tel qu'écrit. Nom de marchand répété deux fois dans le SMS → gardé une fois. `null` pour un achat de crédit ou de forfait pour soi (`UNITE AIRTIME`, `Forfait Internet`). | Information utile à la validation, sans interprétation. |
| D8 | Rejets explicites (→ `null`) : tout SMS contenant « a echoue » / « echouee » / « ayant echoue » (solde insuffisant, solde minimum, utilisateur bloqué, solde indisponible), **même s'il contient un montant et une référence** ; l'annulation d'un paiement échoué (« L annulation du paiement … a reussi pour un montant de … ») est aussi rejetée : le paiement n'a jamais eu lieu. Plus : code OTP, promo, SMS d'un autre opérateur, texte vide. Le rejet est vérifié **avant** toute reconnaissance d'opération. | Un SMS qui n'est pas une opération réussie ne doit jamais devenir une proposition ; plusieurs échecs portent une référence `MP` valide. |
| D9 | Version : constante `orangeMoneyBfParserVersion = 1`, recopiée dans chaque résultat. Toute modification du comportement sur une fixture existante incrémente la version. | Versionnage demandé par la tech-stack ; utile en 4.4 pour retraiter. |
| D10 | Expéditeurs : `isOrangeMoneySender(String sender)` reconnaît **`OrangeMoney`** (expéditeur confirmé par l'utilisateur), en comparant sans tenir compte de la casse ni des espaces (`Orange Money` accepté). L'expéditeur `Orange` seul n'est **pas** reconnu (promos, crédit). | Le filtre natif (4.7) et l'import (4.8) s'appuieront dessus. |
| D11 | Fixtures : SMS **réels fournis par l'utilisateur**, anonymisés **avant tout commit** (noms → noms fictifs, numéros → `7000000X`, références → même préfixe et même date/heure, numéro final inventé, soldes modifiés). Fichier `test/fixtures/sms/orange_money/bf/cases.json` : liste de `{ id, origin, sender, receivedAt, body, expected }` (`expected: null` pour un rejet). Le fichier brut (`real_orange_money_sms.md`) reste hors de git (`.git/info/exclude`). | Tests sur la vraie forme des messages ; aucune donnée personnelle dans le dépôt. |
| D12 | Nature de l'opération : déterminée par le **préfixe de la référence** et confirmée par le texte. `PP` + « transfere » → envoi, `PP` + « recu » → réception, `CI` → dépôt, `CO` → retrait, `MP` → paiement (crédit/forfait si le bénéficiaire est `UNITE AIRTIME` ou `Forfait Internet`, sinon marchand), `MO` + « unites Orange » → crédit pour un tiers. Préfixe et texte en désaccord → `null`. | Les phrases se ressemblent (« vous avez recu » sert au dépôt agent et au transfert reçu) ; le préfixe les distingue. |

## Contraintes héritées (mission et stack)

- Les SMS ne quittent jamais le téléphone : cette étape ne lit aucun SMS
  de l'appareil ; seules des fixtures anonymisées entrent dans le dépôt.
- Montants en unités mineures entières, devise explicite, jamais de
  `double`.
- Aucune logique métier côté Kotlin : le parseur est en Dart.
- Parseurs versionnés et testés sur fixtures anonymisées
  (`test/fixtures/sms/`).

## Ajustements après lecture des SMS réels (avant implémentation)

- **Solde retiré du modèle** : Orange écrit le solde avec 4 décimales
  (`2563.0881 FCFA`), impossible à représenter exactement en XOF entier ;
  aucune étape de la roadmap ne s'en sert. Le parseur l'ignore.
- **Paiement de facture fusionné avec paiement marchand** : même phrase
  (« Votre paiement de … a … »), même préfixe `MP` ; rien ne permet de les
  distinguer. Le nom du bénéficiaire suffit à l'utilisateur.
- **Rejets réels** : 5 SMS d'échec fournis (dont une annulation de
  paiement échoué, qui contient un montant et une référence `MP`) → D8
  précisé. Aucun SMS réel d'OTP ni de promo fourni : ces rejets sont
  testés sur des textes synthétiques marqués `origin: "synthetic"`.
- **Date lue dans la référence** (D6), **nature par préfixe** (D12),
  formats de montants réels (D5), expéditeur `OrangeMoney` (D10).

## Ajustements pendant l'implémentation

- **D2** : le champ s'appelle `mobileOperator` (et non `operator`, mot
  réservé de Dart dans une déclaration de classe).
- **D5** : les frais du modèle = `Frais` + `Taxe` (les deux sont prélevés
  par l'opérateur ; vides dans tous les SMS réels). Une taxe illisible
  rejette le SMS comme des frais illisibles.
- **D12** : la référence est **obligatoire** (la nature en dépend) ; un
  SMS sans référence est rejeté. `reference` reste nullable dans le modèle
  pour les autres opérateurs (4.3).
