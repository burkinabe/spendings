# Étape 6.1 — Client Drive : validation

La branche `feat/drive-client` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
```

```powershell
dart run build_runner build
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
- [x] Tous les tests passent, y compris les 864 existants.
- [x] Les tests du client couvrent : recherche, lecture, création,
      mise à jour, suppression, `expectedVersion` correct et périmé, et
      chaque erreur typée (401, 403, 404, 5xx, réseau).
- [x] Les requêtes visent toujours `appDataFolder` et le seul scope
      `drive.appdata` est demandé.
- [x] Sans compte connecté, `driveClientProvider` vaut `null` et aucune
      requête n'est émise ; les parcours sans compte de 5.3 restent verts.
- [x] L'APK debug se construit.
- [ ] La CI GitHub Actions est verte sur la branche (le test d'intégration
      réel n'y est pas lancé).

## 2. Essai réel sur le Pixel

Avec le build debug installé, un compte listé comme utilisateur de test et
`flutter test integration_test/drive_client_real_test.dart -d <Pixel>` :

- [ ] L'écran de consentement Google demande **uniquement** l'accès à ses
      propres données dans Drive (`drive.appdata`) ; l'écran « application
      non vérifiée » éventuel est franchi sans erreur.
- [x] Création de `spendings-drive-test.json`, puis `findByName` le
      retrouve avec le bon nom, une taille et une version.
- [x] Lecture : les octets relus sont identiques à ceux envoyés.
- [x] Mise à jour : la version augmente et la relecture donne le nouveau
      contenu.
- [x] Mise à jour avec une `expectedVersion` périmée : « modifié
      ailleurs », le contenu distant est inchangé.
- [x] Suppression : le fichier n'est plus trouvé.
- [x] La valeur de `version` est bien présente et croissante (D2) ; sinon
      la spec est corrigée vers `modifiedTime` avant la fusion.
- [ ] Sans réseau (mode avion), une opération échoue en « hors-ligne », sans
      plantage.
- [x] Aucun fichier de test ne reste dans `appDataFolder` après l'essai.

## 3. Confidentialité et périmètre

- [ ] Aucun jeton, e-mail ni contenu de fichier n'est stocké, journalisé
      ni affiché.
- [x] Aucun écran, bouton ni texte nouveau pour l'utilisateur ; aucune
      table ni réglage ajouté.
- [ ] Aucune fenêtre d'autorisation ne s'ouvre sans geste explicite de
      l'utilisateur ; l'app sans compte et l'app connectée sans Drive
      restent silencieuses.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie rien.
- [x] Le tech-stack et `docs/google-cloud-setup.md` sont à jour (D3,
      scope demandé en 6.1).

## 4. Finalisation

- [x] `specs/roadmap.md` : 6.1 cochée avec le lien vers
      `2026-12-03-drive-client`.
- [ ] Pull request ouverte, CI verte.
