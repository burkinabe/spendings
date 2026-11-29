# Étape 2.3 — Listes « Je dois » / « On me doit » : validation

La branche `feat/debt-lists` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

Sur une copie propre (fichiers suivis par git uniquement), comme en CI :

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

- [x] Formatage conforme, analyse sans aucun problème.
- [x] Tous les tests passent, y compris les 274 tests existants.
      → 285 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Reste** : sans remboursement, partiel, exact, trop-perçu ; devise
      différente refusée.
- [x] **Totaux** : par devise, jamais additionnés ; nombre de lignes ;
      liste vide.
- [x] **État** : séparation par sens dans l'ordre ; sous-onglet conservé.
- [x] **Écran** : deux listes, cartes de total, ligne (date, échéance,
      reste signé), glisser entre listes, sous-onglet gardé en changeant
      d'onglet principal, « + » préselectionné et retour sur le bon
      sous-onglet, états vides, anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] Les dettes de l'étape 2.2 sont dans la bonne liste.
- [x] Ajouter deux dettes en CFA et une en € : la carte « Reste à payer »
      affiche un total CFA et un total € séparés, justes à la main, et
      « 3 dettes ».
- [x] Depuis « On me doit », « + » ouvre le formulaire sur « On me doit » ;
      après l'enregistrement, on reste sur « On me doit ».
- [x] Enregistrer une dette depuis « On me doit » en changeant le sens :
      l'onglet passe sur « Je dois ».
- [x] Glisser passe d'une liste à l'autre ; changer d'onglet principal et
      revenir garde la liste choisie.
- [x] Une liste vide affiche son message et son bouton.
- [x] Téléphone en anglais : onglets, totaux et messages en anglais.

## 4. Conformité aux specs

- [x] Aucun `double` ; aucune addition entre devises.
- [x] Aucune migration, aucune colonne de statut.
- [x] Décisions D1–D8 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
