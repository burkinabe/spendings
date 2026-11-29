# Étape 2.2 — Enregistrer une dette ou une créance : validation

La branche `feat/record-debt` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 254 tests existants.
      → 274 tests verts sur copie propre le 2026-11-29.

## 2. Couverture attendue par les tests

- [x] **Migration** : v5 → v6 sur une base avec données ; tout est intact,
      table `debts` créée et vide ; schéma v6 exporté.
- [x] **Modèle et repository** : sens stocké en `i_owe` / `owed_to_me` ;
      ajout ; ordre de la liste ; personne supprimée → inconnue ; échéance
      avant la date refusée ; devise conservée ; `hasDebts`.
- [x] **Formulaire** : créance en XOF, dette en EUR ; personne créée sur
      place puis choisie ; personne manquante, montant invalide et
      échéance avant la date refusés ; échéance effacée.
- [x] **Onglet Dettes** : ordre, signes et couleurs, échéance affichée,
      état vide, messages ; suppression d'une personne liée refusée ;
      anglais.

## 3. Revue manuelle sur le Pixel 8 Pro

Installer avec `adb install -r` (données conservées : c'est aussi le test
réel de la migration v5 → v6).

- [x] Après la mise à jour, transactions, catégories et personnes sont
      intactes.
- [x] Onglet Dettes vide : « Ajouter une dette ou une créance » et
      « Personnes » fonctionnent.
- [x] Enregistrer « On me doit » 15 000 CFA à Ali, échéance dans un mois :
      « Créance enregistrée », ligne « +15 000 CFA » en vert avec
      l'échéance.
- [x] Enregistrer « Je dois » 20 € à une **nouvelle** personne créée depuis
      le formulaire : elle est choisie au retour, la ligne affiche
      « −20,00 € ».
- [x] Une échéance avant la date est refusée ; sans personne, refusé.
- [x] Supprimer Ali depuis l'écran Personnes : refusé avec le message ;
      une personne sans dette se supprime toujours.
- [x] Téléphone en anglais : écrans et messages en anglais.

## 4. Conformité aux specs

- [x] Aucun `double` ; aucune colonne de statut.
- [x] Aucune transaction créée par une dette.
- [x] Décisions D1–D11 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
