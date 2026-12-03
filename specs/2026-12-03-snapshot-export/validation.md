# Étape 6.2 — Export snapshot : validation

La branche `feat/snapshot-export` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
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
- [x] Tous les tests passent, y compris les 915 existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Contenu et format

- [x] Le snapshot contient les cinq tables synchronisées, tombstones
      comprises, et ni `sms_imports` ni `app_meta`.
- [x] Aller-retour : `fromBytes(toBytes(s))` redonne un snapshot égal.
- [x] Même base et même `exportedAt` donnent les mêmes octets ; l'ordre
      des lignes ne dépend pas de l'ordre d'insertion.
- [x] Dates en UTC ISO-8601, jours civils `YYYY-MM-DD`, montants entiers.
- [x] `schemaVersion` plus récent, absent ou invalide, octets non JSON,
      champ manquant ou mal typé : `SnapshotException` typée, sans texte
      du contenu.
- [x] Les champs inconnus d'une version connue sont ignorés.
- [x] Base vide : snapshot valide avec des listes vides.

## 3. Confidentialité et périmètre

- [x] Aucun écran, texte, table, colonne ni migration ajouté.
- [x] Aucun appel à Drive ; le snapshot n'est ni journalisé ni affiché.
- [x] Les parcours sans compte restent verts ; aucun nouveau lecteur de
      `googleAccountProvider` hors `lib/features/account/`.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 4. Finalisation

- [x] `specs/roadmap.md` : 6.2 cochée avec le lien vers
      `2026-12-03-snapshot-export`.
- [ ] Pull request ouverte, CI verte.
