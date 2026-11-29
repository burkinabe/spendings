# Étape 2.5 — Statut calculé : exigences

Branche : `feat/debt-status` · Roadmap : étape 2.5 · Date : 2026-11-29

## Contexte

La mission promet de « voir automatiquement : en cours, partiellement
remboursé, soldé, en retard ». `tech-stack.md` fixe la règle : le statut
est **calculé, jamais stocké**, à partir du reste à payer (montant −
remboursements, étape 2.4) et de l'échéance (étape 2.2). Cette étape écrit
ce calcul, le teste sur toutes les combinaisons, et l'affiche dans les
listes « Je dois » / « On me doit ».

## Périmètre

### Inclus

1. Fonction pure `debtStatus(...)` et ses tests unitaires.
2. **Pastille** de statut sur chaque ligne des listes.
3. **Compteur des retards** dans la carte de total.
4. Textes FR/EN.

### Exclus (phases suivantes)

- Détail d'une dette → 2.6 ; masquer les soldées et trier par échéance
  → 2.8 ; résumé des retards au tableau de bord → 3.2 ; rappels → 7.2.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | `debtStatus(debt, repaid, today)` renvoie un `DebtStatus` : `settled`, `overdue`, `partiallyRepaid` ou `ongoing`. Fonction **pure**, sans accès à la base ni à l'horloge (`today` est passé). Aucune colonne de statut. | Règle de `tech-stack.md` ; testable sur toutes les combinaisons. |
| D2 | **Priorité** : **soldée** si le reste ≤ 0 ; sinon **en retard** si l'échéance est passée ; sinon **partiellement remboursée** si au moins un remboursement non supprimé existe (montant remboursé > 0) ; sinon **en cours**. Un retard partiellement remboursé affiche donc « En retard ». | Le retard est l'information la plus utile ; le reste affiché montre déjà le remboursement partiel. |
| D3 | **En retard** à partir du **lendemain** de l'échéance : le jour même, la dette est encore à temps. Sans échéance, jamais en retard. `today` vient de `clockProvider` (jour civil local). | Une échéance est un jour, pas une heure ; tests à date fixe. |
| D4 | **Pastille** sous le nom de la personne, avant la date : icône + texte, jamais la couleur seule. « En cours » (neutre, `schedule`), « Partiel » (bleu, `pie_chart`), « Soldée » (vert, `check_circle`), « En retard » (rouge, `warning`). Couleurs du thème, contraste du texte ≥ 4,5:1 en clair et en sombre. | Lisible d'un coup d'œil et accessible. |
| D5 | Une dette **soldée** est légèrement grisée (montant et nom en couleur secondaire) et reste dans la liste. | On voit qu'elle est réglée sans la perdre (masquage en 2.8). |
| D6 | **Carte de total** : quand des dettes de la liste sont en retard, une ligne « dont 2 en retard » en rouge, sous le nombre de dettes. Rien si aucune. | Le retard ressort sans ouvrir chaque ligne. |
| D7 | Le statut se met à jour en direct : un remboursement qui solde la dette la fait passer à « Soldée » aussitôt ; « Annuler » la remet à son statut précédent. Le passage d'un jour à l'autre est pris en compte à la prochaine construction de l'écran. | Cohérent avec la mission : statut toujours aligné sur les remboursements. |

## Contraintes héritées (mission et stack)

- Statut calculé, jamais stocké ; pas de migration.
- Montants en unités mineures entières.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).

## Notes d'implémentation

- Le thème clair est à base de sarcelle : le bleu du statut « Partiel »
  est une nouvelle couleur de `AppColors` (`partial`), distincte en clair
  et en sombre.
- Le fond des pastilles est la couleur du statut à **8 %** sur la surface :
  à 12 %, le vert des revenus (« Soldée ») ne tenait que 4,38:1 en thème
  clair. Le test de contraste couvre les quatre statuts dans les deux
  thèmes.
- `DebtTotals.of` reçoit pour chaque dette son reste et si elle est en
  retard ; `totalsOf(entries, today)` le calcule à partir des statuts.
