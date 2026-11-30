# Étape 4.1 — Transactions avec source : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Données

1.1. Catégorie par défaut `mobile_money_fees` en fin de liste, icône
     portefeuille, noms FR/EN (D1, D2).
1.2. `mobileMoneyFeesCategory` : la catégorie si active, sinon « Autres
     dépenses », sinon la première dépense active (D3).
1.3. `addTransaction(source:, externalRef:)` avec ses garde-fous ;
     `updateTransaction` garde source et référence (D4).
1.4. Migration v7 → v8 : index sur `external_ref` ; schéma v8 exporté
     (`make-migrations`) (D5).
1.5. Tests : catégorie ajoutée une fois, ordre des autres inchangé,
     renommée ou supprimée non recréée ; repli des frais ; création SMS et
     refus (référence sans SMS, vide, trop longue) ; modification qui
     garde la source ; **migration v7 → v8** avec données (transactions
     conservées, index créé, catégorie ajoutée une fois).

## 2. Écran

2.1. Badge « SMS » dans la ligne de la liste des transactions (D6).
2.2. Mention « Importée d'un SMS » dans le détail / formulaire de
     modification (D6).
2.3. Textes FR/EN (badge, mention, accessibilité, nom de la catégorie).
2.4. Tests de widget : badge présent pour SMS, absent pour manuelle ;
     mention dans le détail ; accessibilité ; anglais ; **360 dp** FR et
     EN avec une note longue.

## 3. Finalisation

3.1. `docs/database.md` : source, référence, index, nouvelle catégorie,
     version 8.
3.2. Cocher l'étape 4.1 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
3.3. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md) (dont la mise à jour sur le Pixel),
     puis fusionner la PR dans `main`.
