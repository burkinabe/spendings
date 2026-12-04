# Étape 6.4 — Restauration : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Contrôle et application d'un snapshot

1.1. ✅ `Snapshot.validate()` : identifiants uniques et de bonne longueur,
     références entre tables, montants, devises ; `SnapshotException`
     typée (D3).
1.2. ✅ `hasUserData()` sur la base : lignes utilisateur ou catégories non
     semées (D7).
1.3. ✅ `SnapshotRestorer.apply(snapshot)` : remplacement des cinq tables en
     une transaction, puis `seedDefaultCategories()` ; rien ne change en
     cas d'échec (D2, D3, D4).
1.4. ✅ Tests : snapshot valide, chaque défaut de cohérence, rollback complet
     sur échec en cours d'écriture, `sms_imports` et `app_meta` intacts,
     tombstones restaurées, catégorie par défaut supprimée non recréée,
     base vide et base utilisée.

## 2. Service de restauration

2.1. ✅ `RestoreOutcome` : restaurée, aucune sauvegarde, confirmation requise,
     accès refusé.
2.2. ✅ `RestoreService.restore({confirmOverwrite})` : recherche, lecture,
     `fromBytes`, `validate`, confirmation si données locales, application,
     mémorisation de la révision (D2, D4).
2.3. ✅ Consentement au geste, un seul nouvel essai (D5).
2.4. ✅ `RestoreService.restoreAvailable()` : vérification silencieuse, sans
     fenêtre, `false` sur toute erreur (D1).
2.5. ✅ Providers (`null` sans compte) ; garde-fou : aucun nouveau lecteur de
     `driveClientProvider` ni de ces providers hors des dossiers
     autorisés.
2.6. ✅ Tests avec `FakeDriveClient` et base en mémoire : sans fichier,
     fichier invalide, version trop récente, confirmation refusée et
     acceptée, révision mémorisée puis sauvegarde sans confirmation,
     consentement refusé / accordé, erreurs Drive, aucune fenêtre pour la
     vérification silencieuse.

## 3. Interface

3.1. ✅ Textes FR/EN (ARB) : bouton, invitation, confirmation, messages ;
     `flutter gen-l10n`.
3.2. ✅ Bouton « Restaurer depuis Drive » dans `BackupTile`, indicateur,
     confirmation d'écrasement, snackbars (D6).
3.3. ✅ Invitation quand l'appareil est vide et qu'un snapshot est trouvé
     silencieusement (D1).
3.4. ✅ Tests de widgets : bouton, invitation présente/absente, confirmation,
     chaque message, absence sans compte, tuile qui se met à jour.

## 4. Essai réel et finalisation

4.1. ✅ `integration_test/restore_real_test.dart` (manuel, hors CI) : cycle
     sauvegarde → base vide → restauration sur un fichier de test (D8).
4.2. ✅ Compléter `docs/google-cloud-setup.md` (restauration, invitation
     silencieuse).
4.3. ✅ Cocher 6.4 dans `specs/roadmap.md` avec le lien vers ce dossier.
4.4. ✅ Essai à la main sur le Pixel (effacement des données, reconnexion,
     restauration), dérouler `validation.md`, pousser la branche, ouvrir
     la pull request.
