# Étape 7.5 — Verrouillage : validation

La branche `feat/app-lock` peut être fusionnée dans `main` quand **toutes**
les cases ci-dessous sont cochées.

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

- [x] Formatage conforme, analyse sans aucun problème.
- [x] Tous les tests passent, y compris les existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Réglage et état (tests)

- [x] Désactivé par défaut ; `app_lock_enabled` lu au démarrage.
- [x] Le réglage n'apparaît pas dans le snapshot de sauvegarde.
- [x] Verrouillé au lancement si activé ; non verrouillé sinon.
- [x] Retour avant 60 s : pas de verrou ; après 60 s : verrou.
- [x] Authentification en cours non comptée comme une sortie.
- [x] Activer / désactiver exigent une authentification réussie ; refus si
      appareil non sécurisé.

## 3. Interface (tests de widgets)

- [x] Écran de verrou au-dessus de l'app ; contenu non construit tant que
      verrouillé.
- [x] Invite automatique, bouton « Déverrouiller », annulation gérée.
- [x] Interrupteur dans Réglages et messages d'erreur.
- [x] Textes FR et EN.

## 4. Essai réel sur le Pixel

- [ ] Activation : invite biométrique ou code ; interrupteur actif.
- [ ] Retour avant 1 minute : pas de verrou ; après 1 minute : verrou.
- [ ] Redémarrage de l'app : verrou à l'ouverture, aucun flash du contenu.
- [ ] Invite annulée : l'écran reste, « Déverrouiller » la relance.
- [ ] Applications récentes : aperçu masqué ; pas de capture d'écran.
- [ ] Désactivation (avec authentification) : plus de verrou ni de
      masquage.

## 5. Confidentialité et périmètre

- [x] Aucune donnée journalisée ou envoyée ; aucune table ni migration ;
      seule permission ajoutée : `USE_BIOMETRIC`.
- [x] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 6. Finalisation

- [x] `specs/roadmap.md` : 7.5 cochée avec le lien vers `2026-12-14-app-lock`.
- [ ] Pull request ouverte, CI verte.
