# Étape 6.4 — Restauration : validation

La branche `feat/restore-backup` peut être fusionnée dans `main` quand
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
- [ ] Tous les tests passent, y compris les 984 existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Contrôle et application (tests)

- [ ] Un snapshot valide est appliqué : les cinq tables contiennent
      exactement ses lignes, tombstones comprises.
- [ ] Chaque défaut (version, doublon d'identifiant, référence cassée,
      montant ou devise invalide) est refusé **avant** toute écriture.
- [ ] Une erreur en cours d'écriture annule tout : la base est inchangée.
- [ ] `sms_imports` et `app_meta` ne sont jamais modifiés.
- [ ] Une catégorie par défaut supprimée n'est pas recréée ; une catégorie
      par défaut absente du snapshot est semée.
- [ ] Appareil avec données utilisateur : confirmation demandée, refus =
      rien de changé ; appareil vide : pas de confirmation.
- [ ] Après restauration, la prochaine sauvegarde se fait sans
      confirmation.
- [ ] Aucune sauvegarde, fichier illisible, version trop récente, hors-ligne,
      quota, accès refusé : message dédié, base inchangée.
- [ ] Consentement ouvert seulement au tap ; la vérification silencieuse de
      l'invitation n'ouvre jamais de fenêtre et reste muette en cas
      d'erreur.
- [ ] Bouton et invitation absents sans compte connecté ; textes FR et EN.

## 3. Essai réel sur le Pixel

- [ ] Le test d'intégration manuel (sauvegarde → base vide → restauration)
      passe sur le vrai Drive et nettoie son fichier.
- [ ] Application sauvegardée, données effacées, reconnexion : l'invitation
      apparaît (ou le bouton, si le jeton n'est pas déjà accordé).
- [ ] La restauration rend exactement les données d'avant (transactions,
      dettes, remboursements, personnes, catégories).
- [ ] Une sauvegarde juste après la restauration réussit sans
      confirmation.
- [ ] En mode avion : message « hors-ligne », données inchangées.

## 4. Confidentialité et périmètre

- [ ] Aucun jeton, e-mail ni contenu du snapshot journalisé ni affiché ;
      aucune table ni migration.
- [ ] Aucune fenêtre sans geste explicite ; aucun nouveau lecteur de
      `googleAccountProvider` ni de `driveClientProvider` hors des
      dossiers autorisés.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.
- [ ] `docs/google-cloud-setup.md` est à jour.

## 5. Finalisation

- [ ] `specs/roadmap.md` : 6.4 cochée avec le lien vers
      `2026-12-04-restore-backup`.
- [ ] Pull request ouverte, CI verte.
