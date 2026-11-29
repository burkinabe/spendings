# Étape 1.4 — Ajouter un revenu : validation

La branche `feat/add-income` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 131 tests existants (adaptés au
      renommage).
      → 144 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Repository** : un revenu est enregistré avec `type = income`, il
      apparaît dans la liste et compte en positif dans le total du jour.
- [x] **Formulaire** : Dépense par défaut et toujours en 3 interactions ;
      passer à Revenu change le titre et les catégories, efface la
      catégorie et garde le montant ; `?type=income` ouvre sur Revenu.
- [x] **Message** : « Revenu enregistré » après un revenu, « Dépense
      enregistrée » après une dépense.
- [x] **Couleurs** : revenu vert, dépense neutre, total positif vert, total
      négatif neutre ; contraste ≥ 4,5:1 en clair et en sombre.
- [x] **Démo** : un salaire par mois ; IDs des dépenses inchangés ;
      déterministe et idempotent ; suppression complète.
- [x] **Anglais** : « New income », « Income saved ».

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] « + » ouvre « Nouvelle dépense », avec le sélecteur sur Dépense ; une
      dépense s'enregistre toujours en 3 interactions.
- [x] Passer à Revenu : le titre devient « Nouveau revenu », les 4
      catégories de revenu s'affichent, et le montant déjà saisi est
      conservé.
- [x] Enregistrer un revenu : message « Revenu enregistré » ; la ligne
      apparaît sous « Aujourd'hui » en vert avec « + », et le total du jour
      est juste.
- [x] Générer les données de démo : des salaires vers le 28 de chaque mois,
      et des jours au total positif en vert.
- [x] Supprimer les données de démo : seules les transactions saisies à la
      main restent.
- [x] Vert lisible en thème clair et en thème sombre.
- [x] Téléphone en anglais : sélecteur, titre et message en anglais.

## 4. Conformité aux specs

- [x] Aucun `double` pour un montant.
- [x] Aucune clé ARB `addExpense*` restante, aucun texte en dur.
- [x] Décisions D1–D8 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
