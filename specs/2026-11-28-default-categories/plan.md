# Étape 1.1 — Catégories par défaut : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Modèle de domaine

1.1. Créer l'enum `CategoryType { expense, income }` avec conversion texte.
1.2. Créer la classe immuable `Category` (id, key, name, type, icon, color,
     sortOrder) et sa méthode `displayName(AppLocalizations)` : `name` si
     présent, sinon le nom traduit de `key`.
1.3. Créer le registre d'icônes `CategoryIcons` : nom symbolique → `IconData`,
     avec une icône de repli pour un nom inconnu.
1.4. Tests unitaires : conversion du type, choix du nom affiché, repli d'icône.

## 2. Table et migration v1 → v2

2.1. Ajouter la table `Categories` (mixin `SyncColumns`) selon le schéma des
     exigences, avec `key` unique et `type` en texte.
2.2. La déclarer dans `@DriftDatabase`, passer `schemaVersion` à 2.
2.3. `dart run build_runner build` puis `dart run drift_dev make-migrations`
     (export `drift_schema_v2.json`, `app_database.steps.dart`, tests générés).
2.4. Écrire `onUpgrade: stepByStep(from1To2: …)` : créer la table.
2.5. Compléter le test de migration généré : une base v1 avec un `device_id`
     dans `app_meta` migre en v2 sans perte et avec les catégories par défaut.

## 3. Catégories par défaut

3.1. Définir la liste `defaultCategories` (clé, type, icône, couleur, ordre).
3.2. Calculer l'UUID v5 de chaque clé avec un espace de noms fixe de l'app.
3.3. Écrire `seedDefaultCategories()` : `INSERT OR IGNORE`, `updatedAt` =
     2000-01-01Z, `deviceId` = `seed`.
3.4. L'appeler dans `beforeOpen`, après les migrations (voir D5).
3.5. Tests : 15 catégories créées ; IDs identiques sur deux bases distinctes ;
     deuxième appel sans effet ; une catégorie supprimée (tombstone) n'est
     pas recréée ; un nom modifié n'est pas écrasé.

## 4. Traductions

4.1. Ajouter dans `app_fr.arb` / `app_en.arb` un message `categoryDefaultName`
     (`select` sur la clé) et les textes de l'écran (titre, sections).
4.2. Test : chaque clé de `defaultCategories` a une traduction non vide dans
     les deux langues (pas de repli `other`).

## 5. Repository et providers

5.1. Créer `CategoryRepository` : `watchByType(CategoryType)` → flux de
     `Category` actives (`deletedAt` nul) triées par `sortOrder`, puis nom.
5.2. Exposer `categoryRepositoryProvider` et
     `categoriesByTypeProvider(type)` (StreamProvider.family).
5.3. Tests du repository sur base en mémoire, dont la réactivité du flux
     après modification d'une ligne.

## 6. Écran Réglages → Catégories

6.1. Remplacer l'état vide de Réglages par une liste avec l'entrée
     « Catégories ».
6.2. Ajouter la route `/settings/categories` (sous-route de l'onglet
     Réglages, barre de navigation conservée).
6.3. Créer `CategoriesScreen` : sections « Dépenses » et « Revenus », chaque
     ligne avec pastille de couleur, icône et nom affiché.
6.4. Tests de widget avec base en mémoire : navigation depuis Réglages, les
     15 catégories visibles en français, noms en anglais si la langue change.

## 7. Finalisation

7.1. Mettre à jour `docs/database.md` (table `categories`, règle du seed).
7.2. Cocher l'étape 1.1 dans `specs/roadmap.md`.
7.3. Dérouler [validation.md](validation.md), puis ouvrir la fusion vers `main`.
