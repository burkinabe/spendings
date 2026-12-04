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

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Règles de conflit (tests)

- [ ] Ligne présente d'un seul côté : reprise telle quelle, pour chacune des
      cinq tables.
- [ ] Même `id` des deux côtés : la ligne la plus récente (`updatedAt`) est
      gardée en entier.
- [ ] `updatedAt` égal : le `deviceId` le plus grand gagne ; égalité totale :
      version locale.
- [ ] Un tombstone plus récent gagne sur une modification ; une modification
      plus récente gagne sur un tombstone.
- [ ] Deux appareils qui ajoutent des données différentes : union complète.
- [ ] Catégories par défaut présentes des deux côtés : une seule ligne.

## 3. Propriétés et cohérence (tests)

- [ ] Commutativité : fusionner (a, b) ou (b, a) donne les mêmes lignes.
- [ ] Idempotence et associativité sur trois appareils.
- [ ] Les snapshots passés en entrée ne sont pas modifiés.
- [ ] Le résultat valide passe `validate()` ; un résultat incohérent lève
      une `SnapshotException` sans contenu de ligne.
- [ ] Aucune cascade : supprimer une personne ne supprime pas ses dettes.

## 4. Périmètre et confidentialité

- [ ] Aucun branchement dans l'application (écrans, services, providers),
      aucune table ni migration, aucun texte ARB.
- [ ] Aucun contenu de snapshot journalisé ni dans un message d'erreur.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 5. Finalisation

- [ ] `specs/roadmap.md` : 6.5 cochée avec le lien vers
      `2026-12-04-snapshot-merge`.
- [ ] Pull request ouverte, CI verte.
