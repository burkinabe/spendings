# Étape 2.7 — Vue par personne : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Calcul du solde net (domaine)

1.1. `personBalance(...)` dans `lib/features/debts/domain/` : pour les
     dettes d'une personne, Σ restes « on me doit » − Σ restes « je dois »
     par devise, restes négatifs plafonnés à 0, devises nulles omises,
     ordre de première apparition (D1–D3).
1.2. `balancesByPerson(...)` : regroupement par `personId` (une `Map` des
     soldes) pour l'écran Personnes.
1.3. Tests unitaires : aucune dette ; une seule créance ; dette et créance
     qui s'annulent (« Quitte ») ; remboursements partiels ; dette soldée ;
     trop-perçu plafonné ; deux devises séparées ; dettes de plusieurs
     personnes bien isolées.

## 2. Providers

2.1. `personBalancesProvider` (soldes de toutes les personnes) et
     `debtsForPersonProvider(personId)`, dérivés de `debtsProvider` (D8).
2.2. `PersonRepository.watchById(id)` et `personByIdProvider(id)` en
     direct, `null` si supprimée (D9).
2.3. Tests : mise à jour en direct après ajout d'une dette, d'un
     remboursement, suppression d'une dette.

## 3. Écran Personnes

3.1. Widget `PersonBalanceText` : une phrase colorée par devise, ou
     « Quitte » (D4).
3.2. `PersonTile` : solde en sous-titre ; toucher ouvre le détail (D5).
3.3. Route `AppRoutes.person(id)` → `/debts/people/:id`, déclarée après
     `new`.

## 4. Détail d'une personne

4.1. `PersonDetailScreen` : en-tête (pastille, nom, téléphone, solde en
     grand) (D6).
4.2. Sections « Je dois » / « On me doit » réutilisant la ligne des listes
     de 2.3 ; toucher ouvre `/debts/:id` ; état vide (D6).
4.3. « Modifier » → formulaire de la personne ; résultat de suppression
     relayé à l'écran Personnes avec « Annuler » (D7).
4.4. Personne introuvable → état vide (D9).

## 5. Textes et tests d'écran

5.1. Textes FR/EN (« Te doit… », « Tu lui dois… », « Quitte »,
     sections, états vides).
5.2. Tests de widget : soldes dans la liste (me doit, je dois, quitte,
     deux devises) ; ouvrir le détail ; sections et ordre ; ouvrir une
     dette depuis le détail ; rembourser puis revenir : solde à jour ;
     modifier la personne ; personne introuvable ; anglais.

## 6. Finalisation

6.1. Mettre à jour `docs/` si besoin (aucun changement de schéma).
6.2. Cocher l'étape 2.7 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
6.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
