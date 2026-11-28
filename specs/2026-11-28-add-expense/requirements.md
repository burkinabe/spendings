# Étape 1.2 — Ajouter une dépense : exigences

Branche : `feat/add-expense` · Roadmap : étape 1.2 · Date : 2026-11-28

## Contexte

Les catégories par défaut existent depuis la phase 1.1. Cette phase livre la
première saisie réelle : enregistrer une dépense en local. La mission impose
une saisie en **3 interactions au plus** (montant, catégorie, Enregistrer) et
des montants exacts en unités mineures entières.

La table `transactions` servira aussi aux revenus (phase 1.4) et aux
transactions importées depuis les SMS Mobile Money (étape 4). Elle est donc
créée dès maintenant avec toutes ses colonnes, pour n'avoir qu'une migration.

## Périmètre

### Inclus

1. Table Drift `transactions` (schéma v3) et migration v2 → v3.
2. Modèle de domaine `Transaction` et `TransactionRepository` (ajout, lecture
   réactive des dernières transactions).
3. Bouton « + » sur l'onglet Transactions, ouvrant un **écran plein**
   « Nouvelle dépense » : montant, catégorie, date, note.
4. Message « Dépense enregistrée » après l'enregistrement, retour à l'onglet.
5. **Liste minimale provisoire** sur l'onglet Transactions : dernières saisies
   (montant, catégorie, date), sans regroupement ni filtre. Elle sera
   remplacée par la vraie liste en phase 1.3.

### Exclus (phases suivantes)

- Liste triée et groupée par jour → 1.3.
- Saisie d'un revenu → 1.4 (la colonne `type` existe déjà, l'écran ne propose
  que `expense`).
- Modifier / supprimer → 1.5.
- Choix de la devise → 1.8 (devise fixée à XOF pour l'instant).
- Remplissage de `source = sms` et `externalRef` → étape 4.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Table `transactions` complète dès la v3 : `type`, `source` (`manual` par défaut) et `externalRef` nullable. | Une seule migration ; 1.4 et 4.1 n'auront pas à modifier la table. |
| D2 | Montant stocké en **entier positif** d'unités mineures (`amount_minor > 0`) ; le sens vient de `type`. | Pas de signe ambigu ; totaux calculés selon le type. |
| D3 | Devise stockée par transaction (code ISO, ex. `XOF`), fixée à **XOF** dans cette phase via une constante unique `defaultCurrency`. | La stack impose une devise explicite ; 1.8 remplacera la constante par un réglage sans toucher au formulaire. |
| D4 | La date est un **jour civil** stocké en texte `YYYY-MM-DD`, sans heure. | Le regroupement par jour (1.3) ne dépend pas du fuseau horaire ; une dépense saisie à 23 h reste sur le bon jour après un voyage ou une synchro. |
| D5 | Ordre des transactions : `date` décroissante, puis `updatedAt` décroissant. | Ordre stable sans colonne supplémentaire. |
| D6 | `categoryId` est une référence **sans contrainte de clé étrangère SQL**. Une catégorie supprimée (tombstone) reste affichable. | À la synchro, les enregistrements peuvent arriver dans n'importe quel ordre ; une contrainte SQL ferait échouer la fusion. |
| D7 | Écran plein ouvert par un bouton « + » (FAB) de l'onglet Transactions, route `/transactions/new` empilée sur le navigateur racine (au-dessus de la barre d'onglets). Le formulaire se ferme avec `true` ; c'est l'onglet Transactions, doté de son propre `ScaffoldMessenger`, qui affiche « Dépense enregistrée ». | Place pour une grille de catégories lisible ; deep link possible. *(Précisé pendant l'implémentation : affiché par le Scaffold externe de la barre d'onglets, le message recouvrait le bouton « + ».)* |
| D8 | Formulaire : montant en premier avec **focus automatique** et clavier numérique ; catégories de dépense en **grille d'icônes** (une touche) ; date = aujourd'hui par défaut ; note optionnelle. | Respecte la règle des 3 interactions. |
| D9 | Le montant est lu avec `Money.tryParse` existant ; refusé si vide, invalide, nul ou supérieur à 999 999 999 999 unités mineures. Note limitée à 200 caractères, espaces en trop retirés, vide → `null`. | Réutilise le code testé ; bornes évitant tout dépassement. |
| D10 | Le bouton Enregistrer reste actif ; une tentative invalide affiche l'erreur sous le champ concerné (montant manquant, catégorie non choisie). | Erreur visible au moment où l'utilisateur agit. |
| D11 | Le modèle `Transaction` reste une classe immuable simple (sans `freezed`), comme `Category`. | Cohérent avec la décision D10 de la phase 1.1. |

## Schéma `transactions` (v3)

| Colonne | Type | Contraintes |
|---|---|---|
| `id` | TEXT(36) | clé primaire (SyncColumns) |
| `updated_at` | TEXT ISO-8601 | non nul (SyncColumns) |
| `deleted_at` | TEXT ISO-8601 | nullable (SyncColumns) |
| `device_id` | TEXT | non nul (SyncColumns) |
| `type` | TEXT | `expense` ou `income` |
| `amount_minor` | INTEGER | non nul, > 0 |
| `currency` | TEXT(3) | code ISO 4217 connu de `Currency` |
| `date` | TEXT | `YYYY-MM-DD` |
| `category_id` | TEXT(36) | non nul (sans clé étrangère SQL, voir D6) |
| `note` | TEXT | nullable, 1–200 caractères si présent |
| `source` | TEXT | `manual` (défaut) ou `sms` |
| `external_ref` | TEXT | nullable |

Index sur `(deleted_at, date)` pour la liste.

## Contraintes héritées (mission et stack)

- Hors-ligne : tout fonctionne sans réseau ; aucune donnée ne quitte l'appareil.
- Jamais de `double` pour un montant.
- Textes de l'interface uniquement via les fichiers ARB (français, anglais).
- Migration testée : aucune perte de données pour un utilisateur en v2.
