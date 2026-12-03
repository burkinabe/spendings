# Étape 6.3 — Sauvegarde manuelle : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Service de sauvegarde

1.1. ✅ Mémoire locale `BackupState` dans `app_meta` : compte, version Drive,
     date ; lecture/écriture/effacement, sans migration (D3).
1.2. ✅ `BackupOutcome` (réussi, confirmation requise) ; les échecs Drive
     restent des `DriveException`. « Accès refusé » s'ajoute au groupe 2 ;
     « non connecté » = pas de service (provider `null`).
1.3. ✅ `BackupService.backup({confirmOverwrite})` : export, recherche du
     fichier, création / mise à jour avec verrou, mémorisation (D1, D2).
1.4. ✅ Tests avec `FakeDriveClient` et base en mémoire : première sauvegarde,
     deuxième, fichier distant plus récent, jamais sauvegardé avec fichier
     existant, `modifiedElsewhere` en cours d'envoi, autre compte, erreurs
     Drive, rien n'est mémorisé en cas d'échec.

## 2. Autorisation et provider

2.1. ✅ Consentement au geste : « non autorisé » → `requestAccess()` → un seul
     nouvel essai ; refus = accès refusé, rien envoyé (D4).
2.2. ✅ `backupServiceProvider` (`null` sans compte connecté) dans
     `lib/features/account/`.
2.3. ✅ Tests : refus du consentement, consentement accordé puis succès,
     aucune fenêtre sans appel explicite, `null` sans compte.
2.4. ✅ Garde-fou : aucun nouveau lecteur de `googleAccountProvider` ni de
     `driveClientProvider` hors des dossiers autorisés.

## 3. Tuile dans Réglages

3.1. ✅ Textes FR/EN (ARB) : titre, sous-titres, bouton, confirmation,
     messages de réussite et d'erreur ; `flutter gen-l10n`.
3.2. ✅ `BackupTile` : états (jamais / date), bouton, indicateur, désactivé
     pendant l'envoi, dialogue de confirmation d'écrasement (D5).
3.3. ✅ Insérer la tuile sous `GoogleAccountTile` ; absente sans compte.
3.4. ✅ Tests de widgets : absente sans compte, bouton → succès et date,
     confirmation acceptée / refusée, chaque message d'erreur, double tap
     ignoré ; l'app sans compte reste silencieuse.

## 4. Essai réel et finalisation

4.1. ✅ `integration_test/backup_real_test.dart` (manuel, hors CI) : cas
     « modifié ailleurs » et confirmation, nettoyage du fichier (D7).
4.2. ✅ Compléter `docs/google-cloud-setup.md` (sauvegarde manuelle,
     consentement au tap).
4.3. ✅ Cocher 6.3 dans `specs/roadmap.md` avec le lien vers ce dossier.
4.4. Essai sur le Pixel, dérouler `validation.md`, pousser la branche,
     ouvrir la pull request.
