# Étape 6.5 — Fusion : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Fusion d'une table

1.1. ✅ Fonction générique `mergeRows` : union par `id`, choix de la ligne
     gagnante (`updatedAt`, puis `deviceId`, puis locale) (D2, D3).
1.2. ✅ Tests : ligne d'un seul côté, identique des deux côtés, plus récente
     locale / distante, égalité d'`updatedAt` départagée par `deviceId`,
     égalité totale, tombstone plus récent, modification plus récente qu'un
     tombstone.

## 2. Fusion du snapshot

2.1. ✅ `mergeSnapshots(local, remote)` : les cinq tables, métadonnées du
     local, résultat contrôlé par `validate()` (D1, D4, D5).
2.2. ✅ Tests : snapshots vides, un côté vide, deux appareils qui ajoutent des
     données différentes, modification concurrente, suppression
     concurrente, suppression d'un côté et modification de l'autre,
     catégorie par défaut sur les deux appareils, références croisées
     entre tables (dette ajoutée d'un côté pour une personne de l'autre).
2.3. ✅ Propriétés : commutativité (même résultat en inversant les rôles, aux
     métadonnées près), idempotence (`merge(a, a) == a`, `merge(m, b) == m`),
     associativité sur trois appareils, entrées non modifiées.
2.4. ✅ Incohérence : résultat invalide (référence cassée) → `SnapshotException`
     sans fuite de contenu.

## 3. Finalisation

3.1. ✅ Garde-fou : aucun fichier hors `lib/data/snapshot/` ne définit une autre
     fusion ; aucune importation de Drive ou de compte dans le fichier.
3.2. ✅ Cocher 6.5 dans `specs/roadmap.md` avec le lien vers ce dossier ;
     mettre à jour `specs/tech-stack.md` si la règle d'égalité y manque.
3.3. Dérouler `validation.md`, pousser la branche, ouvrir la pull request.
