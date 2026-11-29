# Étape 1.6 — Filtres : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Modèle de filtre (domaine)

1.1. Créer `TransactionFilter` (mois, type, catégories), immuable, avec
     égalité, `isActive`, `copyWith` et `cleared()` (D1).
1.2. Créer un type `YearMonth` (année, mois) : premier et dernier jour,
     mois précédent et suivant, comparaison.
1.3. Règle D7 : choisir un type retire les catégories de l'autre type.
1.4. Tests unitaires : égalité, `isActive`, bornes du mois (février,
     décembre → janvier), changement de type et catégories.

## 2. Requêtes filtrées

2.1. `watchPage(limit, filter)` : conditions SQL sur le mois (`date`
     entre le premier et le dernier jour), le type et les catégories
     (`category_id IN (…)`) (D3).
2.2. `watchDailyTotals(from, filter)` : mêmes conditions (D4).
2.3. `watchSummary(filter)` : revenus, dépenses et solde par devise, sur
     toutes les transactions filtrées (D9).
2.4. Tests sur base en mémoire : chaque critère seul et combinés ;
     pagination filtrée sans doublon ni trou ; totaux du jour filtrés ;
     résumé exact au-delà de la première page ; devises séparées ;
     tombstones exclus.

## 3. État des filtres et de la liste

3.1. `transactionFilterProvider` (`Notifier`) : mois, type, catégories,
     effacer (D2).
3.2. `transactionListProvider` lit le filtre ; un changement de filtre
     remet la limite à 100 (D3).
3.3. `transactionSummaryProvider` : le résumé du filtre actif.
3.4. Tests : changer de filtre réinitialise la pagination ; l'état tient
     entre deux lectures ; un ajout qui ne correspond pas au filtre
     n'apparaît pas (D11).

## 4. Interface

4.1. Rangée de puces sous la barre de titre : Mois, Type, Catégories,
     Effacer (D5–D8).
4.2. Barre « ‹ mois › » sous les puces quand le mois est actif ; flèche ›
     inactive sur le mois en cours.
4.3. Menu du type ; feuille des catégories (cases à cocher, « Tout
     effacer », « Appliquer »).
4.4. Carte du total de la sélection en tête de liste (D9).
4.5. État vide filtré avec « Effacer les filtres » (D10).
4.6. Textes FR/EN.
4.7. Tests de widget : chaque puce filtre la liste ; navigation entre
     mois ; › inactive sur le mois en cours ; catégories selon le type ;
     libellé de la puce Catégories ; Effacer ; total de la sélection ;
     état vide filtré ; filtres conservés en changeant d'onglet ; anglais.

## 5. Finalisation

5.1. Mettre à jour `docs/database.md` (requêtes filtrées, résumé).
5.2. Cocher l'étape 1.6 dans `specs/roadmap.md`.
5.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
