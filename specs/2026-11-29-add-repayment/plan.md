# Étape 2.4 — Ajouter un remboursement : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Schéma : table `repayments` (migration v6 → v7)

1.1. Table `Repayments` (D1) ; `schemaVersion` à 7, étape `from6To7`
     (table et index).
1.2. Exporter `drift_schema_v7.json` (corriger la ligne `default_dart` si
     besoin), générer les aides de test.
1.3. Modèle `Repayment`.
1.4. Tests : migration v6 → v7 avec dettes intactes, table vide ; schéma
     en version 7.

## 2. Repository des remboursements et reste

2.1. `RepaymentRepository.add({debtId, amount, date, note})` : dans une
     transaction, vérifie la dette (active), la devise, la date et le
     reste (D5, D6).
2.2. `delete(id)` (suppression logique, pour « Annuler ») (D8).
2.3. `DebtRepository.watchAll()` : somme des remboursements non supprimés
     par dette ; `DebtWithPerson` porte le montant remboursé (D2).
2.4. `findWithRemaining(debtId)` pour le formulaire.
2.5. Tests : partiel, total, dépassement refusé, devise différente
     refusée, date hors bornes refusée, dette supprimée refusée,
     remboursement supprimé exclu du reste, totaux recalculés.

## 3. Formulaire de remboursement

3.1. `RepaymentFormScreen` : rappel de la dette, montant, « Tout
     rembourser », date, note ; route `/debts/:id/repay` (D3, D4).
3.2. Erreurs de montant (dont « au-delà du reste ») et de date (D5, D6).
3.3. Dette introuvable → état vide (D9).

## 4. Listes et messages

4.1. Toucher une ligne : formulaire, ou message « déjà entièrement
     remboursée » si le reste est nul (D3, D7).
4.2. « Remboursement enregistré » avec « Annuler » (D8).
4.3. Textes FR/EN.
4.4. Tests de widget : partiel puis total, reste et totaux mis à jour,
     « Tout rembourser », montant au-delà refusé, date refusée, « Annuler »,
     dette soldée, EUR avec décimales, anglais.

## 5. Finalisation

5.1. Mettre à jour `docs/database.md` (table `repayments`, v7).
5.2. Cocher l'étape 2.4 dans `specs/roadmap.md`.
5.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
