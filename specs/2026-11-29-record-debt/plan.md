# Étape 2.2 — Enregistrer une dette ou une créance : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Schéma : table `debts` (migration v5 → v6)

1.1. Enum `DebtDirection` (`iOwe`, `owedToMe`) stocké en `i_owe` /
     `owed_to_me` par un convertisseur ; table `Debts` (D1).
1.2. `schemaVersion` à 6, étape `from5To6` (table et index) ; exporter
     `drift_schema_v6.json` (corriger la ligne `default_dart` si besoin),
     générer les aides de test.
1.3. Modèle `Debt` (validation du montant et de l'échéance).
1.4. Tests : migration v5 → v6 avec données intactes, table `debts` vide ;
     convertisseur du sens ; schéma en version 6.

## 2. Repository des dettes

2.1. `add({direction, personId, amount, date, dueDate, note})` (D1, D7).
2.2. `watchAll()` : non supprimées, avec leur personne (jointure à
     gauche), la plus récente d'abord (D2).
2.3. `hasDebts(personId)` ; refus de supprimer une personne liée (D9).
2.4. Tests : ajout, ordre, personne supprimée → inconnue, échéance avant
     la date refusée, devises conservées, `hasDebts`.

## 3. Formulaire de dette

3.1. `DebtFormScreen` : sens, personne, montant et devise, date, échéance,
     note ; route `/debts/new` sur le navigateur racine (D4, D6, D7).
3.2. Feuille de choix de la personne avec « Nouvelle personne » ;
     `PersonAdded(id)` (D5, D11).
3.3. Erreurs : personne manquante, montant, échéance.
3.4. Tests de widget : créance en XOF, dette en EUR, personne créée sur
     place puis choisie, erreurs, échéance effacée.

## 4. Onglet Dettes

4.1. Liste des dettes, montants signés et colorés, échéance, personne
     inconnue (D2).
4.2. Bouton « + », messages « Dette / Créance enregistrée », état vide avec
     ses deux boutons (D3, D8).
4.3. Formulaire de personne : suppression refusée si la personne a des
     dettes (D9).
4.4. Textes FR/EN.
4.5. Tests de widget : liste et ordre, signes et couleurs, état vide,
     suppression de personne refusée puis permise sans dette, anglais.

## 5. Finalisation

5.1. Mettre à jour `docs/database.md` (table `debts`, v6).
5.2. Cocher l'étape 2.2 dans `specs/roadmap.md`.
5.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
