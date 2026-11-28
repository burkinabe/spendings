# Étape 1.1 — Catégories par défaut : validation

La branche `feat/default-categories` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les tests existants (53 avant cette phase).
      → 79 tests verts sur copie propre le 2026-11-28.

## 2. Couverture attendue par les tests

- [x] **Domaine** : nom affiché = nom utilisateur s'il existe, sinon traduction
      de la clé ; icône de repli pour un nom inconnu.
- [x] **Pré-remplissage** : 15 catégories (11 dépenses, 4 revenus) sur une base neuve.
- [x] **IDs déterministes** : deux bases indépendantes produisent les mêmes UUID.
- [x] **Idempotence** : relancer le pré-remplissage ne crée ni ne modifie rien.
- [x] **Respect de l'utilisateur** : une catégorie supprimée (tombstone) n'est pas
      recréée ; une catégorie renommée garde son nom.
- [x] **Migration v1 → v2** : test généré par `make-migrations` complété ; les
      données de `app_meta` (dont `device_id`) sont conservées et les
      catégories sont créées.
- [x] **Schéma** : `drift_schemas/app_database/drift_schema_v2.json` est versionné
      et `drift_schema_v1.json` n'a pas changé.
- [x] **Traductions** : chaque clé par défaut a un nom en français et en anglais.
- [x] **Repository** : seules les catégories actives sont renvoyées, triées ; le
      flux émet à nouveau après une modification.
- [x] **Écran** : navigation Réglages → Catégories, sections Dépenses et Revenus,
      15 lignes, noms traduits selon la langue.

## 3. Revue manuelle dans l'application

Sur un émulateur Android (ou, tant que le SDK Android n'est pas installé, en
version Windows lancée en local sans committer le dossier `windows/`) :

- [ ] Installation neuve : Réglages → Catégories affiche les 15 catégories,
      dans le bon ordre, avec icônes et couleurs distinctes.
- [ ] Lisible en thème clair et en thème sombre.
      *Pré-vérifié sur rendu de test avec les vraies polices :
      [screenshots/](screenshots/) — à confirmer sur appareil.*
- [ ] Téléphone en anglais : les noms passent en anglais ; dans une autre
      langue non prise en charge, ils restent en français.
- [ ] Mise à jour depuis la version de `main` (base v1 existante) : l'app
      démarre sans erreur et les catégories apparaissent.
- [ ] Bouton retour : revient à Réglages ; la barre d'onglets reste visible.

## 4. Conformité aux specs

- [x] Aucun texte d'interface en dur hors fichiers ARB.
- [x] Aucune donnée envoyée hors de l'appareil.
- [x] Les décisions D1–D10 de [requirements.md](requirements.md) sont respectées
      (ou leur modification est notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` sont à jour.

## 5. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
