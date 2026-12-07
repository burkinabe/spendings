# Étape 6.9 — Purge des tombstones : validation

La branche `feat/tombstone-purge` peut être fusionnée dans `main` quand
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

## 2. Fonction de purge (tests)

- [ ] Seuil : un tombstone de 91 jours est purgé, de 90 jours et moins non.
- [ ] Une ligne active n'est jamais purgée ; une date de suppression future
      n'est jamais périmée.
- [ ] Chaque table est purgée selon la même règle.
- [ ] Références : remboursement, dette et personne ne sont purgés que si plus
      aucune ligne conservée ne les référence ; transaction et catégorie de
      même.
- [ ] Une catégorie par défaut supprimée n'est jamais purgée ; une catégorie
      de l'utilisateur l'est.
- [ ] Le résultat passe `validate()` ; la fonction est idempotente et ne
      modifie pas ses entrées.

## 3. Intégration dans la synchro (tests)

- [ ] Après une synchro, les tombstones périmés sont absents du fichier Drive
      et de la base locale.
- [ ] Une ligne périmée présente seulement en local est aussi purgée du
      fichier ; une ligne périmée venue seulement du fichier n'est pas
      réintroduite en local.
- [ ] Deux appareils convergent vers le même contenu purgé.
- [ ] Aucune nouvelle synchro automatique n'est déclenchée par la purge.
- [ ] Échec d'envoi : rien n'est purgé en local, état mémorisé inchangé.
- [ ] La restauration (6.4) n'est pas modifiée ; `sms_imports` et `app_meta`
      ne sont jamais touchés.

## 4. Essai réel

- [ ] Le test d'intégration manuel passe sur le vrai Drive et nettoie son
      fichier : anciens tombstones disparus, récents et lignes actives
      intacts.

## 5. Confidentialité et périmètre

- [ ] Aucun jeton, e-mail ni contenu de snapshot journalisé ou affiché ;
      aucune table, migration ni changement du format du snapshot ; aucun
      écran nouveau.
- [ ] La purge n'est appelée que depuis `lib/data/snapshot/` et
      `sync_service.dart`.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.
- [ ] `docs/google-cloud-setup.md` est à jour (purge, limite des 90 jours).

## 6. Finalisation

- [ ] `specs/roadmap.md` : 6.9 cochée avec le lien vers
      `2026-12-09-tombstone-purge`.
- [ ] Pull request ouverte, CI verte.
