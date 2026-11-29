# Étape 1.3 — Liste des transactions : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Regroupement par jour (domaine)

1.1. Créer `DayGroup` (date, totaux par devise, transactions) et la fonction
     pure `groupByDay(transactions, totals)` : groupes dans l'ordre, ordre
     interne conservé.
1.2. Créer `dayLabel(date, today, l10n, locale)` : « Aujourd'hui », « Hier »,
     jour + date, année ajoutée si différente (D5).
1.3. Tests unitaires : regroupement (un jour, plusieurs jours, jour coupé
     par la pagination), libellés (aujourd'hui, hier, même année, autre
     année, changement d'année entre hier et aujourd'hui), FR et EN.

## 2. Requêtes du repository

2.1. `watchPage({required int limit})` : transactions actives avec leur
     catégorie, ordre D1 (`date`, `updatedAt`, `id`).
2.2. `watchDailyTotals({required LocalDate from})` : `SUM(amount_minor)`
     signé selon `type`, groupé par `date` et `currency`, jours ≥ `from`,
     transactions actives uniquement.
2.3. Retirer `watchRecent` et `recentTransactionsProvider` (remplacés).
2.4. Tests sur base en mémoire : ordre total stable (même jour, même
     `updatedAt`), limite respectée, totaux exacts quand une page coupe un
     jour, revenus et dépenses signés, devises séparées, tombstones exclus,
     réactivité des deux flux.

## 3. État de la liste paginée

3.1. Créer un `Notifier` `transactionListProvider` : limite courante (100),
     combine `watchPage` et `watchDailyTotals(from: plus ancien jour chargé)`,
     expose `groups`, `hasMore` et `loadMore()`.
3.2. `loadMore()` sans effet si `hasMore` est faux ou si un chargement est
     déjà en cours.
3.3. Tests du notifier : première page, `loadMore` ajoute 100, `hasMore`
     faux en fin de données, un ajout réémet sans perdre la limite.

## 4. Écran Transactions

4.1. Remplacer la liste provisoire par un `CustomScrollView` : un
     `SliverMainAxisGroup` par jour avec en-tête épinglé (libellé + total).
4.2. Ligne `TransactionTile` : catégorie (icône, couleur, nom ou « Catégorie
     inconnue »), note tronquée, montant signé.
4.3. Déclencher `loadMore()` à moins d'un écran de la fin ; indicateur de
     chargement en bas tant que `hasMore`.
4.4. Conserver l'état vide, l'erreur, le bouton « + » et le message
     « Dépense enregistrée ».
4.5. Textes FR/EN (Aujourd'hui, Hier, Catégorie inconnue).
4.6. Tests de widget : en-têtes et totaux, ordre, en-tête collant visible
     après défilement, chargement de la page suivante, dépense ajoutée
     visible sous « Aujourd'hui », anglais.

## 5. Données de démo (débogage)

5.1. `isDebugBuildProvider` (`kDebugMode`, remplaçable dans les tests).
5.2. `DemoDataService` : génération déterministe (graine fixe) selon D10,
     IDs UUID v5 `demo-<n>`, `INSERT OR IGNORE` ; suppression des seuls IDs
     de démo.
5.3. Réglages : section « Développement » visible seulement en debug, avec
     « Générer des données de démo » et « Supprimer les données de démo »
     (confirmation), message de fin.
5.4. Tests : même résultat sur deux bases ; deuxième génération sans effet ;
     la suppression épargne une vraie dépense ; section absente hors debug.

## 6. Finalisation

6.1. Mettre à jour `docs/database.md` (ordre total, requête des totaux).
6.2. Cocher l'étape 1.3 dans `specs/roadmap.md`.
6.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
