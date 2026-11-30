# Étape 4.2 — Parseur Orange Money : validation

La branche `feat/orange-money-parser` peut être fusionnée dans `main` quand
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
- [ ] Tous les tests passent, y compris les 488 tests existants.

## 2. Couverture attendue par les tests

- [ ] **Fixtures** : les 8 SMS réels anonymisés (envoi, réception,
      retrait, dépôt, paiement marchand, forfait internet, crédit pour
      soi, crédit pour un tiers) donnent **exactement** le résultat
      attendu (nature, sens, montant, frais, contrepartie, référence,
      date, version).
- [ ] **Rejets** : les 5 SMS réels d'échec (annulation de paiement
      échoué, utilisateur bloqué, solde insuffisant, solde minimum, solde
      indisponible) → `null` ; cas synthétiques OTP, promo, autre
      opérateur et texte vide → `null`.
- [ ] **Montants** : `5,000.00`, `25000.0`, `1050` ; frais vides ou
      `0.0` → 0 ; décimales non nulles ou montant illisible → `null` ;
      aucun `double` dans le code du parseur.
- [ ] **Nature** : préfixe de référence et texte en désaccord → `null`.
- [ ] **Robustesse** : majuscules, retours à la ligne et espaces
      multiples ne changent pas le résultat ; aucune entrée ne lève
      d'exception.
- [ ] **Date** : lue dans la référence (`AAMMJJ.HHMM`) ; référence
      absente ou illisible → `receivedAt`.
- [ ] **Expéditeurs** : `isOrangeMoneySender` reconnaît les expéditeurs
      des fixtures et refuse les autres.

## 3. Pull request et CI

- [ ] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Vérification sur SMS réels (Pixel 8 Pro)

Pas d'écran à cette étape : la vérification porte sur les données.

- [ ] L'utilisateur a relu, pour chaque fixture, le résultat attendu face
      au SMS d'origine sur son téléphone, et confirme qu'il est juste
      (montant, frais, sens, contrepartie, référence).
- [ ] `real_orange_money_sms.md` jamais suivi par git (`git log --all
      -- real_orange_money_sms.md` vide).
- [ ] Les fixtures couvrent les SMS Orange Money les plus récents du
      téléphone (formats actuels).

## 5. Conformité aux specs

- [ ] **Aucune donnée personnelle** dans le dépôt : noms, numéros,
      références et soldes des fixtures anonymisés (relecture du diff de
      `test/fixtures/sms/`).
- [ ] Aucun SMS lu depuis l'appareil par l'app ; aucune modification du
      schéma, aucun écran, aucune dépendance ajoutée.
- [ ] Le modèle et le parseur ne dépendent ni de Flutter, ni de Drift, ni
      de Riverpod.
- [ ] Décisions D1–D12 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
- [ ] `specs/roadmap.md` à jour (4.2 cochée, lien vers ce dossier).

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
