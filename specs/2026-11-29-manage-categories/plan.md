# Étape 1.7 — Gérer les catégories : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Schéma : archivage (migration v3 → v4)

1.1. Ajouter `archivedAt` (nullable) à la table `categories` ; passer
     `schemaVersion` à 4 (D1).
1.2. Régénérer le code, exporter `drift_schema_v4.json`
     (`drift_dev make-migrations`) et écrire l'étape `from3To4`
     (`addColumn`).
1.3. Ajouter `archivedAt` au modèle `Category` (`isArchived`).
1.4. Tests : migration v3 → v4 sur une base avec catégories et
     transactions, données intactes et `archived_at` nul ; le
     pré-remplissage ne désarchive ni ne renomme rien.

## 2. Repository des catégories

2.1. `watchByType` ne renvoie que les catégories actives (D2) ;
     `watchArchived()` pour la section Archivées.
2.2. `findById(id)` (y compris archivée).
2.3. `create({name, type, icon, color})` : UUID v4, `sort_order` en fin de
     type (D10).
2.4. `update(id, {name, icon, color})` : règle du nom par défaut (D8),
     `updatedAt` strictement croissant ; renvoie `false` si la catégorie a
     disparu (le formulaire détecte « aucun changement »).
2.5. `archive(id)` / `restore(id)` (D1, D11).
2.6. `isNameTaken(name, type, {exceptId, l10n})` : comparaison sans casse
     sur les noms affichés, actives et archivées (D7).
2.7. Tests sur base en mémoire : chaque opération, ordre de fin de liste,
     nom en double refusé (casse, espaces, nom traduit d'une catégorie
     par défaut), même nom permis dans l'autre type, `updatedAt` croissant,
     archivée exclue de `watchByType`.

## 3. Icônes et couleurs

3.1. Étendre `CategoryIcons` à ≈ 30 icônes, clés existantes inchangées (D9).
3.2. Palette `CategoryColors` de 12 couleurs.
3.3. Tests : clés existantes toujours présentes, repli pour une clé
     inconnue, contraste icône blanche ≥ 3:1 pour chaque couleur.

## 4. Formulaire de catégorie

4.1. `CategoryFormScreen` : création (avec type) et modification (type en
     lecture seule) ; nom, grille d'icônes, palette, aperçu (D6).
4.2. Validation du nom (vide, trop long, déjà pris) (D7).
4.3. Barre : « Archiver » (catégorie active) ou « Restaurer » (archivée)
     (D11).
4.4. Résultat scellé (`CategoryCreated`, `CategoryUpdated`,
     `CategoryArchived(id, name)`) ; rien d'écrit sans changement ;
     catégorie introuvable → état vide (D12).
4.5. Routes `new` et `:id/edit` sur le navigateur racine.
4.6. Tests de widget : créer, modifier une catégorie par défaut, nom en
     double, type figé en modification, archiver, restaurer, catégorie
     introuvable, anglais.

## 5. Écran des catégories et intégration

5.1. `CategoriesScreen` : sections Dépenses, Revenus, Archivées (masquée si
     vide), bouton « + », toucher une ligne pour modifier (D5).
5.2. Messages au retour du formulaire, « Annuler » après un archivage
     (D11, D12).
5.3. Formulaire de transaction : catégorie archivée affichée comme choix
     sélectionné, avec la mention « archivée » (D3).
5.4. Textes FR/EN.
5.5. Tests de widget : sections, restaurer depuis la liste, une catégorie
     archivée disparaît du formulaire de transaction et de la feuille des
     filtres mais reste affichée dans la liste des transactions ; modifier
     une transaction à catégorie archivée la garde.

## 6. Finalisation

6.1. Mettre à jour `docs/database.md` (table `categories` v4,
     `archived_at`, pré-remplissage).
6.2. Cocher l'étape 1.7 dans `specs/roadmap.md`.
6.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
