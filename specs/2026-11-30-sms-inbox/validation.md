# Étape 4.5 — Boîte « À valider » : validation

La branche `feat/sms-inbox` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 659 tests existants (adaptés
      si besoin).
      → 703 tests verts sur copie propre le 2026-11-30 (659 existants,
      non modifiés, + 44 nouveaux).

## 2. Couverture attendue par les tests

- [x] **Validation** : envoi → dépense, réception → revenu, paiement et
      crédit → dépense ; montant, jour, note, source `sms`, référence
      corrects ; proposition `accepted` avec la transaction.
- [x] **Frais** : dépense séparée dans « Frais Mobile Money » (ou son
      repli) quand il y en a, aucune sinon.
- [x] **Dépôt / retrait** : seuls les frais sont créés ; sans frais,
      aucune transaction et proposition acceptée.
- [x] **Catégorie suggérée** : par nature ; contrepartie déjà validée ;
      catégorie archivée ou supprimée → repli ; bon type toujours.
- [x] **Annuler** : après validation, transactions supprimées et
      proposition `pending` ; après refus, proposition `pending`.
- [x] **Atomicité** : aucune transaction créée si l'acceptation échoue.
- [x] **Écran** : badge et compte ; cartes ; valider avec catégorie
      suggérée ou changée ; ignorer ; annuler ; état vide.
- [x] **Coller un SMS** : SMS réel anonymisé → « Ajouté » ; deux fois →
      « Déjà connu » ; texte quelconque → « Non reconnu », rien stocké.
- [x] **Accessibilité et langues** : libellés d'accessibilité ; anglais ;
      **360 dp** FR et EN avec une contrepartie longue, sans débordement.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [x] CI verte sur la pull request (analyse, tests, build Android).
      → Analyse et tests, build Android verts le 2026-11-30 (build iOS
      ignoré).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [x] Aucune donnée perdue après la mise à jour.
- [x] Coller quelques SMS réels Orange Money et Moov Money : ils
      apparaissent dans « À valider » avec le bon montant, sens, frais et
      contrepartie ; le badge suit.
- [x] Valider : la transaction (et les frais) apparaissent dans la liste
      avec le badge « SMS » ; totaux du tableau de bord à jour.
- [x] Ignorer, puis « Annuler » : la proposition revient.
- [x] Coller deux fois le même SMS : « Déjà connu ».
- [x] Téléphone en anglais : textes en anglais, rien ne déborde.
      → Revue faite sur le Pixel 8 Pro le 2026-11-30, mise à jour
      par-dessus la version 4.4, confirmée par l'utilisateur.

## 5. Conformité aux specs

- [x] Rien n'est enregistré sans un geste de l'utilisateur.
- [x] Texte brut effacé après la décision ; aucun SMS lu depuis
      l'appareil par l'app.
- [x] Aucune modification du schéma, aucune dépendance ajoutée.
- [x] Textes uniquement dans les ARB (FR, EN).
- [x] Décisions D1–D11 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
      → D5 (note des frais), D7 (feuille de catégories), D8/D10
      (`undoDecision` reçoit les transactions créées), D9 (messages du
      collage) et `CategoryRepository.activeByType` : notés dans
      requirements.md.
- [x] `specs/roadmap.md` à jour (4.5 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
