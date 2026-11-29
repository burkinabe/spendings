# Étape 2.5 — Statut calculé : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Calcul du statut (domaine)

1.1. Enum `DebtStatus` et fonction `debtStatus(debt, repaid, today)`
     (D1–D3).
1.2. Tests unitaires de toutes les combinaisons : sans remboursement,
     partiel, total, trop-perçu ; sans échéance, échéance passée, le jour
     même, à venir ; partiel et en retard ; dette du jour.

## 2. Totaux

2.1. `DebtTotals` compte les dettes en retard (D6).
2.2. Tests : compteur à 0, à plusieurs, soldées en retard non comptées.

## 3. Interface

3.1. Pastille de statut (icône, texte, couleurs du thème) sur chaque ligne
     (D4) ; dette soldée grisée (D5).
3.2. « dont N en retard » dans la carte de total (D6).
3.3. Textes FR/EN (statuts, compteur au pluriel).
3.4. Tests : contraste des pastilles en clair et en sombre ; une dette de
     chaque statut ; passage à « Soldée » après « Tout rembourser » et
     retour après « Annuler » ; compteur ; anglais.

## 4. Finalisation

4.1. Cocher l'étape 2.5 dans `specs/roadmap.md`.
4.2. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
