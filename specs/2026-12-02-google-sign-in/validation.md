# Étape 5.2 — Se connecter / se déconnecter : validation

La branche `feat/google-sign-in` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
```

```powershell
dart run build_runner build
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
- [x] Tous les tests passent, y compris les 809 existants.
- [x] Les tests du service couvrent connexion, annulation, erreurs
      traduites, déconnexion et reconnexion silencieuse.
- [x] Les tests de widget couvrent chaque état de la tuile, en français et
      en anglais, à 360 dp.
- [x] L'APK debug se construit.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Essai réel sur le Pixel

Avec le build debug installé (`com.veemit.spendings`) et un compte listé
comme utilisateur de test :

- [x] Réglages → « Se connecter » ouvre le sélecteur de compte Google et
      se termine sans `DEVELOPER_ERROR`.
- [x] Après connexion, la tuile affiche avatar, nom et e-mail du compte.
- [x] Fermer puis rouvrir l'app : le compte reste affiché
      (reconnexion silencieuse), sans fenêtre.
- [x] Mode avion au démarrage : pas d'erreur bloquante, état « non
      connecté » ; le réseau revenu, la reconnexion se fait.
- [x] Annuler le sélecteur de compte : aucun message d'erreur.
- [x] « Se déconnecter » demande confirmation, puis la tuile revient à
      « Se connecter ». Transactions, dettes et réglages sont intacts.
- [x] Un compte non listé comme utilisateur de test affiche un message
      compréhensible, pas de plantage.

## 3. Confidentialité et périmètre

- [x] Aucun e-mail, nom ni jeton n'est écrit dans la base ni dans
      `app_meta`.
- [x] Aucun appel à l'API Drive et aucun scope `drive.appdata` demandé
      (réservés à l'étape 6).
- [x] `git grep -iE "client_secret|private_key"` ne renvoie rien.
- [x] Les fonctions hors connexion (dépenses, dettes, SMS) fonctionnent
      sans compte.
- [ ] iOS : configuration en place mais non testée, mentionnée dans la
      description de la PR.

## 4. Finalisation

- [x] `docs/google-cloud-setup.md` à jour.
- [x] `specs/roadmap.md` : 5.2 cochée avec le lien vers
      `2026-12-02-google-sign-in`.
- [ ] Pull request ouverte, CI verte.
