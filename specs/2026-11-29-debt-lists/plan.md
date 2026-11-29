# Étape 2.3 — Listes « Je dois » / « On me doit » : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Calcul du reste et des totaux (domaine)

1.1. `remaining(debt, repayments)` : montant − remboursements, sans
     plafond ; erreur si une devise diffère (D3).
1.2. `DebtTotals.of(entries)` : reste par devise (ordre stable) et nombre
     de lignes (D4).
1.3. Tests : sans remboursement, partiel, exact, trop-perçu, devise
     différente refusée ; totaux XOF et EUR séparés, liste vide.

## 2. État de l'onglet

2.1. `debtsByDirectionProvider` : les dettes de `debtsProvider` séparées
     par sens, dans l'ordre de 2.2 (D5).
2.2. `debtTabProvider` : sous-onglet choisi, en mémoire (D2).
2.3. Tests : séparation par sens, ordre conservé, sous-onglet gardé.

## 3. Interface

3.1. `TabBar` / `TabBarView` « Je dois » / « On me doit » (D1).
3.2. Carte de total par liste (D4) ; ligne avec date, échéance et reste
     signé (D6).
3.3. États vides par liste avec leur bouton (D7).
3.4. « + » avec le sens de la liste affichée ; paramètre `direction` de
     la route ; retour sur la liste du sens enregistré (D8).
3.5. Textes FR/EN (titres, totaux, pluriels, états vides).
3.6. Tests de widget : séparation, totaux par devise, glisser, sous-onglet
     conservé en changeant d'onglet principal, « + » préselectionné, retour
     sur le bon sous-onglet, états vides, anglais.

## 4. Finalisation

4.1. Cocher l'étape 2.3 dans `specs/roadmap.md`.
4.2. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
