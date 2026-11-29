# Étape 2.1 — Personnes : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Schéma : table `people` (migration v4 → v5)

1.1. Table `People` (`SyncColumns`, `name`, `phone`) ; déclarer dans
     `@DriftDatabase`, `schemaVersion` à 5, étape `from4To5`
     (`createTable`) (D1).
1.2. Régénérer, exporter `drift_schema_v5.json` (corriger la ligne
     `default_dart` si l'export retombe en analyse statique, voir
     `docs/database.md`), générer les aides de test.
1.3. Modèle `Person` (`id`, `name`, `phone`).
1.4. Tests : migration v4 → v5 avec catégories et transactions intactes,
     table `people` vide ; schéma en version 5.

## 2. Repository des personnes

2.1. `watchAll()` : non supprimées, triées par nom (sans casse ni
     accents) (D3).
2.2. `findById(id)`, `add({name, phone})`, `update({id, name, phone})`,
     `delete(id)`, `restore(id)` ; `updatedAt` strictement croissant (D8,
     D10).
2.3. `hasHomonym(name, {exceptId})` (D6).
2.4. Validation pure : `normalizePersonName`, `parsePhone` (vide → `null`,
     invalide → erreur) (D5, D7).
2.5. Tests : ajout, modification, suppression et restauration, ordre de
     tri (accents, casse), homonymes (casse, espaces, la personne
     elle-même exclue, supprimées ignorées), téléphone (valide, invalide,
     vide).

## 3. Écran Personnes

3.1. `PeopleScreen` : liste, pastilles d'initiales colorées, téléphone en
     sous-titre, « + », état vide avec « Ajouter une personne » (D3).
3.2. Messages au retour du formulaire, « Annuler » après une suppression
     (D8, D9).
3.3. Onglet Dettes : icône « Personnes » dans la barre, bouton
     « Personnes » dans l'état vide ; route `/debts/people` (D2).

## 4. Formulaire de personne

4.1. `PersonFormScreen` : création et modification, nom (focus en
     création), téléphone, Enregistrer, Supprimer (D4).
4.2. Erreurs nom vide et téléphone invalide ; aide « homonyme » (D5–D7).
4.3. Résultat scellé ; rien d'écrit sans changement ; personne introuvable
     → état vide (D9).
4.4. Routes `new` et `:id/edit` sur le navigateur racine.
4.5. Textes FR/EN.
4.6. Tests de widget : accès depuis l'onglet Dettes, ajouter, modifier,
     homonyme averti mais enregistré, téléphone invalide, supprimer puis
     « Annuler », sans changement, introuvable, liste vide, anglais.

## 5. Finalisation

5.1. Mettre à jour `docs/database.md` (table `people`, v5).
5.2. Cocher l'étape 2.1 dans `specs/roadmap.md`.
5.3. Dérouler [validation.md](validation.md), puis fusionner dans `main`.
