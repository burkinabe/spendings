# Étape 1.2 — Ajouter une dépense : validation

La branche `feat/add-expense` peut être fusionnée dans `main` quand **toutes**
les cases ci-dessous sont cochées.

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
- [x] Tous les tests passent, y compris les 79 tests existants.
      → 104 tests verts sur copie propre le 2026-11-28.

## 2. Couverture attendue par les tests

- [x] **Domaine** : `LocalDate` aller-retour `YYYY-MM-DD` ; un `Transaction` au
      montant nul ou négatif est refusé.
- [x] **Migration v2 → v3** : test généré complété ; catégories (y compris
      renommées) et `app_meta` conservées ; table `transactions` créée.
- [x] **Schéma** : `drift_schema_v3.json` versionné ; v1 et v2 inchangés.
- [x] **Repository** : tous les champs enregistrés (`source = manual`,
      `currency = XOF`, `deviceId`, `updatedAt`) ; note vide → `null` ;
      tri date puis `updatedAt` ; tombstones exclus ; le flux réémet après ajout.
- [x] **Formulaire** : saisie valide en 3 interactions ; erreurs affichées pour
      montant vide, invalide, nul, trop grand, et catégorie manquante ; rien
      n'est enregistré dans ces cas.
- [x] **Liste provisoire** : la dépense ajoutée apparaît en tête.
- [x] **Traductions** : aucun texte d'interface en dur ; FR et EN complets.

## 3. Revue manuelle sur le Pixel 8 Pro

Validée le 2026-11-28.

- [x] Onglet Transactions → « + » : le clavier numérique s'ouvre sur le montant.
- [x] Saisir `2 500`, toucher « Alimentation », Enregistrer : message
      « Dépense enregistrée », retour à l'onglet, la dépense (2 500 F CFA,
      Alimentation, aujourd'hui) est en tête de liste.
- [x] Choisir une date passée et une note : elles apparaissent correctement.
- [x] Enregistrer sans montant ou sans catégorie : message d'erreur, rien créé.
- [x] Fermer complètement puis rouvrir l'app : les dépenses sont toujours là.
- [x] Mise à jour depuis la version de `main` (base v2) : démarrage sans
      erreur, catégories intactes. *Validé par le test de migration v2 → v3 ;
      sur le Pixel, `flutter install` a désinstallé l'ancienne version (base
      neuve), donc la mise à jour avec données n'y a pas été rejouée.*
- [x] Téléphone en anglais : écran et messages en anglais.
- [x] Lisible en thème clair et sombre.

## 4. Conformité aux specs

- [x] Aucun `double` dans le calcul ou le stockage des montants.
- [x] Aucune donnée envoyée hors de l'appareil.
- [x] Décisions D1–D11 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
