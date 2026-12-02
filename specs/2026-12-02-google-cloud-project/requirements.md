# Étape 5.1 — Projet Google Cloud : exigences

Branche : `feat/google-cloud-project` · Roadmap : étape 5.1 · Date : 2026-12-02

## Contexte

L'étape 4 est terminée : l'app est complète en local. L'étape 5 ajoute la
connexion Google, puis l'étape 6 la sauvegarde et la synchronisation dans
le Drive de l'utilisateur. Rien de cela ne peut démarrer sans un projet
Google Cloud correctement configuré : API Drive, écran de consentement,
clients OAuth liés à l'identité de l'app (package Android + empreintes
SHA-1, bundle iOS).

Le tech-stack fixe le cadre : **un seul scope, `drive.appdata`** (évite
l'audit des scopes restreints), pas de backend, client OAuth Android
(SHA-1) et iOS (`REVERSED_CLIENT_ID` dans `Info.plist`).

5.1 est une étape de **configuration** : l'essentiel se fait à la main dans
la console Google Cloud. Le dépôt n'en garde que la procédure
reproductible, les identifiants non secrets et les garde-fous.

## Périmètre

### Inclus

1. **Guide pas à pas** `docs/google-cloud-setup.md` : création du projet,
   activation de l'API Drive, écran de consentement, clients OAuth,
   récupération des SHA-1, utilisateurs de test.
2. **Projet unique**, écran de consentement en mode « Test », avec les
   comptes de test nécessaires (D1, D3).
3. **Clients OAuth** : Android debug, Android release, iOS, et un client
   Web servant d'identifiant serveur si le plugin l'exige (D2).
4. **Scope unique** `https://www.googleapis.com/auth/drive.appdata`,
   déclaré dans l'écran de consentement (D4).
5. **Config côté dépôt** : `GIDClientID` et schéma d'URL
   `REVERSED_CLIENT_ID` dans `ios/Runner/Info.plist` ; identifiants non
   secrets consignés dans `docs/google-cloud-setup.md` ; règles
   `.gitignore` pour les fichiers sensibles (D5).
6. **Commandes de contrôle** des empreintes : obtenir le SHA-1 debug et
   release, documentées dans le guide.
7. **Renommage du package Android et du bundle iOS** de
   `com.spendings.spendings` en `com.veemit.spendings` (D6), avant la
   création des clients OAuth.
8. Mise à jour de la roadmap.

### Exclus

- Dépendance `google_sign_in`, écran Réglages, bouton de connexion → 5.2.
- Mode sans compte → 5.3.
- Appels à l'API Drive, snapshot → étape 6.
- Vérification Google de l'écran de consentement, passage en
  « Production », politique de confidentialité publique → 8.1 / 8.3.


## Décisions

- **D1. Un seul projet Google Cloud**, sans séparation dev/prod. Les
  environnements se distinguent par les clients OAuth (debug / release).
  Simple avant d'être complet ; on pourra scinder avant 8.3 si besoin.
- **D2. Clients OAuth** : Android × 2 (`com.veemit.spendings` avec le
  SHA-1 debug, puis celui de release / Play App Signing), iOS
  (`com.veemit.spendings`), Web (identifiant serveur). Le besoin exact
  du client Web dépend de la version de `google_sign_in` retenue en 5.2 :
  le créer maintenant coûte une minute et évite de revenir à la console.
- **D3. Écran de consentement en mode « Test »** jusqu'en 8.3, limité aux
  utilisateurs de test listés (100 au plus). Conséquence connue : les
  jetons de test expirent après 7 jours ; à noter dans le guide pour ne
  pas la prendre pour un bug en 5.2 / 6.x.
- **D4. Scope unique `drive.appdata`**, en plus des scopes de base non
  sensibles (`openid`, `email`, `profile`). Tout autre scope est refusé en
  revue.
- **D5. Aucun secret au dépôt.** Les identifiants client OAuth (Android,
  iOS, Web) ne sont pas des secrets et peuvent être documentés. Sont
  interdits : secret client, clés de compte de service, keystores
  (déjà ignorés).
- **D6. Package et bundle ID : `com.veemit.spendings`** (remplace
  `com.spendings.spendings`). Le renommage se fait **dans cette étape,
  avant** la création des clients OAuth, car les clients sont liés à
  l'identifiant : Android (`applicationId`, `namespace`, arborescence
  Kotlin `com/veemit/spendings`, déclarations de package et imports,
  manifeste) et iOS (`PRODUCT_BUNDLE_IDENTIFIER`, y compris
  `RunnerTests`). Les noms de canaux natifs ne doivent pas changer de
  comportement ; les données de l'app installée sous l'ancien identifiant
  ne sont pas migrées (app non publiée : désinstaller l'ancienne).
- **D7. Empreintes** : le SHA-1 de release est celui de la clé de
  **signature Play App Signing** (à ajouter quand l'app est créée dans la
  Play Console, 8.5), en plus de la clé d'envoi ; le guide le précise.

## Contexte technique

- `android/app/build.gradle.kts` : `applicationId` / `namespace` =
  `com.spendings.spendings` aujourd'hui, `com.veemit.spendings` après le
  groupe 1, minSdk 23 (tech-stack).
- iOS : `PRODUCT_BUNDLE_IDENTIFIER = com.spendings.spendings` aujourd'hui, `com.veemit.spendings` après le groupe 1, iOS 13+.
- Pas encore de dépendance Google dans `pubspec.yaml`.
- CI actuelle : analyse, tests, build Android — doit rester inchangée et
  verte.

## Risques

- Empreinte SHA-1 erronée → `DEVELOPER_ERROR` en 5.2 : le guide inclut la
  commande de vérification et la correspondance debug / release.
- Oublier d'ajouter les comptes de test → connexion refusée en 5.2.
- Fuite d'un secret par erreur : contrôle explicite dans `validation.md`.
