# Étape 3.2 — Résumé des dettes : validation

La branche `feat/debt-summary` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 402 tests existants (adaptés
      si besoin, voir 3.3 du plan).
      → 420 tests verts sur copie propre le 2026-11-30 ; aucun test
      existant à adapter.

## 2. Couverture attendue par les tests

- [x] **Données** : sens séparés ; devises jamais additionnées, devise par
      défaut en premier ; soldées (trop-perçus compris) et supprimées
      exclues ; retard à partir du lendemain de l'échéance ; aucune dette
      ouverte.
- [x] **En direct** : un remboursement qui solde une dette la retire du
      total et du nombre de retards, sans relancer l'écran.
- [x] **Écran** : carte sous le mois ; signes et couleurs ; deux devises ;
      retards en rouge ; « Rien » ; carte absente sans dette ouverte ;
      visible sans transaction et sur un mois vide ; indépendante du mois ;
      toucher une ligne ouvre le bon sens de Dettes ; anglais.
- [x] **360 dp** : test de widget à 360 dp de large, en FR et en EN, avec
      deux devises et des retards : aucun débordement.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] La carte « Dettes » est sous le résumé du mois ; « Je dois » et « On
      me doit » correspondent aux totaux de l'onglet Dettes (soldées
      exclues).
- [x] Le nombre en retard est juste et en rouge.
- [x] Toucher « Je dois » ouvre Dettes sur « Je dois » ; « On me doit »
      sur « On me doit ».
- [x] Changer de mois ne change pas la carte des dettes.
- [x] Enregistrer un remboursement qui solde une dette en retard : au
      retour sur l'Accueil, le total et le nombre en retard baissent.
- [x] Un mois sans transaction montre le message en carte, avec la carte
      des dettes en dessous.
- [x] Téléphone en anglais : libellés en anglais.
      → Revue faite sur le Pixel 8 Pro le 2026-11-30.

## 5. Conformité aux specs

- [x] Aucune migration ; aucune addition entre devises ; aucun `double` ;
      aucun statut stocké.
- [x] Décisions D1–D6 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
      → Titre « Dettes en cours » et écran Dettes qui suit le sens choisi :
      notés dans requirements.md.
- [x] `specs/roadmap.md` à jour (3.2 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
