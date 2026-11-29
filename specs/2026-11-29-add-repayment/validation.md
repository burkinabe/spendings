# Étape 2.4 — Ajouter un remboursement : validation

La branche `feat/add-repayment` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 285 tests existants.
      → 305 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Migration** : v6 → v7 sur une base avec dettes ; tout est intact,
      table `repayments` créée et vide ; schéma v7 exporté.
- [x] **Repository** : partiel, total ; dépassement du reste, autre devise,
      date hors bornes et dette supprimée refusés ; remboursement supprimé
      exclu du reste.
- [x] **Listes** : reste et totaux recalculés en direct.
- [x] **Écrans** : formulaire ouvert en touchant une dette ; rappel de la
      dette ; « Tout rembourser » ; montant au-delà du reste refusé
      (la date hors bornes est refusée par le repository, et le
      calendrier ne la propose pas) ; « Annuler » ; dette soldée ; dette introuvable ; EUR avec
      décimales ; anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées : c'est aussi le test
réel de la migration v6 → v7).

- [x] Après la mise à jour, dettes, personnes et transactions sont
      intactes.
- [x] Toucher une créance de 15 000 CFA : le rappel affiche le montant et
      le reste ; rembourser 5 000 → la ligne affiche +10 000 CFA, le total
      baisse d'autant.
- [x] Saisir 20 000 : refusé avec « Le reste à payer est de 10 000 CFA. »
- [x] « Tout rembourser » : la ligne passe à 0 ; la toucher affiche « déjà
      entièrement remboursée ».
- [x] « Annuler » juste après un remboursement : le reste revient.
- [x] Une dette en € : rembourser 12,50 € → reste juste aux centimes.
- [x] Téléphone en anglais : formulaire et messages en anglais.

## 4. Conformité aux specs

- [x] Aucun `double` ; aucune addition entre devises ; aucun statut stocké.
- [x] Aucune transaction créée par un remboursement.
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
