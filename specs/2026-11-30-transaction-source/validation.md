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

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les 465 tests existants (adaptés
      si besoin).

## 2. Couverture attendue par les tests

- [ ] **Catégorie** : « Frais Mobile Money » ajoutée une seule fois, à la
      fin ; ordre des autres inchangé ; renommée ou supprimée, jamais
      recréée ni modifiée ; repli vers « Autres dépenses ».
- [ ] **Dépôt** : création d'une transaction SMS avec sa référence ;
      refus d'une référence sans source SMS, vide ou trop longue ; une
      modification garde source et référence.
- [ ] **Migration v7 → v8** : depuis le schéma v7 réel avec des données,
      transactions conservées, index sur `external_ref` créé, catégorie
      ajoutée une fois, catégories par défaut renommées intactes ; schéma
      v8 validé.
- [ ] **Écran** : badge « SMS » présent pour une transaction SMS, absent
      pour une manuelle ; mention dans le détail ; accessibilité ;
      anglais.
- [ ] **360 dp** : ligne avec badge et note longue à 360 dp, en FR et en
      EN : aucun débordement.

## 3. Pull request et CI

- [ ] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [ ] Aucune donnée perdue : transactions, catégories, dettes et réglages
      identiques après la mise à jour.
- [ ] « Frais Mobile Money » apparaît une seule fois, en fin de liste des
      dépenses (Catégories et formulaire).
- [ ] Les transactions existantes n'ont pas de badge « SMS ».
- [ ] Téléphone en anglais : « Mobile Money fees ».

## 5. Conformité aux specs

- [ ] Aucun SMS lu, aucun texte brut stocké.
- [ ] Une seule migration (v7 → v8), testée ; `docs/database.md` à jour.
- [ ] Décisions D1–D6 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [ ] `specs/roadmap.md` à jour (4.1 cochée, lien vers ce dossier).

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
