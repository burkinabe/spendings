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

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les 623 tests existants.

## 2. Couverture attendue par les tests

- [ ] **Migration v8 → v9** : depuis le schéma v8 réel avec des données,
      tout est conservé, table `sms_imports` et index créés ; schéma v9
      validé.
- [ ] **Contraintes** : montant > 0, frais ≥ 0, `dedup_key` unique.
- [ ] **Clé de dédoublonnage** : référence d'abord ; empreinte sinon
      (montant, minute, contrepartie normalisée) ; opérateurs distingués.
- [ ] **Import** : chaque fixture réelle Orange et Moov reconnue donne une
      ligne `pending` avec les bons champs ; les rejets ne stockent rien.
- [ ] **Doublons** : même SMS deux fois → `duplicate` ; après acceptation
      ou refus → toujours `duplicate` ; référence déjà portée par une
      transaction SMS (même supprimée) → `duplicate`.
- [ ] **Rien de stocké** : expéditeur inconnu, SMS non reconnu, texte de
      plus de 2 000 caractères → `unrecognised`, table inchangée.
- [ ] **Texte brut** : présent en `pending`, effacé après `markAccepted`
      ou `markIgnored`.
- [ ] **Transitions** : décider une ligne déjà décidée ou inconnue lève
      une erreur ; `decided_at` et `transaction_id` renseignés.
- [ ] **Lecture** : `watchPending` trié du plus récent au plus ancien,
      `watchPendingCount` suit les imports et les décisions.

## 3. Pull request et CI

- [ ] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [ ] L'application démarre ; aucune donnée perdue : transactions,
      catégories, dettes, personnes et réglages identiques après la mise
      à jour.
- [ ] Rien ne change à l'écran (aucune fonctionnalité visible à cette
      étape).

## 5. Conformité aux specs

- [ ] Aucune transaction créée par cette étape ; aucun SMS lu depuis
      l'appareil.
- [ ] `sms_imports` sans `SyncColumns`, notée « non synchronisée » dans
      `docs/database.md`.
- [ ] Une seule migration (v8 → v9), testée ; `docs/database.md` à jour.
- [ ] Aucune donnée personnelle ajoutée au dépôt (tests sur les fixtures
      anonymisées existantes).
- [ ] Décisions D1–D10 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
- [ ] `specs/roadmap.md` à jour (4.4 cochée, lien vers ce dossier).

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
