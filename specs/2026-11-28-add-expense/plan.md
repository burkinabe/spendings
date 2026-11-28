# Étape 1.2 — Ajouter une dépense : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Modèle de domaine

1.1. Créer les enums `TransactionType { expense, income }` et
     `TransactionSource { manual, sms }` avec conversion texte.
1.2. Créer le type `LocalDate` (année, mois, jour) dans `core/` : depuis un
     `DateTime` local, vers/depuis `YYYY-MM-DD`, comparaison.
1.3. Créer la classe immuable `Transaction` (id, type, `Money` amount, date,
     categoryId, note, source, externalRef) avec ses invariants (montant > 0).
1.4. Ajouter la constante `defaultCurrency = Currency.xof` (D3).
1.5. Tests unitaires : conversions des enums, `LocalDate` (aller-retour,
     fin de mois, année bissextile), invariants de `Transaction`.

## 2. Table et migration v2 → v3

2.1. Ajouter la table `Transactions` (mixin `SyncColumns`) selon le schéma des
     exigences, avec l'index `(deleted_at, date)`.
2.2. La déclarer dans `@DriftDatabase`, passer `schemaVersion` à 3.
2.3. `dart run build_runner build` puis `dart run drift_dev make-migrations`
     (export `drift_schema_v3.json`, étapes et tests générés).
2.4. Écrire `from2To3` : créer la table et son index.
2.5. Compléter le test de migration : une base v2 (avec une catégorie
     renommée et `device_id`) migre en v3 sans perte.

## 3. Repository et providers

3.1. Créer `TransactionRepository` :
     - `addExpense({amount, date, categoryId, note})` : génère l'UUID v4,
       remplit `updatedAt` (horloge `Clock`), `deviceId`, `source = manual`,
       normalise la note (D9) ;
     - `watchRecent({limit})` : transactions actives triées selon D5.
3.2. Exposer `transactionRepositoryProvider` et `recentTransactionsProvider`.
3.3. Tests sur base en mémoire : enregistrement complet des champs, note
     normalisée, tri, exclusion des tombstones, réactivité du flux.

## 4. Formulaire « Nouvelle dépense »

4.1. Ajouter la route `/transactions/new` (sous-route de la branche
     Transactions) et le FAB « + » sur l'onglet Transactions.
4.2. Créer `AddExpenseScreen` : champ montant (focus auto, clavier
     numérique, suffixe devise), grille des catégories de dépense
     (`categoriesByTypeProvider(expense)`), sélecteur de date (aujourd'hui
     par défaut), note optionnelle, bouton Enregistrer.
4.3. Validation selon D9/D10, messages d'erreur sous les champs.
4.4. À l'enregistrement : appel du repository, retour à l'onglet avec le
     résultat `true`, message « Dépense enregistrée » affiché par l'onglet
     (sans recouvrir le bouton « + »).
4.5. Textes FR/EN dans les fichiers ARB.
4.6. Tests de widget : saisie complète en 3 interactions, erreurs (montant
     vide, nul, invalide ; catégorie manquante), date modifiée, note
     enregistrée, message affiché.

## 5. Liste minimale provisoire

5.1. Remplacer l'état vide de `TransactionsScreen` par la liste des
     dernières dépenses (montant formaté, icône et nom de catégorie, date
     localisée) ; état vide conservé s'il n'y a rien.
5.2. Commentaire `// Provisoire : remplacé en 1.3` dans le widget.
5.3. Test de widget : la dépense ajoutée apparaît en tête de liste.

## 6. Finalisation

6.1. Mettre à jour `docs/database.md` (table `transactions`, règles D2, D4, D6).
6.2. Cocher l'étape 1.2 dans `specs/roadmap.md`.
6.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
