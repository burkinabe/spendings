# Étape 1.8 — Devise par défaut : validation

La branche `feat/default-currency` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 220 tests existants.
      → 235 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Réglage** : absent → XOF ; écrit puis relu ; code inconnu → XOF ;
      le flux suit les changements.
- [x] **Noms** : chaque devise de `Currency.all` a un nom propre en FR et en
      EN.
- [x] **Réglages** : devise affichée, choix enregistré, texte sur les
      transactions existantes, anglais.
- [x] **Formulaire** : saisie dans la devise par défaut (EUR, décimales) ;
      choix ponctuel sans changer le réglage ; `12,50` refusé en XOF ;
      modification d'une transaction XOF sous réglage EUR : reste en XOF.
- [x] **Liste** : transactions XOF et EUR affichées chacune dans sa devise,
      totaux séparés.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] Réglages affiche « Franc CFA (BCEAO) · XOF » au départ.
- [x] Passer en EUR : la feuille explique que les transactions existantes
      gardent leur devise ; la ligne affiche l'euro.
- [x] Nouvelle dépense : le montant est en €, `12,50` est accepté et
      s'affiche « −12,50 € » dans la liste.
- [x] Les anciennes transactions restent en CFA, avec leurs montants
      intacts ; le total du jour sépare CFA et €.
- [x] Choisir USD pour une seule dépense : le réglage reste EUR.
- [x] Modifier une ancienne transaction en CFA : elle reste en CFA.
- [x] Revenir en XOF : les nouvelles saisies sont de nouveau en CFA.
- [x] Après redémarrage de l'app, le réglage est conservé.
- [x] Téléphone en anglais : noms des devises et textes en anglais.

## 4. Conformité aux specs

- [x] Aucun `double` ; aucune addition entre devises.
- [x] Aucune transaction existante modifiée par un changement de réglage.
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md`, `specs/tech-stack.md` et `specs/roadmap.md` à
      jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
