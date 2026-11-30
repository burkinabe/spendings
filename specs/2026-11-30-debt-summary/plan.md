# Étape 3.2 — Résumé des dettes : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Données du résumé

1.1. Fonction pure `openDebtSummary(entries, today, defaultCurrency)` :
     pour chaque sens, reste ouvert par devise (devise par défaut d'abord,
     puis ordre des codes) et nombre en retard ; soldées exclues, même en
     trop-perçu (D2, D3).
1.2. `debtSummaryProvider` : à partir de `debtsProvider`, de
     `clockProvider` et de la devise par défaut, en direct (D3).
1.3. Tests : sens séparés ; plusieurs devises jamais additionnées, ordre ;
     soldées et trop-perçus exclus ; supprimées exclues ; retard à partir
     du lendemain de l'échéance ; remboursement partiel ; aucune dette
     ouverte ; mise à jour en direct après un remboursement qui solde.

## 2. Écran Accueil

2.1. `DebtSummaryCard` sous les cartes du mois : titre « Dettes », lignes
     « Je dois » / « On me doit », « dont N en retard », « Rien » (D1, D2).
2.2. Toucher une ligne : `debtTabProvider` puis onglet Dettes (D4).
2.3. États vides de 3.1 en cartes en tête de liste ; carte des dettes
     masquée sans dette ouverte, ou pendant le chargement / en erreur
     (D5, D6).

## 3. Textes et tests d'écran

3.1. Textes FR/EN (titre, libellés, « Rien »).
3.2. Tests de widget : carte présente sous le mois ; montants, signes et
     couleurs ; deux devises ; retards en rouge ; ligne « Rien » ; carte
     absente sans dette ouverte ; visible sans aucune transaction et sur un
     mois vide ; indépendante du mois choisi ; toucher chaque ligne ouvre
     le bon sens de l'onglet Dettes ; mise à jour après un remboursement
     qui solde ; anglais ; 360 dp FR et EN sans débordement.
3.3. Adapter les tests de 3.1 qui comptent sur les états vides plein écran.

## 4. Finalisation

4.1. Cocher l'étape 3.2 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md), puis fusionner la PR dans `main`.
