# Étape 6.8 — État de synchro : validation

La branche `feat/sync-status` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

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

## 2. État du coordinateur (tests, temps simulé)

- [ ] État initial `synced` ; `syncing` pendant une synchro, automatique ou
      manuelle.
- [ ] Hors-ligne → `offline` ; retour du réseau et succès → `synced`.
- [ ] `retryLater`, quota, autre erreur → `retrying`, puis `synced` au
      succès.
- [ ] Accès refusé ou jeton refusé → `accessNeeded` ; fichier illisible ou
      plus récent → `fileProblem` ; la synchro manuelle réussie lève les deux.
- [ ] Désactivation ou déconnexion : plus d'état affiché.

## 3. Interface (tests de widgets)

- [ ] Synchro automatique inactive : tuile identique à 6.6.
- [ ] Chaque état affiche son texte, en français et en anglais.
- [ ] « Il y a X min / h » correct aux seuils et rafraîchi chaque minute ;
      minuteur arrêté quand la tuile disparaît.
- [ ] `accessNeeded` et `fileProblem` : bouton « Réessayer » (synchro
      manuelle) ; autres états : « Synchroniser ».
- [ ] Pastille sur l'onglet Réglages seulement pour `accessNeeded` et
      `fileProblem`, retirée dès le problème levé.
- [ ] Sans compte, rien n'est affiché ; aucune fenêtre sans geste.

## 4. Essai réel sur le Pixel

- [ ] « Synchronisé il y a … » avance avec le temps.
- [ ] Mode avion : « Hors-ligne » ; retour du réseau : « Synchronisé ».
- [ ] Accès révoqué dans le compte Google : « Accès à renouveler » et
      pastille ; « Réessayer » rouvre le consentement, l'état redevient
      « Synchronisé » et la pastille disparaît.

## 5. Confidentialité et périmètre

- [ ] Aucun jeton, e-mail, contenu de snapshot ni détail d'erreur affiché ou
      journalisé ; aucune table ni migration.
- [ ] Aucune fenêtre sans geste explicite ; aucun nouveau lecteur de
      `googleAccountProvider` ni de `driveClientProvider` hors des dossiers
      autorisés ; `HomeShell` ne lit aucun provider de synchro.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.
- [ ] `docs/google-cloud-setup.md` est à jour.

## 6. Finalisation

- [ ] `specs/roadmap.md` : 6.8 cochée avec le lien vers
      `2026-12-08-sync-status`.
- [ ] Pull request ouverte, CI verte.
