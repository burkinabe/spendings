# Étape 2.8 — Filtres des dettes : validation

La branche `feat/debt-filters` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 361 tests existants (adaptés
      si besoin, voir 4.3 du plan).
      → 382 tests verts sur copie propre le 2026-11-29 ; 4 tests existants
      adaptés aux soldées masquées par défaut.

## 2. Couverture attendue par les tests

- [x] **Tri et masquage** : soldées masquées ou affichées ; « Plus
      récentes » inchangé ; échéance : en retard, à venir, sans échéance,
      soldées, dans cet ordre ; échéance du jour non en retard ; égalités
      stables.
- [x] **Réglages** : défauts (masquées, « Plus récentes ») ; valeurs
      gardées dans `app_meta` ; valeur inconnue → défaut.
- [x] **Écrans** : puce et menu de tri ; choix gardés au redémarrage ;
      carte de total (nombre affiché, totaux inchangés) ; dette soldée qui
      disparaît puis revient avec « Annuler » ; état vide « tout est
      soldé » ; détail d'une personne non filtré ; anglais.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [ ] Les dettes soldées n'apparaissent plus ; « Afficher les soldées »
      les ramène, grisées ; le choix tient après fermeture de l'app.
- [ ] Tri « Échéance la plus proche » : les dettes en retard en tête,
      puis les échéances à venir, puis celles sans échéance.
- [ ] Le tri choisi s'applique aux deux onglets et tient après fermeture
      de l'app.
- [ ] Rembourser entièrement une dette depuis son détail : elle disparaît
      de la liste ; « Annuler » la ramène.
- [ ] Un onglet où tout est remboursé affiche le message dédié et le
      bouton « Afficher les soldées ».
- [ ] Le détail d'une personne montre toujours toutes ses dettes.
- [ ] Téléphone en anglais : puce, menu de tri et messages en anglais.

## 5. Conformité aux specs

- [x] Aucune migration ; aucun statut stocké ; réglages uniquement dans
      `app_meta`, non synchronisés.
- [x] Décisions D1–D8 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
