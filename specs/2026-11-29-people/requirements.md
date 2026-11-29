# Étape 2.1 — Personnes : exigences

Branche : `feat/people` · Roadmap : étape 2.1 · Date : 2026-11-29

## Contexte

L'étape 2 ouvre le registre des **dettes et créances**, deuxième besoin de
la mission : « J'ai oublié à qui j'ai prêté / combien je dois encore ». Une
dette ou une créance est toujours liée à une **personne** (famille, amis,
collègues, tontine). Cette étape crée les personnes, seules, avant les
dettes (2.2) : on doit pouvoir en ajouter, les corriger et en retirer.

L'onglet Dettes est aujourd'hui un état vide ; ses listes « Je dois » /
« On me doit » arrivent à l'étape 2.3.

## Périmètre

### Inclus

1. Table synchronisée **`people`** (nom, téléphone facultatif), migration
   v4 → v5.
2. Écran **Personnes**, ouvert depuis l'onglet Dettes : liste triée par
   nom, bouton « + », toucher une ligne pour modifier.
3. **Formulaire** plein écran : nom, téléphone.
4. **Supprimer** une personne (suppression logique) avec « Annuler ».
5. Textes FR/EN.

### Exclus (phases suivantes)

- Dettes, créances, soldes par personne → étapes 2.2 à 2.7.
- Import depuis les contacts du téléphone (permission, dépendance).
- Appeler ou écrire à une personne depuis l'application.
- Recherche dans les personnes → étape 7.1.
- Fusion de deux personnes en double.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Table **`people`** avec `SyncColumns` : `name` (texte, 1 à 50 caractères), `phone` (texte facultatif, 30 caractères au plus). Migration **v4 → v5** (`createTable`), schéma exporté et test de migration. Code dans `lib/features/people/` (domain / data / presentation), comme prévu par `tech-stack.md`. | Modèle de données de la stack ; synchronisable comme le reste. |
| D2 | **Accès** : une icône « Personnes » dans la barre de l'onglet Dettes ouvre l'écran Personnes (`/debts/people`). L'état vide de l'onglet garde son message et ajoute un bouton « Personnes ». | Les personnes servent aux dettes ; on les trouve là où on en aura besoin. |
| D3 | **Liste** : personnes non supprimées, triées par nom sans tenir compte de la casse ni des accents. Chaque ligne : pastille avec les initiales (couleur stable déduite de l'`id`, palette des catégories), nom, téléphone en sous-titre s'il existe. Bouton « + » pour ajouter. Liste vide : « Aucune personne pour le moment » avec un bouton « Ajouter une personne ». | Lecture rapide ; les initiales distinguent sans photo. |
| D4 | **Formulaire plein écran** (au-dessus des onglets) : routes `/debts/people/new` et `/debts/people/:id/edit`. Champs : nom (focus automatique en création), téléphone (clavier téléphone). Barre : « Enregistrer », et « Supprimer » en modification. | Même logique que les formulaires de transaction et de catégorie. |
| D5 | **Nom** : obligatoire, espaces retirés aux extrémités, 1 à 50 caractères. | Seule information indispensable. |
| D6 | **Homonymes permis** : si une autre personne porte déjà ce nom (sans casse ni espaces aux extrémités), un texte d'aide (pas une erreur) s'affiche sous le champ : « Une autre personne porte ce nom : ajoutez un téléphone pour les distinguer. » L'enregistrement reste possible. | Deux « Ali » existent dans la vie réelle ; on prévient sans bloquer. |
| D7 | **Téléphone** : facultatif, espaces retirés aux extrémités, vide → `null`. Caractères permis : chiffres, espaces, `+`, `-`, `(`, `)`, `.`, avec au moins 6 chiffres ; sinon erreur « Numéro de téléphone invalide ». Stocké tel que saisi (pas de format imposé). | Numéros locaux et internationaux sans règle de pays ; seulement pour distinguer et se souvenir. |
| D8 | **Supprimer** : suppression logique (`deleted_at`) depuis le formulaire, sans confirmation, avec le message « Personne supprimée » et « Annuler » pendant 5 s. La restauration est une modification plus récente (*last-writer-wins*). À l'étape 2.2, supprimer une personne liée à des dettes sera interdit. | Geste réversible, comme pour les transactions (1.5). |
| D9 | Retour du formulaire : « Personne ajoutée » / « Personne modifiée ». Enregistrer sans changement ferme sans rien écrire. Personne introuvable à l'ouverture : état vide « Cette personne n'existe plus ». | Même comportement que les autres formulaires. |
| D10 | `updatedAt` strictement croissant à chaque modification, suppression ou restauration (+1 ms si l'horloge n'a pas avancé). | Règle commune de synchronisation. |

## Contraintes héritées (mission et stack)

- Hors-ligne, aucune donnée ne quitte l'appareil ; aucun accès aux contacts.
- Toute table synchronisée garde `SyncColumns` ; on ne supprime jamais une
  ligne synchronisée.
- Pas de clé étrangère SQL entre tables synchronisées (les dettes
  référenceront `people.id` sans contrainte).
- Migration Drift avec schéma exporté et test de migration.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).

## Notes d'implémentation

- L'aide « homonyme » est calculée en direct pendant la saisie, à partir de
  la liste des personnes déjà chargée (`hasHomonymIn`) ; le repository
  expose la même règle (`hasHomonym`).
- Les initiales sont les premières lettres des deux premiers mots du nom ;
  la couleur vient d'un hachage stable de l'`id`.
- `EmptyState` accepte maintenant un bouton facultatif (liste vide des
  personnes, onglet Dettes).
- Comme en v4, l'export du schéma v5 est retombé en analyse statique : la
  ligne `default_dart` de `transactions.source` a été remise à sa forme
  habituelle avant tout commit (procédure de `docs/database.md`).
