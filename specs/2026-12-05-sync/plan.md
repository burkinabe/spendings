# Étape 6.6 — Synchro avec verrou optimiste : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Écriture locale fusionnée

1.1. ✅ `SnapshotRestorer.applyMerged(snapshot)` (ou équivalent) : dans une
     transaction, export de la base, `mergeSnapshots(local, snapshot)`,
     validation, remplacement des cinq tables, `seedDefaultCategories()` (D2).
1.2. ✅ Tests : base inchangée si le snapshot est inconsistant, saisie locale
     plus récente conservée, ligne distante plus récente appliquée,
     tombstones, `sms_imports` et `app_meta` intacts, rollback complet sur
     échec en cours d'écriture, équivalence avec `apply` sur base vide.

## 2. Service de synchro

2.1. ✅ `SyncOutcome` : `synced`, `retryLater`, `accessDenied`.
2.2. ✅ `SyncService.sync()` : cycle D1 (création, lecture, validation, fusion,
     envoi avec `expectedRevision`, trois essais sur `modifiedElsewhere`,
     écriture locale, mémorisation de `BackupState`).
2.3. ✅ Consentement au geste, un seul nouvel essai (D1).
2.4. ✅ Providers `syncServiceProvider` et `syncLastProvider` (`null` sans
     compte) ; garde-fou `no_account_journeys_test.dart` mis à jour. Le
     retrait de `BackupService` et de `backupServiceProvider` se fait au
     groupe 3, quand l'écran passe à la synchro (3.2).
2.5. ✅ Tests avec `FakeDriveClient` et base en mémoire : sans fichier, avec
     fichier, fusion de saisies différentes, modification concurrente
     (fichier changé pendant l'envoi, puis succès au 2e et 3e essai, puis
     `retryLater`), fichier illisible / trop récent / incohérent, hors-ligne,
     consentement refusé / accordé, saisie locale pendant la synchro,
     base et `BackupState` inchangés sur échec, aucune confirmation.

## 3. Interface

3.1. ✅ Textes FR/EN (ARB) : « Synchroniser », messages, suppression des textes
     de sauvegarde devenus inutiles ; `flutter gen-l10n`.
3.2. ✅ Retrait de `BackupService`, `backupServiceProvider`, `backupLastProvider`
     et de leurs tests (repris par `SyncService`). `BackupTile` : bouton « Synchroniser », indicateur, date de dernière
     synchro, snackbars ; « Restaurer » et l'invitation inchangés.
3.3. ✅ Tests de widgets : synchro réussie, chaque message, bouton désactivé en
     cours, absence sans compte, textes FR et EN.

## 4. Essai réel et finalisation

4.1. ✅ `integration_test/sync_real_test.dart` (manuel, hors CI) : deux appareils
     simulés sur `spendings-sync-test.json` (D6) ; retrait de
     `backup_real_test.dart`.
4.2. ✅ Mettre à jour `docs/google-cloud-setup.md` (synchro, essai réel).
4.3. ✅ Cocher 6.6 dans `specs/roadmap.md` avec le lien vers ce dossier ;
     `specs/tech-stack.md` si besoin.
4.4. ✅ Essai à la main sur le Pixel, dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
