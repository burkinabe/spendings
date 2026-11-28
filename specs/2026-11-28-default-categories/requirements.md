# Étape 1.1 — Catégories par défaut : exigences

Branche : `feat/default-categories` · Roadmap : étape 1.1 · Date : 2026-11-28

## Contexte

L'étape 1 (Dépenses et revenus, en local) commence par les catégories : la
phase 1.2 (ajouter une dépense) aura besoin d'une catégorie à choisir. La
mission impose une saisie rapide (≤ 3 interactions), donc l'utilisateur doit
trouver des catégories prêtes dès le premier lancement, sans configuration.

Les catégories font partie des données synchronisées avec Google Drive
(étape 5) : elles utilisent les colonnes `SyncColumns` (`id`, `updatedAt`,
`deletedAt`, `deviceId`) posées à la phase 0.5.

## Périmètre

### Inclus

1. Table Drift `categories` (schéma v2) et sa migration depuis la v1.
2. Pré-remplissage des catégories par défaut, à la création de la base et lors
   de la migration v1 → v2.
3. Modèle de domaine `Category` et `CategoryRepository` exposé par Riverpod
   (lecture réactive, par type).
4. Noms des catégories par défaut traduits (français, anglais).
5. Écran en lecture seule **Réglages → Catégories** : deux sections
   (Dépenses, Revenus) avec icône, couleur et nom.

### Exclus (phases suivantes)

- Créer, renommer, recolorer, archiver une catégorie → phase 1.7.
- Choisir une catégorie dans un formulaire → phase 1.2.
- Synchronisation Drive → étape 5 (mais le modèle doit déjà s'y prêter).

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Chaque catégorie par défaut a une **clé stable** (`food`, `salary`…) stockée dans la colonne `key`. Les catégories créées par l'utilisateur (phase 1.7) auront `key = null`. | Identifier une catégorie système indépendamment de son nom ou de la langue. |
| D2 | L'**UUID d'une catégorie par défaut est déduit de sa clé** (UUID v5, espace de noms fixe propre à l'app). | Chaque appareil crée les mêmes IDs : aucune duplication à la synchronisation. |
| D3 | Colonne `name` **nullable** : `null` = afficher le nom traduit de la clé dans la langue de l'app ; une valeur = nom choisi par l'utilisateur (prioritaire). | Le nom suit la langue de l'app tant que l'utilisateur ne l'a pas renommée. |
| D4 | Les lignes pré-remplies ont `updatedAt` = **2000-01-01T00:00:00Z** et `deviceId` = `seed`. | Toute modification réelle d'un utilisateur, sur n'importe quel appareil, gagne au *last-writer-wins*. |
| D5 | Le pré-remplissage utilise `INSERT OR IGNORE` sur l'`id`, et s'exécute **à chaque ouverture** de la base (`beforeOpen`, après les migrations). | Idempotent ; ne ressuscite jamais une catégorie que l'utilisateur a supprimée (ligne *tombstone* conservée). Exécuté sur le schéma courant, il ne casse pas quand une version future modifie la table (ce qui arriverait s'il était appelé dans l'étape `from1To2`), et ajoute automatiquement une nouvelle catégorie par défaut livrée plus tard. *(Modifié pendant l'implémentation : prévu au départ dans `onCreate` et `from1To2`.)* |
| D6 | L'icône est stockée comme **nom symbolique** (`restaurant`, `bus`…) résolu par un registre en Dart, jamais comme code point. | Indépendant de la police d'icônes ; compatible avec la réduction des icônes (*tree shaking*) au build. |
| D7 | La couleur est stockée en entier ARGB 32 bits. | Simple, portable, sérialisable en JSON. |
| D8 | Colonne `sortOrder` (entier) pour l'ordre d'affichage. | Ordre stable et maîtrisé, réordonnable plus tard. |
| D9 | `type` stocké en texte (`expense` / `income`) via un enum Dart. | Lisible dans la base et dans le JSON de synchro, robuste aux réordonnancements de l'enum. |
| D10 | Le modèle `Category` est une classe immuable simple (sans `freezed` pour l'instant). | Éviter une dépendance de génération tant qu'un seul modèle existe ; `freezed` arrivera quand il y aura besoin de `copyWith` à grande échelle. |

## Schéma `categories` (v2)

| Colonne | Type | Contraintes |
|---|---|---|
| `id` | TEXT(36) | clé primaire (SyncColumns) |
| `updated_at` | TEXT ISO-8601 | non nul (SyncColumns) |
| `deleted_at` | TEXT ISO-8601 | nullable (SyncColumns) |
| `device_id` | TEXT | non nul (SyncColumns) |
| `key` | TEXT | nullable, **unique** |
| `name` | TEXT | nullable, 1–50 caractères si présent |
| `type` | TEXT | `expense` ou `income` |
| `icon` | TEXT | nom symbolique connu du registre |
| `color` | INTEGER | ARGB |
| `sort_order` | INTEGER | non nul |

## Catégories par défaut

| Type | Clé | Français | Anglais | Icône |
|---|---|---|---|---|
| Dépense | `food` | Alimentation | Food | restaurant |
| Dépense | `transport` | Transport | Transport | bus |
| Dépense | `housing` | Logement | Housing | home |
| Dépense | `utilities` | Factures (eau, électricité) | Utilities | bolt |
| Dépense | `phone_internet` | Téléphone et Internet | Phone & Internet | phone |
| Dépense | `health` | Santé | Health | health |
| Dépense | `education` | Éducation | Education | school |
| Dépense | `shopping` | Achats | Shopping | shopping |
| Dépense | `leisure` | Loisirs | Leisure | leisure |
| Dépense | `family_gifts` | Famille et dons | Family & gifts | family |
| Dépense | `other_expense` | Autres dépenses | Other expenses | other |
| Revenu | `salary` | Salaire | Salary | salary |
| Revenu | `business` | Ventes et activité | Business | business |
| Revenu | `gift_received` | Cadeaux reçus | Gifts received | gift |
| Revenu | `other_income` | Autres revenus | Other income | other |

Les couleurs sont choisies dans une palette fixe, distinctes au sein d'un même
type et lisibles en thème clair comme sombre.

## Contraintes héritées (mission et stack)

- Hors-ligne : tout fonctionne sans réseau.
- Aucune donnée ne quitte l'appareil dans cette phase.
- Textes de l'interface uniquement via les fichiers ARB.
- Migration testée : aucune perte de données pour un utilisateur en v1.
