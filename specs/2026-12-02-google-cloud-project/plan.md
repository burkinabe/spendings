# Étape 5.1 — Projet Google Cloud : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Le groupe 4 est **manuel**, dans la console Google Cloud (par
l'utilisateur) ; Claude prépare le guide et la configuration du dépôt.
Les groupes touchant au code se terminent par `dart format`,
`flutter analyze` et `flutter test` verts.

## 1. Renommage en `com.veemit.spendings`

1.1. ✅ Android : `applicationId` et `namespace` dans `build.gradle.kts`,
     déplacement de `kotlin/com/spendings/spendings` (et des tests) vers
     `com/veemit/spendings`, déclarations `package`, imports et
     références au manifeste (D6).
1.2. ✅ iOS : `PRODUCT_BUNDLE_IDENTIFIER` (Runner et RunnerTests) dans
     `project.pbxproj`.
1.3. `git grep com.spendings.spendings` ne renvoie plus rien hors
     historique des specs ; `flutter clean`, build debug et tests JVM
     (`gradlew testDebugUnitTest`) verts ; l'app s'installe sur le Pixel.

## 2. Guide de configuration

2.1. ✅ Rédiger `docs/google-cloud-setup.md` : prérequis, création du projet,
     activation de l'API Drive, écran de consentement (mode Test, scope
     `drive.appdata` seul), utilisateurs de test (D1, D3, D4).
2.2. ✅ Section clients OAuth : Android debug, Android release / Play App
     Signing, iOS, Web ; paramètres exacts à saisir (D2, D6, D7).
2.3. ✅ Section empreintes : commandes pour obtenir le SHA-1 debug et release
     (`keytool` / `gradlew signingReport`).
2.4. ✅ Section « Pièges connus » : `DEVELOPER_ERROR`, jetons de test de
     7 jours, compte de test manquant.

## 3. Configuration du dépôt

3.1. ✅ Tableau des identifiants (projet, numéro, client IDs non secrets) en
     fin de guide, à remplir au groupe 4 (D5).
3.2. ✅ `.gitignore` : `google-services.json`, `GoogleService-Info.plist`,
     `client_secret*.json`, clés de compte de service (D5).
3.3. ✅ Préparer `ios/Runner/Info.plist` : `GIDClientID` et schéma d'URL
     `REVERSED_CLIENT_ID` (valeurs du groupe 4) ; l'app compile et
     démarre inchangée.

## 4. Console Google Cloud (manuel)

4.1. Créer le projet et activer l'API Google Drive.
4.2. Configurer l'écran de consentement (Externe, mode Test), scope
     `drive.appdata`, ajouter les comptes de test.
4.3. Récupérer les SHA-1 debug et release et créer les clients OAuth
     Android × 2, iOS et Web.
4.4. Reporter les identifiants non secrets dans le guide et dans
     `Info.plist` (3.1, 3.3).

## 5. Finalisation

5.1. Cocher l'étape 5.1 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
5.2. Dérouler `validation.md`, pousser la branche, ouvrir la pull request.
