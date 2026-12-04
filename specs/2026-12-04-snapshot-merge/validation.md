# Étape 6.5 — Fusion : validation

La branche `feat/merge-sync` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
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
- [x] La CI GitHub Actions est verte sur la branche.

## 2. Règles de conflit (tests)

- [x] Ligne présente d'un seul côté : reprise telle quelle, pour chacune des
      cinq tables.
- [x] Même `id` des deux côtés : la ligne la plus récente (`updatedAt`) est
      gardée en entier.
- [x] `updatedAt` égal : le `deviceId` le plus grand gagne ; égalité totale :
      version locale.
- [x] Un tombstone plus récent gagne sur une modification ; une modification
      plus récente gagne sur un tombstone.
- [x] Deux appareils qui ajoutent des données différentes : union complète.
- [x] Catégories par défaut présentes des deux côtés : une seule ligne.

## 3. Propriétés et cohérence (tests)

- [x] Commutativité : fusionner (a, b) ou (b, a) donne les mêmes lignes.
- [x] Idempotence et associativité sur trois appareils.
- [x] Les snapshots passés en entrée ne sont pas modifiés.
- [x] Le résultat valide passe `validate()` ; un résultat incohérent lève
      une `SnapshotException` sans contenu de ligne.
- [x] Aucune cascade : supprimer une personne ne supprime pas ses dettes.

## 4. Périmètre et confidentialité

- [x] Aucun branchement dans l'application (écrans, services, providers),
      aucune table ni migration, aucun texte ARB.
- [x] Aucun contenu de snapshot journalisé ni dans un message d'erreur.
- [x] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 5. Finalisation

- [x] `specs/roadmap.md` : 6.5 cochée avec le lien vers
      `2026-12-04-snapshot-merge`.
- [x] Pull request ouverte, CI verte.
