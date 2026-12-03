# Étape 6.2 — Export snapshot : exigences

Branche : `feat/snapshot-export` · Roadmap : étape 6.2 · Date : 2026-12-03

## Contexte

6.1 a posé le client Drive (octets dans `appDataFolder`). 6.2 produit ces
octets : une photographie complète des données synchronisées, au format
JSON, qui deviendra `spendings-snapshot.json`. Elle sera téléversée par 6.3,
relue par 6.4 et fusionnée par 6.5/6.6. 6.2 ne touche ni Drive, ni écran.

Cadre : base Drift (schéma 9), tables synchronisées avec `SyncColumns`
(`id`, `updatedAt`, `deletedAt`, `deviceId`), aucun backend, absence de
compte = état normal (5.3).

## Périmètre

### Inclus

1. **Modèle `Snapshot`** (`lib/data/snapshot/`) : `schemaVersion`,
   `exportedAt`, `deviceId`, et les lignes des cinq tables synchronisées
   (D2).
2. **Export** : lire la base et produire un `Snapshot`, puis ses octets
   UTF-8 JSON (D3, D4).
3. **Lecture** : parser des octets en `Snapshot` avec validation stricte
   (D5), sans rien écrire en base.
4. **Tests** : aller-retour, déterminisme, tombstones, exclusions, erreurs
   de lecture.

### Exclus

- Envoi vers Drive, bouton, texte utilisateur → 6.3.
- Application d'un snapshot à la base (restauration, fusion) → 6.4–6.6.
- Migration entre versions de snapshot : seule la version 1 existe ;
  une version plus récente est refusée (D5).
- Compression, chiffrement.

## Décisions

- **D1. Données incluses.** `categories`, `people`, `transactions`,
  `debts`, `repayments`, **avec** les lignes supprimées (`deletedAt`
  non nul, tombstones) pour que 6.5 propage les suppressions. Exclus :
  `sms_imports` (local, contient des textes de SMS) et `app_meta`
  (propre à l'appareil). `Transactions.source` et `externalRef` restent
  inclus.
- **D2. Enveloppe.** `{ "schemaVersion": 1, "exportedAt": <UTC ISO-8601>,
  "deviceId": <appareil exportateur>, "data": { "categories": [...],
  ... } }`. `schemaVersion` est la version du **format du snapshot**,
  indépendante de `schemaVersion` de la base Drift (qui peut évoluer sans
  changer le format tant que les champs restent compatibles).
- **D3. Déterminisme.** Lignes triées par `id` dans chaque table, clés
  JSON dans un ordre fixe, dates UTC ISO-8601 avec `Z`, jours civils
  `YYYY-MM-DD`, montants en entiers (unités mineures), `null` explicite.
  Même base + même `exportedAt` ⇒ mêmes octets.
- **D4. Une lecture cohérente.** L'export lit toutes les tables dans une
  seule transaction de lecture, pour ne pas mélanger deux états.
- **D5. Lecture stricte.** Octets non UTF-8/JSON, champ manquant ou de
  mauvais type, `schemaVersion` absent, inférieur à 1 ou **supérieur** à
  la version connue → `SnapshotException` typée (`invalid`,
  `unsupportedVersion`), sans texte brut du contenu. Les champs inconnus
  d'une version connue sont ignorés.
- **D6. Confidentialité.** Le snapshot contient noms, téléphones et notes
  de l'utilisateur : il n'est jamais journalisé ni affiché, et vit
  uniquement en mémoire/octets jusqu'à son envoi (6.3).
- **D7. Pas de nouveau schéma de base.** Aucune table, colonne ni
  migration.
