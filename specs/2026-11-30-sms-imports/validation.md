# Étape 4.4 — Table `sms_imports` et dédoublonnage : validation

La branche `feat/sms-imports` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 623 tests existants.
      → 659 tests verts sur copie propre le 2026-11-30 (36 nouveaux).
      Adapté : le test de version du schéma (8 → 9, liste des tables).

## 2. Couverture attendue par les tests

- [x] **Migration v8 → v9** : depuis le schéma v8 réel avec des données,
      tout est conservé, table `sms_imports` et index créés ; schéma v9
      validé.
- [x] **Contraintes** : montant > 0, frais ≥ 0, `dedup_key` unique.
- [x] **Clé de dédoublonnage** : référence d'abord ; empreinte sinon
      (montant, minute, contrepartie normalisée) ; opérateurs distingués.
- [x] **Import** : chaque fixture réelle Orange et Moov reconnue donne une
      ligne `pending` avec les bons champs ; les rejets ne stockent rien.
- [x] **Doublons** : même SMS deux fois → `duplicate` ; après acceptation
      ou refus → toujours `duplicate` ; référence déjà portée par une
      transaction SMS (même supprimée) → `duplicate`.
- [x] **Rien de stocké** : expéditeur inconnu, SMS non reconnu, texte de
      plus de 2 000 caractères → `unrecognised`, table inchangée.
- [x] **Texte brut** : présent en `pending`, effacé après `markAccepted`
      ou `markIgnored`.
- [x] **Transitions** : décider une ligne déjà décidée ou inconnue lève
      une erreur ; `decided_at` et `transaction_id` renseignés.
- [x] **Lecture** : `watchPending` trié du plus récent au plus ancien,
      `watchPendingCount` suit les imports et les décisions.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [x] CI verte sur la pull request (analyse, tests, build Android).
      → Analyse et tests, build Android verts le 2026-11-30 (build iOS
      ignoré).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [x] L'application démarre ; aucune donnée perdue : transactions,
      catégories, dettes, personnes et réglages identiques après la mise
      à jour.
- [x] Rien ne change à l'écran (aucune fonctionnalité visible à cette
      étape).
      → Mise à jour par-dessus la version 4.3 faite sur le Pixel 8 Pro le
      2026-11-30, confirmée par l'utilisateur.

## 5. Conformité aux specs

- [x] Aucune transaction créée par cette étape ; aucun SMS lu depuis
      l'appareil.
- [x] `sms_imports` sans `SyncColumns`, notée « non synchronisée » dans
      `docs/database.md`.
- [x] Une seule migration (v8 → v9), testée ; `docs/database.md` à jour.
- [x] Aucune donnée personnelle ajoutée au dépôt (tests sur les fixtures
      anonymisées existantes).
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
      → Limites de l'expéditeur, de la référence et de la contrepartie,
      index unique automatique : notés dans requirements.md.
- [x] `specs/roadmap.md` à jour (4.4 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
