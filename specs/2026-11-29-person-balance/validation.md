# Étape 2.7 — Vue par personne : validation

La branche `feat/person-balance` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 335 tests existants.
      → 361 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Calcul** : aucune dette → quitte ; créance seule ; dette et
      créance qui s'annulent ; remboursements partiels ; dette soldée
      comptée 0 ; trop-perçu plafonné à 0 ; deux devises jamais
      additionnées ; dettes et remboursements supprimés exclus ;
      personnes isolées les unes des autres.
- [x] **Liste Personnes** : phrase et couleur justes (me doit / je lui
      dois / quitte / plusieurs devises) ; toucher ouvre le détail.
- [x] **Détail** : en-tête et solde ; sections « Je dois » / « On me
      doit » ; section vide masquée ; aucune dette ; ouvrir une dette ;
      solde mis à jour en direct ; « Modifier » ; personne introuvable ;
      anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées).

- [ ] Écran Personnes : chaque personne affiche son solde, en vert si
      elle me doit, en rouge si je lui dois, « Quitte » sinon.
- [ ] Une personne avec une dette et une créance : le solde est bien la
      différence des restes.
- [ ] Ouvrir une personne : ses dettes et créances, avec reste et statut ;
      toucher une ligne ouvre le détail de la dette.
- [ ] Ajouter un remboursement depuis ce détail, revenir : solde de la
      personne et de la liste à jour.
- [ ] Rembourser entièrement la seule dette d'une personne : elle passe à
      « Quitte ».
- [ ] « Modifier » ouvre la fiche ; renommer la personne met à jour le
      détail et la liste.
- [ ] Téléphone en anglais : liste, détail et phrases de solde en anglais.

## 4. Conformité aux specs

- [x] Aucune migration ; aucun solde ni statut stocké ; aucune addition
      entre devises.
- [x] Décisions D1–D9 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `specs/roadmap.md` à jour (2.7 cochée, lien vers ce dossier).

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
