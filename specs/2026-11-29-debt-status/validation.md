# Étape 2.5 — Statut calculé : validation

La branche `feat/debt-status` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 305 tests existants.
      → 318 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Calcul** : toutes les combinaisons de reste (entier, partiel, nul,
      négatif) et d'échéance (aucune, passée, le jour même, à venir) ;
      priorité soldée > en retard > partiel > en cours.
- [x] **Totaux** : compteur des retards (0, plusieurs ; soldées exclues).
- [x] **Écran** : une pastille par statut, dette soldée grisée, compteur
      dans la carte, passage à « Soldée » et retour après « Annuler »,
      contraste ≥ 4,5:1 en clair et en sombre, anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] Une dette sans remboursement, à échéance future : « En cours ».
- [x] Un remboursement partiel : « Partiel ».
- [x] Une dette dont l'échéance était hier : « En retard », et la carte
      affiche « dont 1 en retard ».
- [x] « Tout rembourser » : « Soldée », ligne grisée ; « Annuler » la remet
      à son statut précédent.
- [x] Pastilles lisibles en thème clair et sombre.
- [x] Téléphone en anglais : statuts et compteur en anglais.

## 4. Conformité aux specs

- [x] Aucun statut stocké, aucune migration.
- [x] Décisions D1–D7 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
