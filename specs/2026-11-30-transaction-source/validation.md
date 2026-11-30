# Étape 4.1 — Transactions avec source : validation

La branche `feat/transaction-source` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 465 tests existants (adaptés
      si besoin).
      → 488 tests verts sur copie propre le 2026-11-30. Adaptés : nombre
      de catégories par défaut (15 → 16), ordre d'une catégorie créée, et
      lecture du titre d'une ligne de transaction (désormais nom + badge).

## 2. Couverture attendue par les tests

- [x] **Catégorie** : « Frais Mobile Money » ajoutée une seule fois, à la
      fin ; ordre des autres inchangé ; renommée ou supprimée, jamais
      recréée ni modifiée ; repli vers « Autres dépenses ».
- [x] **Dépôt** : création d'une transaction SMS avec sa référence ;
      refus d'une référence sans source SMS, vide ou trop longue ; une
      modification garde source et référence.
- [x] **Migration v7 → v8** : depuis le schéma v7 réel avec des données,
      transactions conservées, index sur `external_ref` créé, catégorie
      ajoutée une fois, catégories par défaut renommées intactes ; schéma
      v8 validé.
- [x] **Écran** : badge « SMS » présent pour une transaction SMS, absent
      pour une manuelle ; mention dans le détail ; accessibilité ;
      anglais.
- [x] **360 dp** : ligne avec badge et note longue à 360 dp, en FR et en
      EN : aucun débordement.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [x] Aucune donnée perdue : transactions, catégories, dettes et réglages
      identiques après la mise à jour.
- [x] « Frais Mobile Money » apparaît une seule fois, en fin de liste des
      dépenses (Catégories et formulaire).
- [x] Les transactions existantes n'ont pas de badge « SMS ».
- [x] Téléphone en anglais : « Mobile Money fees ».
      → Mise à jour par-dessus la version 3.4 et revue faites sur le Pixel 8
      Pro le 2026-11-30.

## 5. Conformité aux specs

- [x] Aucun SMS lu, aucun texte brut stocké.
- [x] Une seule migration (v7 → v8), testée ; `docs/database.md` à jour.
- [x] Décisions D1–D6 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
      → D3 (aucune dépense active) et D5 (défaut SQL en littéral) : notés
      dans requirements.md.
- [x] `specs/roadmap.md` à jour (4.1 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
