# Étape 6.3 — Sauvegarde manuelle : validation

La branche `feat/manual-backup` peut être fusionnée dans `main` quand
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

- [x] Formatage conforme, analyse sans aucun problème.
- [x] Tous les tests passent, y compris les 954 existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Comportement (tests)

- [x] Première sauvegarde : le fichier `spendings-snapshot.json` est créé
      dans `appDataFolder` avec le snapshot ; la révision et la date sont
      mémorisées.
- [x] Sauvegarde suivante : mise à jour avec `expectedRevision`.
- [x] Fichier distant d'une autre révision, ou jamais sauvegardé depuis cet
      appareil alors qu'un fichier existe : confirmation demandée, rien
      n'est écrit avant l'accord ; refus = rien n'est envoyé ni mémorisé.
- [x] `modifiedElsewhere` en cours d'envoi : retour à la confirmation.
- [x] Autre compte connecté : traité comme « jamais sauvegardé ».
- [x] Consentement ouvert seulement au tap ; refus = « accès refusé » et
      rien d'envoyé ; accordé = un seul nouvel essai puis succès.
- [x] Hors-ligne, quota, accès refusé, autre erreur : message dédié, rien
      de mémorisé, aucun texte brut d'erreur.
- [x] Tuile absente sans compte connecté ; double tap ignoré pendant
      l'envoi ; textes FR et EN.

## 3. Essai réel sur le Pixel

- [x] Compte connecté, tap sur « Sauvegarder maintenant » : l'écran de
      consentement Drive s'ouvre **seulement à ce moment**, la sauvegarde
      réussit et la date s'affiche.
- [x] Second tap : réussit sans nouveau consentement, la date change.
- [x] Le test d'intégration manuel confirme l'écrasement protégé
      (« modifié ailleurs » puis confirmation) et nettoie le fichier.
- [x] En mode avion : message « hors-ligne », aucun plantage.
- [x] Sans compte connecté, la tuile n'apparaît pas et rien ne s'ouvre.

## 4. Confidentialité et périmètre

- [x] Aucun jeton, e-mail ni contenu du snapshot journalisé ni affiché ;
      aucune table ni migration.
- [x] Aucune fenêtre d'autorisation sans geste explicite ; aucun nouveau
      lecteur de `googleAccountProvider` ni de `driveClientProvider` hors
      des dossiers autorisés.
- [x] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.
- [x] `docs/google-cloud-setup.md` est à jour.

## 5. Finalisation

- [x] `specs/roadmap.md` : 6.3 cochée avec le lien vers
      `2026-12-03-manual-backup`.
- [ ] Pull request ouverte, CI verte.
