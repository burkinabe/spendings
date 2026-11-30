# Étape 3.3 — Graphique par catégorie : validation

La branche `feat/category-chart` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 420 tests existants (adaptés
      si besoin, voir 3.3 du plan).
      → 445 tests verts sur copie propre le 2026-11-30 ; aucun test
      existant à adapter.

## 2. Couverture attendue par les tests

- [x] **Données** : totaux SQL justes ; mois voisins, revenus et
      supprimées exclus ; archivées incluses ; devise par défaut seule,
      autres devises listées ; top 5 + « Autres » (≤ 5, 6, 7+, égalités) ;
      catégorie introuvable dans « Autres » ; mise à jour en direct.
- [x] **Pourcentages** : la somme des pourcentages affichés fait toujours
      100 (plus fort reste), sur de nombreux cas dont des parts minuscules
      et des égalités ; « < 1 % ».
- [x] **Écran** : carte entre le mois et les dettes ; montants,
      pourcentages, ordre ; « Autres » ; mention d'une autre devise ; suit
      le mois ; masquée sans dépense ; toucher une ligne ou « Autres »
      ouvre Transactions filtré ; mise à jour après un ajout ; anglais.
- [x] **360 dp** : test de widget à 360 dp de large, en FR et en EN, avec
      des noms de catégories longs et de grands montants : aucun
      débordement.

## 3. Taille de l'APK

`flutter build apk --release`, fichier `app-release.apk` :

- [x] Avant `fl_chart` (sur `main`) : 62 879 261 octets (60,0 Mo).
- [x] Après (sur la branche) : 63 288 889 octets (60,4 Mo) ; écart :
      +409 628 octets (≈ 0,4 Mo), code de l'étape compris.

## 4. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 5. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] La carte « Dépenses par catégorie » est entre le résumé du mois et
      les dettes ; le total au centre égale les dépenses de la carte du
      mois (devise par défaut).
- [x] Les couleurs et icônes correspondent aux catégories ; ordre du plus
      gros au plus petit ; pourcentages qui font 100 %.
- [x] Toucher une catégorie ouvre Transactions filtré sur ce mois et
      cette catégorie ; « Autres » sur les catégories regroupées.
- [x] ‹ › : le graphique suit le mois ; masqué sur un mois sans dépense.
- [x] Avec une dépense dans une autre devise : la mention apparaît.
- [x] Téléphone en anglais : libellés en anglais.
      → Revue faite sur le Pixel 8 Pro le 2026-11-30.

## 6. Conformité aux specs

- [x] Aucune migration ; aucune addition entre devises ; aucun `double`
      pour l'argent.
- [x] Décisions D1–D8 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
      → D4 (égalités), D5 (« < 1 % ») et correction de la carte du mois :
      notés dans requirements.md.
- [x] `specs/roadmap.md` à jour (3.3 cochée, lien vers ce dossier).

## 7. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
