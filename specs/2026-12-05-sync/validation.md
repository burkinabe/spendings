# Étape 6.6 — Synchro avec verrou optimiste : validation

La branche `feat/sync` peut être fusionnée dans `main` quand **toutes** les
cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
```

```powershell
flutter gen-l10n
```

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
```

```powershell
flutter analyze
```

```powershell
flutter test
```

```powershell
flutter build apk --debug
```

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Cycle de synchro (tests)

- [ ] Sans fichier distant : création, révision et date mémorisées.
- [ ] Avec fichier distant : lecture, fusion, envoi avec verrou, écriture
      locale ; les deux côtés finissent avec les mêmes données.
- [ ] Saisies différentes sur deux appareils : union complète après deux
      synchros.
- [ ] Modification ou suppression concurrente : la plus récente gagne, un
      tombstone ne ressuscite pas une ligne plus récente.
- [ ] Fichier modifié pendant l'envoi : nouvelle lecture, nouvelle fusion,
      réussite aux essais suivants ; après trois essais, `retryLater` sans
      rien changer en local.
- [ ] Une saisie faite pendant la synchro est conservée localement.
- [ ] Fichier illisible, incohérent ou d'une version trop récente, hors-ligne,
      quota, accès refusé : message dédié, base et `BackupState` inchangés.
- [ ] Aucune confirmation d'écrasement ; « Restaurer » et l'invitation de
      6.4 fonctionnent comme avant.
- [ ] Consentement ouvert seulement au tap, un seul nouvel essai ; refus =
      accès refusé.
- [ ] Bouton absent sans compte connecté ; textes FR et EN.

## 3. Essai réel

- [ ] Le test d'intégration manuel (deux appareils simulés) passe sur le vrai
      Drive et nettoie son fichier.
- [ ] Sur le Pixel : « Synchroniser » réussit, la date de dernière synchro
      s'affiche, les données sont inchangées.
- [ ] Une seconde synchro immédiate réussit sans changement.
- [ ] En mode avion : message « hors-ligne », données inchangées.

## 4. Confidentialité et périmètre

- [ ] Aucun jeton, e-mail ni contenu du snapshot journalisé ni affiché ;
      aucune table ni migration.
- [ ] Aucune fenêtre sans geste explicite ; aucun nouveau lecteur de
      `googleAccountProvider` ni de `driveClientProvider` hors des dossiers
      autorisés ; aucun déclencheur automatique.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.
- [ ] `docs/google-cloud-setup.md` est à jour.

## 5. Finalisation

- [ ] `specs/roadmap.md` : 6.6 cochée avec le lien vers `2026-12-05-sync`.
- [ ] Pull request ouverte, CI verte.
