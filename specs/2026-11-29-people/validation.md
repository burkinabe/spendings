# Étape 2.1 — Personnes : validation

La branche `feat/people` peut être fusionnée dans `main` quand **toutes**
les cases ci-dessous sont cochées.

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
- [x] Tous les tests passent, y compris les 235 tests existants.
      → 254 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Migration** : v4 → v5 sur une base avec catégories et transactions ;
      données intactes, table `people` créée et vide ; schéma v5 exporté.
- [x] **Repository** : ajouter, modifier, supprimer, restaurer ;
      `updatedAt` strictement croissant ; supprimées exclues ; tri par nom
      sans casse ni accents.
- [x] **Règles** : nom vide refusé ; téléphone vide → `null`, invalide
      refusé, numéros locaux et internationaux acceptés ; homonymes
      détectés sans casse ni espaces, la personne elle-même exclue.
- [x] **Écrans** : accès depuis l'onglet Dettes ; ajouter, modifier ;
      homonyme averti mais enregistré ; supprimer puis « Annuler » ; sans
      changement ; personne introuvable ; liste vide ; anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées : c'est aussi le test
réel de la migration v4 → v5).

- [x] Après la mise à jour, transactions et catégories sont intactes.
- [x] Onglet Dettes : l'icône et le bouton « Personnes » ouvrent la liste
      (vide au départ, avec « Ajouter une personne »).
- [x] Ajouter « Ali » avec un numéro, puis « Awa » sans numéro : liste
      triée, initiales et couleurs lisibles.
- [x] Ajouter un deuxième « ali » : l'aide sur l'homonyme s'affiche,
      l'enregistrement fonctionne.
- [x] Un numéro comme « abc » est refusé ; « +226 70 12 34 56 » est
      accepté.
- [x] Modifier le nom et le téléphone d'une personne.
- [x] Supprimer une personne, puis « Annuler » : elle revient.
- [x] Téléphone en anglais : écrans et messages en anglais.

## 4. Conformité aux specs

- [x] Aucune ligne de `people` supprimée physiquement.
- [x] Aucun accès aux contacts ni permission nouvelle.
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
