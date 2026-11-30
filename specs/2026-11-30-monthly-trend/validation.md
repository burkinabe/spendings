# Étape 3.4 — Évolution mensuelle : validation

La branche `feat/monthly-trend` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 445 tests existants (adaptés
      si besoin, voir 3.3 du plan).
      → 465 tests verts sur copie propre le 2026-11-30 ; aucun test
      existant à adapter.

## 2. Couverture attendue par les tests

- [x] **Données** : fenêtre de 6 mois se terminant au mois choisi ; mois
      hors fenêtre et supprimées exclus ; mois vides à 0 ; devise par
      défaut seule, autres devises listées ; mise à jour en direct.
- [x] **Passage d'année** : une fenêtre finissant en février 2027 couvre
      septembre 2026 à février 2027, avec les bons totaux.
- [x] **Écran** : place sous le graphique par catégorie ; 6 mois et leurs
      libellés ; mois choisi en gras ; barres justes ; ‹ › déplace la
      fenêtre ; toucher un mois le choisit ; mention d'une autre devise ;
      masquée sans transaction ; anglais.
- [x] **Lecteur d'écran** : la description liste chaque mois avec ses
      revenus et dépenses ; chaque mois est un bouton « Choisir … ».
- [x] **360 dp** : test de widget à 360 dp de large, en FR et en EN, avec
      de très grands montants : aucun débordement.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] La carte « Évolution sur 6 mois » est sous le graphique par
      catégorie ; les 6 derniers mois s'affichent, le mois choisi en gras.
- [x] Les barres du mois choisi correspondent aux revenus et dépenses de
      la carte du mois.
- [x] ‹ › déplace la fenêtre ; toucher un mois passé le choisit pour tout
      l'Accueil.
- [x] Les graduations de l'axe sont lisibles.
- [x] Avec TalkBack : la description du graphique est lue.
- [x] Téléphone en anglais : mois et libellés en anglais.
      → Revue faite sur le Pixel 8 Pro le 2026-11-30.

## 5. Conformité aux specs

- [x] Aucune migration ; aucune addition entre devises ; aucun `double`
      pour l'argent.
- [x] Décisions D1–D7 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `specs/roadmap.md` à jour (3.4 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
