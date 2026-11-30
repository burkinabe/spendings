# Étape 3.1 — Résumé du mois : validation

La branche `feat/month-summary` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 384 tests existants (adaptés
      si besoin, voir 3.3 du plan).
      → 402 tests verts sur copie propre le 2026-11-30 ; aucun test
      existant à adapter.

## 2. Couverture attendue par les tests

- [x] **Données** : mois de départ et navigation (› bloqué sur le mois en
      cours) ; totaux justes d'un mois ; mois voisins et transactions
      supprimées exclus ; devises jamais additionnées, devise par défaut
      en premier ; mise à jour en direct.
- [x] **Écran** : sélecteur de mois ; carte et couleurs ; plusieurs
      devises ; toucher une carte ouvre Transactions filtré sur le mois ;
      état vide « première dépense » ; mois sans transaction ; anglais.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] L'Accueil montre le mois en cours : revenus, dépenses et solde
      justes par rapport à l'onglet Transactions filtré sur ce mois.
- [x] ‹ et › changent de mois ; › est inactif sur le mois en cours.
- [x] Toucher la carte ouvre Transactions filtré sur le mois affiché.
- [x] Ajouter une dépense : la carte se met à jour au retour sur
      l'Accueil.
- [x] Un mois sans transaction affiche le message dédié.
- [x] Avec une transaction dans une autre devise : deux cartes, la devise
      par défaut en premier.
- [x] Téléphone en anglais : mois, libellés et messages en anglais.

## 5. Conformité aux specs

- [x] Aucune migration ; aucune addition entre devises ; aucun `double`.
- [x] Décisions D1–D7 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `specs/roadmap.md` à jour (3.1 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
