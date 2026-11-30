# Étape 4.3 — Parseur Moov Money et point d'entrée : validation

La branche `feat/mobile-money-parsers` peut être fusionnée dans `main`
quand **toutes** les cases ci-dessous sont cochées.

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
- [ ] Tous les tests passent, y compris les 551 tests existants.

## 2. Couverture attendue par les tests

- [ ] **Fixtures Moov Money** : les 8 opérations réelles anonymisées
      (envoi, réception, dépôt, 2 paiements marchand, facture SONABEL,
      forfait data, recharge pour un numéro) donnent **exactement** le
      résultat attendu (opérateur, nature, sens, montant, frais,
      contrepartie, référence, date, version).
- [ ] **Rejets** : recharge de crédit reçue et réabonnement fibre (réels)
      → `null` ; échec, code, promo, sans référence et texte vide
      (synthétiques) → `null`.
- [ ] **Montants** : `15 000,00`, espace insécable, `0,00` ; décimales non
      nulles ou montant illisible → `null` ; `4200 F` du nom de forfait
      ignoré ; aucun `double` dans le code.
- [ ] **Robustesse** : majuscules, retours à la ligne et espaces
      multiples ne changent pas le résultat ; aucune entrée ne lève
      d'exception.
- [ ] **Date** : ligne `Date:` avec ou sans secondes ; absente →
      `receivedAt`.
- [ ] **Expéditeurs** : `isMoovMoneySender` reconnaît `Moov Money` et
      `MoovMoney`, refuse `MOOV`, `OrangeMoney` et les autres.
- [ ] **Point d'entrée** : les fixtures Orange et Moov passent par
      `parseMobileMoneySms` ; expéditeur inconnu → `null` ; texte d'un
      opérateur avec l'expéditeur de l'autre → `null` ; aucun parseur ne
      reconnaît les SMS de l'autre opérateur.
- [ ] **Orange Money** : les 13 fixtures de 4.2 passent à l'identique,
      version 1 inchangée.

## 3. Pull request et CI

- [ ] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Vérification sur SMS réels (Pixel 8 Pro)

Pas d'écran à cette étape : la vérification porte sur les données.

- [ ] L'utilisateur a relu, pour chaque fixture Moov, le résultat attendu
      face au SMS d'origine sur son téléphone, et confirme qu'il est
      juste.
- [ ] Le fichier brut des SMS n'est jamais suivi par git (`git log --all
      -- real_orange_money_sms.md real_mobile_money_sms.md` vide).

## 5. Conformité aux specs

- [ ] **Aucune donnée personnelle** dans le dépôt : noms, numéros, TID,
      codes (dont le code de recharge SONABEL) et soldes des fixtures
      anonymisés (relecture du diff de `test/fixtures/sms/`).
- [ ] Aucun SMS lu depuis l'appareil ; aucune modification du schéma,
      aucun écran, aucune dépendance ajoutée.
- [ ] Parseur et point d'entrée ne dépendent ni de Flutter, ni de Drift,
      ni de Riverpod.
- [ ] Décisions D1–D13 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
- [ ] `specs/roadmap.md` à jour (4.3 renommée et cochée avec le lien vers
      ce dossier, ligne « autres opérateurs et pays » en étape 7).

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
