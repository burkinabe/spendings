# Étape 6.5 — Fusion : exigences

Branche : `feat/merge-sync` · Roadmap : étape 6.5 · Date : 2026-12-04

## Contexte

6.2 produit un snapshot, 6.3 le téléverse, 6.4 le restaure en **remplaçant**
les données locales. La synchronisation (6.6) devra combiner les données
de deux appareils sans rien perdre. 6.5 livre la brique centrale : une
**fusion enregistrement par enregistrement** de deux snapshots
(*last-writer-wins* sur `updatedAt`, tombstones comprises), sans aucun
branchement dans l'application.

Règles reprises : le snapshot contient des données personnelles, jamais
journalisées ni affichées (6.2, D6) ; `sms_imports` et `app_meta` n'en font
pas partie et ne sont jamais touchés ; aucun nouvel appel à Drive ni
à `googleAccountProvider`.

## Périmètre

### Inclus

1. **`mergeSnapshots(local, remote)`** : fonction pure qui renvoie un
   `Snapshot` fusionné pour les cinq tables (D1, D2).
2. **Règle de conflit** par enregistrement, suppressions comprises (D2, D3).
3. **Contrôle du résultat** par `validate()` ; une incohérence lève une
   `SnapshotException` typée, sans cascade ni réparation (D4).
4. **Tests unitaires** de tous les cas de conflit (D5).

### Exclus

- Application du résultat à la base, téléchargement, téléversement,
  verrou optimiste → 6.6.
- Tout déclencheur (bouton, démarrage, réseau) → 6.6 et 6.7 ; le bouton
  « Restaurer » de 6.4 reste inchangé.
- Purge des tombstones → 6.9.
- Fusion au niveau des champs : un enregistrement est pris en entier.
- Interface, textes ARB, nouvelles tables ou migrations.

## Décisions

- **D1. Forme.** Fonction pure, synchrone, sans base ni réseau ni horloge :
  `Snapshot mergeSnapshots(Snapshot local, Snapshot remote)`. Elle ne
  modifie pas ses arguments. Placée dans `lib/data/snapshot/`.
- **D2. Union par `id`.** Pour chaque table, le résultat contient chaque
  `id` présent d'un côté ou de l'autre. Un `id` présent d'un seul côté est
  repris tel quel ; présent des deux côtés, la règle D3 choisit une ligne
  **entière** (pas de mélange de champs).
- **D3. Règle de conflit.** La ligne dont `updatedAt` est la plus récente
  gagne. Une suppression est une modification (`deletedAt` renseigné, avec
  son `updatedAt`) : une modification plus récente qu'un tombstone
  « ressuscite » la ligne, et inversement. À `updatedAt` égal, la ligne dont
  le `deviceId` est le plus grand (ordre alphabétique) gagne ; à égalité
  totale de `updatedAt` et `deviceId`, les lignes sont considérées
  identiques et on garde la locale. Le résultat est le même quel que soit
  l'appareil qui fusionne (commutativité), et fusionner deux fois donne le
  même résultat (idempotence).
- **D4. Cohérence.** Aucune cascade : supprimer une personne ne supprime pas
  ses dettes. Les lignes supprimées restent présentes (tombstones), donc les
  références (transaction → catégorie, dette → personne, remboursement →
  dette) restent résolues. Le résultat est contrôlé par `validate()` (6.4) ;
  un défaut lève `SnapshotException(invalid)` et rien n'est renvoyé. Le
  contrôle du **résultat** seul suffit : les deux entrées sont supposées
  déjà valides (le distant est validé à la lecture, 6.4).
- **D5. Métadonnées du résultat.** `exportedAt` et `deviceId` du résultat
  viennent du snapshot **local** (c'est l'appareil courant qui produit le
  fichier fusionné). Les lignes sont triées par `id` à l'export, donc
  l'ordre des listes du résultat est sans importance.
- **D6. Confidentialité.** Aucune donnée de ligne dans les messages
  d'erreur ni les journaux.
