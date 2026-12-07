# Étape 6.9 — Purge des tombstones : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Fonction de purge

1.1. `purgeTombstones(Snapshot, {required DateTime now, Duration retention =
     90 jours})` (fonction pure, `lib/data/snapshot/`) : âge strict sur
     `deletedAt`, références conservées, catégories par défaut, résultat
     validé (D1, D2, D3).
1.2. Tests : seuil exact (89 j, 90 j, 91 j), ligne active jamais purgée,
     date future, chaque table, chaînes de références (remboursement → dette
     → personne), dette conservée par un remboursement récent, personne
     conservée par une dette vivante, catégorie par défaut conservée,
     catégorie utilisateur purgée, idempotence, listes d'entrée non
     modifiées, résultat valide.
1.3. Garde-fou de périmètre : la fonction n'est appelée que depuis
     `lib/data/snapshot/` et `sync_service.dart` (test de source).

## 2. Intégration dans la synchro

2.1. `SnapshotRestorer.applyMerged` : purge après la re-fusion, dans la même
     transaction ; `now` injecté.
2.2. `SyncService` : horloge injectée (`clockProvider`) ; purge du snapshot
     fusionné avant l'envoi, création comprise ; l'empreinte et l'état
     mémorisé portent sur le snapshot purgé (D4).
2.3. Tests : lignes périmées absentes du fichier et de la base après synchro,
     deux appareils qui convergent, une ligne périmée présente seulement en
     local est aussi purgée du fichier, aucune nouvelle synchro automatique
     après une purge (empreinte), échec d'envoi = rien de purgé en local,
     `apply` (restauration) inchangé, `sms_imports` et `app_meta` intacts.

## 3. Essai réel et finalisation

3.1. `integration_test/purge_real_test.dart` (manuel, hors CI) : deux
     appareils simulés sur un fichier dédié, tombstones anciens et récents.
3.2. Compléter `docs/google-cloud-setup.md` (purge, limite des 90 jours) et
     `specs/tech-stack.md` si besoin.
3.3. Cocher 6.9 dans `specs/roadmap.md` avec le lien vers ce dossier.
3.4. Essai à la main (D7), dérouler `validation.md`, pousser la branche,
     ouvrir la pull request.
