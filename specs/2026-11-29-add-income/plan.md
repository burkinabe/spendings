# Étape 1.4 — Ajouter un revenu : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Repository

1.1. Remplacer `addExpense` par `addTransaction({required TransactionType type,
     amount, date, categoryId, note})` (D4). Le reste du comportement ne
     change pas : note nettoyée, `updatedAt`, `deviceId`, `source = manual`.
1.2. Mettre à jour les appelants : formulaire, données de démo, tests.
1.3. Tests : un revenu enregistré avec `type = income` ; il apparaît dans
     `watchPage` et compte en positif dans `watchDailyTotals`.

## 2. Textes

2.1. Renommer les clés ARB communes `addExpense*` en `transactionForm*`
     (D5), en FR et en EN.
2.2. Ajouter les clés par type : titre « Nouveau revenu », message « Revenu
     enregistré », erreur d'enregistrement d'un revenu, libellés du
     sélecteur (« Dépense », « Revenu »).
2.3. `flutter gen-l10n`, puis corriger les références.

## 3. Formulaire générique

3.1. Renommer `AddExpenseScreen` en `TransactionFormScreen({TransactionType
     initialType})`, et `parseExpenseAmount` en `parseAmount`.
3.2. Ajouter le `SegmentedButton` Dépense / Revenu. Changer de type met à
     jour le titre et les catégories, et efface la catégorie choisie en
     gardant le montant, la date et la note (D2).
3.3. La grille de catégories reçoit le type au lieu de le fixer à
     `expense`.
3.4. Enregistrer avec `addTransaction(type: …)` et fermer avec le type
     enregistré (D7).
3.5. Route : lire `?type=income` dans `/transactions/new` (D3).
3.6. Tests de widget : le sélecteur est sur Dépense par défaut et la
     dépense tient en 3 interactions ; passer à Revenu montre les
     catégories de revenu et efface la catégorie choisie en gardant le
     montant ; un revenu enregistré apparaît dans la liste avec « + » ;
     `?type=income` ouvre sur Revenu ; anglais.

## 4. Couleurs

4.1. Créer la `ThemeExtension` `AppColors` (`income`, en clair et en
     sombre) et l'ajouter à `AppTheme` (D6).
4.2. `TransactionTile` : montant d'un revenu en vert.
4.3. En-tête de jour : total vert s'il est positif, neutre sinon. Avec
     plusieurs devises, chaque total a sa propre couleur.
4.4. Formulaire : texte du montant en vert en mode Revenu.
4.5. Tests : couleur d'une ligne de revenu, couleur neutre d'une ligne de
     dépense, couleur d'un total positif et d'un total négatif, contraste
     ≥ 4,5:1 des deux verts sur la surface.

## 5. Revenus de démo

5.1. Générer les revenus selon D8, avec une graine séparée et des IDs
     `demo-income:<n>`. Le tirage des dépenses ne change pas.
5.2. `delete()` efface aussi les IDs de revenus.
5.3. Tests : génération toujours déterministe ; un salaire par mois ; IDs
     des dépenses de démo inchangés par rapport à la phase 1.3 ;
     régénération sans effet ; suppression complète, vraies transactions
     épargnées.

## 6. Finalisation

6.1. Mettre à jour `docs/database.md` (données de démo avec revenus).
6.2. Cocher l'étape 1.4 dans `specs/roadmap.md`.
6.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
