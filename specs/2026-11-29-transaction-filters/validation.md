# Étape 1.6 — Filtres : validation

La branche `feat/transaction-filters` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 166 tests existants.
      → 193 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Modèle** : égalité, filtre actif ou non, bornes des mois (février,
      passage d'année), type qui retire les catégories de l'autre type.
- [x] **Requêtes** : mois, type, catégories, seuls et combinés ; pagination
      filtrée sans doublon ni trou ; totaux du jour filtrés ; résumé exact
      au-delà de la première page ; devises séparées ; tombstones exclus.
- [x] **État** : changer de filtre remet la pagination à 100 ; une
      transaction hors filtre n'apparaît pas.
- [x] **Écran** : chaque puce, navigation entre mois, › inactive sur le
      mois en cours, Effacer, total de la sélection, état vide filtré,
      filtres conservés en changeant d'onglet, anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées), puis générer les
données de démo.

- [x] Puce Mois : la liste ne montre que le mois en cours ; ‹ passe au mois
      précédent ; › est inactive sur le mois en cours.
- [x] Puce Type : « Revenus » ne montre que les salaires et revenus, en
      vert ; « Dépenses » que les dépenses.
- [x] Puce Catégories : choisir « Alimentation » ; la puce affiche
      « Alimentation » et la liste ne montre qu'elle.
- [x] Total de la sélection : pour un mois et une catégorie, la carte
      donne le bon total, vérifié à la main sur quelques lignes.
- [x] Les totaux de jour suivent le filtre.
- [x] Filtre sans résultat : message dédié, « Effacer les filtres »
      ramène la liste complète.
- [x] Changer d'onglet puis revenir : les filtres sont toujours là ;
      après redémarrage de l'app, ils sont effacés.
- [x] Défilement fluide sur 6 mois filtrés par type.
- [x] Téléphone en anglais : puces, mois et messages en anglais.

## 4. Conformité aux specs

- [x] Aucun `double` dans les totaux.
- [x] Filtres appliqués en SQL, pas sur les lignes chargées.
- [x] Décisions D1–D11 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
