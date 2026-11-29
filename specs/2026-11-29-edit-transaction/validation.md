# Étape 1.5 — Modifier / supprimer : validation

La branche `feat/edit-transaction` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 144 tests existants.
      → 166 tests verts sur copie propre le 2026-11-29.

## 2. Tests d'écran qui ne bloquent plus

- [x] Avec une assertion fausse ajoutée temporairement, le test échoue et
      les tests suivants du même fichier passent en quelques secondes.
      → avant : 3 tests bloqués 4 min 48 ; après : passés en moins d'une
      seconde (2026-11-29).
- [x] Cause et correctif notés dans ce dossier (requirements.md, notes
      d'implémentation).

## 3. Couverture attendue par les tests

- [x] **Repository** : modification avec nouvel `updatedAt` ; refusée sur
      une ligne supprimée ; suppression logique (ligne gardée en base) ;
      restauration ; liste et totaux réactifs.
- [x] **Formulaire** : pré-rempli, sans focus automatique ; titre selon le
      type ; changement de type ; aucun changement → aucune écriture ;
      catégorie inconnue conservée.
- [x] **Suppression** : par glissement et depuis le formulaire, sans
      confirmation ; « Annuler » restaure ; deux suppressions de suite.
- [x] **Disparue** : transaction supprimée pendant la modification →
      « Cette transaction n'existe plus », rien n'est recréé ; `id` inconnu
      dans l'URL → même message.
- [x] **Anglais** : titres, messages et action « Undo ».

## 4. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] Toucher une dépense : le formulaire « Modifier la dépense » est
      pré-rempli, sans clavier ouvert.
- [x] Changer le montant et la catégorie : « Modifications enregistrées »,
      la ligne et le total du jour sont à jour.
- [x] Changer la date : la transaction passe sous le bon jour.
- [x] Glisser une ligne vers la gauche : elle disparaît, le total du jour
      baisse, « Transaction supprimée · Annuler » s'affiche.
- [x] « Annuler » : la ligne revient à sa place, le total aussi.
- [x] Supprimer depuis le formulaire, puis « Annuler » : même résultat.
- [x] Le message ne recouvre pas le bouton « + ».
- [x] Téléphone en anglais : titres et messages en anglais.

## 5. Conformité aux specs

- [x] Aucun `DELETE` SQL sur une transaction en dehors des données de démo.
- [x] Aucun `double` pour un montant.
- [x] Décisions D1–D12 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
