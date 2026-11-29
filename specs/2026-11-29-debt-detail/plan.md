# Étape 2.6 — Détail d'une dette : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Repository : modifier, supprimer, restaurer

1.1. `DebtRepository.update(...)` : garde-fous de D7 dans une transaction
     (montant ≥ remboursé, devise figée, date ≤ premier remboursement,
     échéance ≥ date) ; `updatedAt` strictement croissant (D9).
1.2. `DebtRepository.delete(id)` : dette et remboursements actifs avec le
     même `deleted_at` ; `restore(id)` : restaure la dette et les
     remboursements de ce `deleted_at` (D8).
1.3. `RepaymentRepository.watchForDebt(debtId)` (D4) ; `restore(id)` qui
     refuse un dépassement du reste (D5).
1.4. `watchById(debtId)` pour le détail en direct.
1.5. Tests : chaque garde-fou ; modification sans remboursement ;
     suppression en cascade et restauration exacte (un remboursement
     supprimé avant reste supprimé) ; restauration d'un remboursement
     refusée si elle dépasse ; ordre de l'historique ; `updatedAt`.

## 2. Écran détail

2.1. `DebtDetailScreen` (`/debts/:id`) : en-tête, statut, bouton de
     remboursement ou « Entièrement remboursée », historique (D2–D4).
2.2. Supprimer un remboursement avec « Annuler » (D5).
2.3. Supprimer la dette ; résultat affiché par l'onglet Dettes avec
     « Annuler » (D8).
2.4. Dette introuvable → état vide (D10).
2.5. Toucher une ligne des listes ouvre le détail (D1).

## 3. Modifier une dette

3.1. `DebtFormScreen` en mode modification (`/debts/:id/edit`),
     pré-rempli ; titres (D6).
3.2. Garde-fous dans le formulaire (D7) ; devise inactive si remboursée.
3.3. Sans changement : rien n'est écrit.

## 4. Textes et tests d'écran

4.1. Textes FR/EN.
4.2. Tests de widget : ouvrir le détail (soldée ou non) ; rembourser
     depuis le détail puis « Annuler » ; historique ; supprimer un
     remboursement puis « Annuler » ; modifier (sens, montant, personne) ;
     chaque garde-fou ; supprimer la dette puis « Annuler » ; dette
     introuvable ; anglais.

## 5. Finalisation

5.1. Mettre à jour `docs/database.md` (suppression en cascade des
     remboursements, restauration).
5.2. Cocher l'étape 2.6 dans `specs/roadmap.md`.
5.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
