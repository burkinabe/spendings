# Étape 1.7 — Gérer les catégories : validation

La branche `feat/manage-categories` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 193 tests existants.
      → 220 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Migration** : v3 → v4 sur une base avec catégories et transactions ;
      données intactes, `archived_at` nul ; schéma v4 exporté.
- [x] **Pré-remplissage** : ne recrée, ne renomme ni ne désarchive aucune
      catégorie.
- [x] **Repository** : créer (fin de liste), modifier, archiver, restaurer ;
      `updatedAt` strictement croissant ; archivée exclue des catégories
      actives.
- [x] **Nom** : vide et trop long refusés ; doublon refusé dans le même type
      sans tenir compte de la casse ni des espaces, y compris contre le nom
      traduit d'une catégorie par défaut ; même nom permis dans l'autre
      type ; nom d'origine saisi → `name` nul.
- [x] **Icônes et couleurs** : clés existantes conservées, repli pour une clé
      inconnue, contraste ≥ 3:1 pour les 12 couleurs.
- [x] **Écrans** : créer, modifier, type figé, archiver avec « Annuler »,
      restaurer, catégorie introuvable ; catégorie archivée absente du
      formulaire de transaction et des filtres, présente dans la liste des
      transactions ; transaction à catégorie archivée modifiable sans la
      perdre ; anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées : c'est aussi le test
réel de la migration v3 → v4).

- [x] Après la mise à jour, toutes les transactions et catégories sont
      toujours là.
- [x] Créer « Tontine » (revenu) avec une icône et une couleur : elle
      apparaît en fin de liste et dans le formulaire de revenu.
- [x] Créer une deuxième « tontine » en revenu : refusé avec un message.
- [x] Renommer « Transport » en « Moto » et changer sa couleur : la liste
      des transactions suit.
- [x] Archiver une catégorie utilisée : « Annuler » fonctionne ; une fois
      archivée, elle n'est plus proposée à la saisie ni dans les filtres,
      mais ses anciennes transactions gardent nom, icône et couleur.
- [x] Modifier le montant d'une transaction à catégorie archivée : la
      catégorie est conservée.
- [x] Restaurer la catégorie depuis la section Archivées : elle est de
      nouveau proposée.
- [x] Téléphone en anglais : écrans et messages en anglais ; une catégorie
      par défaut non renommée s'affiche en anglais.

## 4. Conformité aux specs

- [x] Aucune ligne de `categories` supprimée physiquement ; `deleted_at`
      non utilisé par l'archivage.
- [x] Décisions D1–D12 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
