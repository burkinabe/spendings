# Étape 2.6 — Détail d'une dette : validation

La branche `feat/debt-detail` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 318 tests existants.
      → 335 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Modifier** : sans remboursement tout change ; avec remboursements,
      montant sous le remboursé, autre devise et date après le premier
      remboursement refusés ; `updatedAt` strictement croissant.
- [x] **Supprimer / restaurer** : dette et remboursements actifs supprimés
      ensemble ; « Annuler » restaure exactement ceux-là ; restauration
      d'un remboursement refusée si elle dépasse le reste.
- [x] **Détail** : en-tête, statut, historique dans l'ordre, rembourser
      depuis le détail, supprimer un remboursement et « Annuler », dette
      soldée, dette introuvable, anglais.
- [x] **Listes** : toucher une ligne ouvre le détail ; après suppression,
      message et « Annuler ».

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [x] Toucher une dette remboursée en partie : détail complet, historique
      juste.
- [x] Ajouter un remboursement depuis le détail : reste et historique à
      jour ; « Annuler » le retire.
- [x] Supprimer un remboursement de l'historique, puis « Annuler ».
- [x] Modifier la dette : changer l'échéance et la note ; essayer un
      montant inférieur au remboursé → refusé ; devise inactive.
- [x] Supprimer la dette : retour à la liste avec « Annuler » ; annuler
      ramène la dette et son historique.
- [x] Une dette soldée s'ouvre et affiche « Entièrement remboursée ».
- [x] Téléphone en anglais : détail, formulaire et messages en anglais.

## 4. Conformité aux specs

- [x] Aucune ligne supprimée physiquement ; aucun statut stocké ; aucune
      migration.
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
