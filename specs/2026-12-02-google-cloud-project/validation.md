# Étape 5.1 — Projet Google Cloud : validation

La branche `feat/google-cloud-project` peut être fusionnée dans `main`
quand **toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
```

```powershell
dart format --output=none --set-exit-if-changed lib test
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

- [x] Formatage conforme, analyse sans aucun problème.
- [x] Tous les tests existants passent, sans modification.
- [x] L'APK debug se construit ; l'app, réinstallée sous le nouvel identifiant, démarre sur le Pixel et la réception SMS fonctionne comme avant.
- [x] `gradlew testDebugUnitTest` vert après le déplacement des sources
      Kotlin.
- [x] `git grep com.spendings.spendings -- . ':!specs'` ne renvoie rien ;
      `applicationId`, `namespace` et `PRODUCT_BUNDLE_IDENTIFIER` valent
      `com.veemit.spendings`.
- [x] La CI GitHub Actions est verte sur la branche.

## 2. Console Google Cloud (vérification manuelle)

- [x] Un projet Google Cloud existe ; son identifiant et son numéro sont
      notés dans `docs/google-cloud-setup.md`.
- [x] **API Google Drive** : état « Activée » (API et services).
- [x] **Écran de consentement** : type Externe, mode « Test », nom de
      l'app et e-mail d'assistance renseignés.
- [x] **Scopes** : seul `.../auth/drive.appdata` est ajouté en plus des
      scopes de base (`openid`, `email`, `profile`).
- [x] **Utilisateurs de test** : le compte de développement et celui du
      Pixel sont listés.
- [x] **Clients OAuth** : Android debug et Android release
      (`com.veemit.spendings`, SHA-1 respectifs), iOS
      (`com.veemit.spendings`), Web — tous visibles dans
      « Identifiants ».
- [x] Le SHA-1 saisi pour le client debug correspond à celui renvoyé par
      `gradlew signingReport` sur cette machine.

## 3. Dépôt et secrets

- [x] `docs/google-cloud-setup.md` permet à une autre personne de
      refaire la configuration sans aide (relecture à froid).
- [x] `ios/Runner/Info.plist` contient `GIDClientID` et le schéma d'URL
      `REVERSED_CLIENT_ID` qui correspondent au client iOS.
- [x] `git grep -iE "client_secret|private_key|BEGIN .*PRIVATE"` ne
      renvoie rien ; `.gitignore` couvre `google-services.json`,
      `GoogleService-Info.plist` et `client_secret*.json`.
- [x] Aucune dépendance Google ajoutée à `pubspec.yaml` (réservé à 5.2).

## 4. Finalisation

- [x] `specs/roadmap.md` : 5.1 cochée avec le lien vers
      `2026-12-02-google-cloud-project`.
- [x] Pull request ouverte, CI verte, description rappelant que la
      connexion n'est pas encore testable (5.2).
