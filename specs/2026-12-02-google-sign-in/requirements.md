# Étape 5.2 — Se connecter / se déconnecter : exigences

Branche : `feat/google-sign-in` · Roadmap : étape 5.2 · Date : 2026-12-02

## Contexte

5.1 a livré le projet Google Cloud (`spendings-516512`) : API Drive
activée, écran de consentement en mode Test, clients OAuth Android debug,
iOS et Web, `GIDClientID` et schéma d'URL dans `Info.plist`. Aucune
dépendance Google n'est encore dans l'app.

5.2 ajoute la **connexion Google** dans les Réglages. Elle prépare la
sauvegarde et la synchronisation Drive (étape 6) mais n'appelle pas Drive.
Mission : les données restent à l'utilisateur ; l'app reste pleinement
utilisable hors-ligne et sans compte (formalisé en 5.3).

## Périmètre

### Inclus

1. Dépendance **`google_sign_in`** (tech-stack) et configuration des
   identifiants : client Web comme identifiant serveur si le plugin
   l'exige sur Android, client iOS via `Info.plist` (D1).
2. **Service de compte** (`GoogleAccountService`) derrière une interface :
   connexion interactive, reconnexion silencieuse, déconnexion, compte
   courant ; faux service pour les tests (D2).
3. **Tuile « Compte Google » dans les Réglages** : non connecté → bouton
   « Se connecter » ; connecté → avatar, nom, e-mail et « Se déconnecter »
   (D3).
4. **Reconnexion silencieuse** au démarrage de l'app, sans fenêtre (D4).
5. **Déconnexion** avec confirmation ; elle ne supprime aucune donnée
   locale (D5).
6. **Erreurs claires** : annulation (silencieuse), pas de réseau, échec de
   configuration (`DEVELOPER_ERROR`), autre erreur (D6).
7. Textes FR/EN, accessibilité, affichage à 360 dp.

### Exclus

- Demande du scope `drive.appdata` et tout appel à l'API Drive → 6.1.
- Mode sans compte explicite, invitation à se connecter → 5.3.
- Stockage du compte dans la base ou `app_meta` (D4).
- Écran de consentement en production → 8.3.

## Décisions

- **D1. Identifiants** : le client **Web**
  (`787632474275-1jvaplpvme5npvjv05tdd0vhfifosi1g.apps.googleusercontent.com`)
  est passé comme identifiant serveur ; le client iOS vient d'`Info.plist`.
  Ce sont des identifiants publics, pas des secrets ; ils sont lus depuis
  une constante unique (`lib/core/google/google_config.dart`).
- **D2. Interface + faux** : toute l'UI parle à `GoogleAccountService` ;
  aucun test n'appelle le plugin. Le plugin est isolé dans une seule
  implémentation.
- **D3. Emplacement** : première section des Réglages, avant la devise.
  Hors Web/desktop : tuile masquée si la plateforme n'est ni Android ni
  iOS.
- **D4. Session en mémoire du plugin, e-mail non stocké.** Au démarrage on
  tente la reconnexion silencieuse ; l'app n'enregistre ni e-mail, ni nom,
  ni jeton. Hors-ligne au démarrage : état « non connecté » affiché sans
  erreur, la reconnexion est retentée au retour au premier plan.
- **D5. Déconnexion** : appelle la déconnexion du plugin ; données locales,
  réglages et transactions intacts. Ne révoque pas l'accès côté Google
  (`disconnect` hors périmètre).
- **D6. Erreurs** : annulation par l'utilisateur → rien ; réseau → message
  « Connexion impossible : vérifiez votre réseau » ; `DEVELOPER_ERROR` /
  configuration → message technique court renvoyant au guide ; autre →
  message générique. Aucun texte d'erreur brut du plugin affiché.
- **D7. iOS inclus mais non testé** : la configuration est faite, aucun
  essai sans Mac ; la validation iOS est reportée et signalée dans la PR.
- **D8. Mode Test** : les jetons expirent après 7 jours ; une
  reconnexion silencieuse échouée affiche simplement « non connecté ».

## Contexte technique

- Réglages : `lib/features/settings/presentation/settings_screen.dart`.
- Riverpod pour l'état (`FutureProvider` / `StreamProvider`), comme
  `mobile_money_sms_providers.dart`.
- Modèle de service testable : voir `SmsPermissionService` et son faux.
- Guide : `docs/google-cloud-setup.md` (identifiants, pièges).

## Risques

- `google_sign_in` a changé d'API entre versions majeures (authentification
  vs autorisation, `serverClientId`) : choisir la version à jour et
  vérifier la doc avant d'écrire le service.
- `DEVELOPER_ERROR` si package ou SHA-1 ne correspondent pas.
- Compte non listé comme utilisateur de test → accès bloqué.
- Dépendance native : le build Android et la CI doivent rester verts.
