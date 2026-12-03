# Étape 6.1 — Client Drive : exigences

Branche : `feat/drive-client` · Roadmap : étape 6.1 · Date : 2026-12-03

## Contexte

L'étape 5 est terminée : l'app se connecte à Google (`google_sign_in` 7),
fonctionne sans compte (5.3) et n'a encore **jamais appelé Drive** ni
demandé le scope `drive.appdata`. L'étape 6 ajoute la sauvegarde et la
synchronisation. 6.1 pose sa brique de base : un **client Drive** qui sait
lister, lire, créer, mettre à jour et supprimer un fichier dans le dossier
caché `appDataFolder`. Le snapshot (6.2), le bouton (6.3), la fusion (6.5)
et la synchro (6.6) viendront dessus.

Cadre (tech-stack) : scope unique `drive.appdata`, aucun backend, fichier
distant `spendings-snapshot.json`, verrou optimiste sur la révision du
fichier. Règle de 5.3 : sans compte connecté, les fonctions Drive sont
inactives, jamais en erreur.

## Périmètre

### Inclus

1. **Interface `DriveClient`** (`lib/data/drive/`) : `findByName`,
   `read`, `create`, `update`, `delete`, sur des octets, dans
   `appDataFolder` uniquement (D1).
2. **Métadonnées d'un fichier** (`DriveFileInfo`) : identifiant, nom, date
   de modification, numéro de version Drive, taille (D2).
3. **Implémentation `googleapis`** (`drive/v3`) sur un client HTTP
   authentifié par jeton d'accès (D3).
4. **Autorisation à la demande** du scope `drive.appdata` : jamais à la
   connexion, jamais sans compte connecté, aucun jeton stocké (D4).
5. **Erreurs typées** sans texte brut : non autorisé, hors-ligne/réseau,
   fichier introuvable, modifié ailleurs, quota, autre (D5).
6. **Faux `FakeDriveClient`** en mémoire pour les tests des étapes
   suivantes (D6).
7. **`driveClientProvider`** : `null` sans compte connecté (D7).
8. **Essai réel** sur le Pixel via un test d'intégration jetable, lancé à
   la main, hors CI (D8).

### Exclus

- Snapshot, sérialisation de la base → 6.2.
- Bouton « Sauvegarder maintenant », tout écran ou texte utilisateur → 6.3.
- Restauration → 6.4 ; fusion → 6.5 ; boucle de nouvelle tentative du
  verrou optimiste, déclencheurs automatiques → 6.6 et 6.7.
- Fichier réel `spendings-snapshot.json` : l'essai utilise un fichier de
  test distinct.
- Révocation de l'accès (`disconnect`) côté Google.

## Décisions

- **D1. `appDataFolder` seulement.** Toutes les requêtes passent
  `spaces: appDataFolder` ; les créations ont `parents: [appDataFolder]`.
  Aucun accès aux autres fichiers Drive, aucun autre scope.
- **D2. Version de fichier.** Le verrou optimiste du tech-stack parle de
  `headRevisionId` / `modifiedTime`. Drive expose aussi `version`
  (entier croissant à chaque modification, toujours présent) : on lit
  `id, name, modifiedTime, version, size` et on compare **`version`**.
  À confirmer à l'essai réel ; sinon repli sur `modifiedTime`. `update`
  accepte `expectedVersion` : si la version distante a changé, il lève
  « modifié ailleurs » sans écrire. La vérification est faite avant
  l'envoi (Drive n'offre pas de condition atomique) : la boucle de reprise
  reste à écrire en 6.6.
- **D3. Dépendances.** `googleapis` (API `drive/v3`) et `googleapis_auth`
  (client HTTP authentifié par `AccessCredentials`), plus `http`. Le
  paquet `extension_google_sign_in_as_googleapis_auth` du tech-stack
  dépend de `google_sign_in` 6 et n'est **pas** utilisé : avec la
  version 7, le jeton vient de `authorizationClient`. À écrire dans le
  tech-stack à la fin de l'étape.
- **D4. Autorisation à la demande.** Le client reçoit un
  `DriveAccessTokenSource` (fonction qui renvoie un jeton d'accès).
  - Appel normal : jeton déjà autorisé (`authorizationForScopes`, sans
    fenêtre) ; sinon erreur « non autorisé », jamais de fenêtre surprise.
  - Action explicite de l'utilisateur (6.3) : `requestDriveAccess()`
    ouvre l'écran de consentement (`authorizeScopes`) ; refus = « non
    autorisé ».
  - Jeton jamais stocké ; en cas de 401, un seul nouvel essai avec un
    jeton rafraîchi, puis « non autorisé ».
  - Tire la leçon de 5.3 : aucune fenêtre ne s'ouvre sans geste de
    l'utilisateur.
- **D5. Erreurs typées** (`DriveException`, un type `DriveFailure`) :
  `notAuthorized`, `offline`, `notFound`, `modifiedElsewhere`, `quota`,
  `other`. Aucun texte brut de l'API ni identifiant n'est affiché ou
  journalisé.
- **D6. Faux.** `FakeDriveClient` simule le dossier en mémoire, les
  versions, l'erreur « modifié ailleurs », et peut échouer sur demande ;
  réutilisé par 6.2 à 6.9. L'implémentation réelle est testée avec un
  client HTTP simulé (`http/testing.dart`) : requêtes, paramètres,
  traduction des erreurs.
- **D7. Sans compte, rien.** `driveClientProvider` renvoie `null` quand
  aucun compte n'est connecté (règle de 5.3). Il vit dans
  `lib/features/account/` (seul endroit autorisé à lire le compte) ; le
  client lui-même (`lib/data/drive/`) ne connaît pas le compte.
- **D8. Essai réel.** `integration_test/drive_client_real_test.dart`,
  lancé à la main sur le Pixel avec un compte de test : autorisation,
  création de `spendings-drive-test.json`, lecture, mise à jour, détection
  de « modifié ailleurs », suppression. Hors CI (consentement
  interactif). Il prouve aussi la valeur de `version` (D2).

## Contexte technique

- `lib/features/account/` : service de compte, providers (5.2, 5.3).
- `lib/data/` : base Drift ; le client Drive s'y ajoute (`lib/data/drive/`).
- Guide : `docs/google-cloud-setup.md` (écran de consentement en mode
  Test, jetons de test de 7 jours).
- Règle 5.3 : aucun écran hors Réglages ne lit le compte ; le garde-fou
  reste vrai (le client Drive passe par `driveClientProvider`).

## Risques

- `google_sign_in` 7 sépare authentification et autorisation : vérifier à
  l'implémentation que `authorizeScopes` fonctionne avec le client Web
  comme identifiant serveur et affiche bien l'écran de consentement.
- Écran de consentement en mode Test : un scope sensible peut afficher
  « application non vérifiée » (attendu jusqu'en 8.3).
- Jeton d'accès de courte durée (environ 1 h) : d'où le nouvel essai sur
  401.
- Pas de condition atomique sur la mise à jour : deux appareils
  simultanés peuvent encore se croiser (traité en 6.6).
- Taille : un snapshot de quelques centaines de Ko suffit à un envoi
  simple ; l'envoi « resumable » n'est pas nécessaire en 6.1.
