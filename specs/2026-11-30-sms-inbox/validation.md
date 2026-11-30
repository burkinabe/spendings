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

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les 659 tests existants (adaptés
      si besoin).

## 2. Couverture attendue par les tests

- [ ] **Validation** : envoi → dépense, réception → revenu, paiement et
      crédit → dépense ; montant, jour, note, source `sms`, référence
      corrects ; proposition `accepted` avec la transaction.
- [ ] **Frais** : dépense séparée dans « Frais Mobile Money » (ou son
      repli) quand il y en a, aucune sinon.
- [ ] **Dépôt / retrait** : seuls les frais sont créés ; sans frais,
      aucune transaction et proposition acceptée.
- [ ] **Catégorie suggérée** : par nature ; contrepartie déjà validée ;
      catégorie archivée ou supprimée → repli ; bon type toujours.
- [ ] **Annuler** : après validation, transactions supprimées et
      proposition `pending` ; après refus, proposition `pending`.
- [ ] **Atomicité** : aucune transaction créée si l'acceptation échoue.
- [ ] **Écran** : badge et compte ; cartes ; valider avec catégorie
      suggérée ou changée ; ignorer ; annuler ; état vide.
- [ ] **Coller un SMS** : SMS réel anonymisé → « Ajouté » ; deux fois →
      « Déjà connu » ; texte quelconque → « Non reconnu », rien stocké.
- [ ] **Accessibilité et langues** : libellés d'accessibilité ; anglais ;
      **360 dp** FR et EN avec une contrepartie longue, sans débordement.

## 3. Pull request et CI

- [ ] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests, build Android).

## 4. Revue manuelle sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller).

- [ ] Aucune donnée perdue après la mise à jour.
- [ ] Coller quelques SMS réels Orange Money et Moov Money : ils
      apparaissent dans « À valider » avec le bon montant, sens, frais et
      contrepartie ; le badge suit.
- [ ] Valider : la transaction (et les frais) apparaissent dans la liste
      avec le badge « SMS » ; totaux du tableau de bord à jour.
- [ ] Ignorer, puis « Annuler » : la proposition revient.
- [ ] Coller deux fois le même SMS : « Déjà connu ».
- [ ] Téléphone en anglais : textes en anglais, rien ne déborde.

## 5. Conformité aux specs

- [ ] Rien n'est enregistré sans un geste de l'utilisateur.
- [ ] Texte brut effacé après la décision ; aucun SMS lu depuis
      l'appareil par l'app.
- [ ] Aucune modification du schéma, aucune dépendance ajoutée.
- [ ] Textes uniquement dans les ARB (FR, EN).
- [ ] Décisions D1–D11 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
- [ ] `specs/roadmap.md` à jour (4.5 cochée, lien vers ce dossier).

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
