# Étape 3.1 — Résumé du mois : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Données du résumé

1.1. `dashboardMonthProvider` : mois choisi en mémoire, mois en cours au
     départ (jour de `clockProvider`) ; `previous()` / `next()`, `next()`
     sans effet sur le mois en cours (D1).
1.2. `monthSummaryProvider` : `watchSummary` avec un `TransactionFilter`
     limité au mois choisi (D4).
1.3. Fonction pure `orderSummaries(summaries, defaultCurrency)` : devise
     par défaut d'abord, puis ordre des codes (D3).
1.4. `hasAnyTransactionProvider` : au moins une transaction non supprimée,
     pour l'état vide (D6).
1.5. Tests : mois de départ, navigation et borne ; totaux d'un mois
     (revenus, dépenses, solde) ; mois voisins exclus ; supprimées
     exclues ; plusieurs devises jamais additionnées ; ordre des cartes ;
     mise à jour en direct.

## 2. Écran Accueil

2.1. Sélecteur « ‹ mois › » sous la barre de titre (D1, D7).
2.2. `MonthSummaryCard` : revenus, dépenses, solde, couleurs (D2) ; code
     de devise si plusieurs cartes (D3).
2.3. Toucher une carte : filtre « ce mois uniquement » et onglet
     Transactions (D5).
2.4. États vides : première dépense, mois sans transaction (D6).

## 3. Textes et tests d'écran

3.1. Textes FR/EN (libellés, états vides).
3.2. Tests de widget : mois en cours au départ ; navigation ‹ › et ›
     inactif ; totaux et couleurs ; deux devises, devise par défaut en
     premier ; toucher une carte ouvre Transactions filtré ; ajout d'une
     dépense depuis l'état vide ; mois sans transaction ; mise à jour
     après ajout ; anglais.
3.3. Adapter les tests existants qui comptent sur l'Accueil vide.

## 4. Finalisation

4.1. Cocher l'étape 3.1 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md), puis fusionner la PR dans `main`.
