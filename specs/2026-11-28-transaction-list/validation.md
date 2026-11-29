# Étape 1.3 — Liste des transactions : validation

La branche `feat/transaction-list` peut être fusionnée dans `main` quand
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
- [x] Tous les tests passent, y compris les 104 tests existants (hors ceux de
      la liste provisoire, remplacés).
      → 131 tests verts sur copie propre le 2026-11-28.

## 2. Couverture attendue par les tests

- [x] **Regroupement** : groupes dans l'ordre, ordre interne conservé, jour
      coupé par la pagination regroupé correctement.
- [x] **Libellés** : Aujourd'hui, Hier, jour de la même année, autre année ;
      FR et EN.
- [x] **Ordre** : total et stable (date, `updatedAt`, `id`), sans doublon ni
      trou entre deux pages.
- [x] **Totaux** : calculés en SQL, exacts même quand une page coupe un jour ;
      revenus positifs, dépenses négatives ; une ligne par devise ;
      tombstones exclus.
- [x] **Pagination** : 100 au départ, +100 à l'approche du bas, arrêt en fin
      de données ; un ajout réémet sans réinitialiser la limite.
- [x] **Écran** : en-têtes collants, ligne « Catégorie inconnue » si besoin,
      dépense ajoutée visible sous « Aujourd'hui », anglais.
- [x] **Démo** : génération déterministe et idempotente ; suppression limitée
      aux données de démo ; section absente hors debug.

## 3. Revue manuelle sur le Pixel 8 Pro

- [x] Réglages → Développement → « Générer des données de démo » : message
      de fin ; l'onglet Transactions montre des jours groupés sur 6 mois.
- [x] En-têtes : « Aujourd'hui », « Hier », puis dates ; le total du jour est
      juste sur 2 ou 3 jours vérifiés à la main.
- [x] En faisant défiler, l'en-tête du jour reste collé en haut.
- [x] Défilement fluide jusqu'à la dernière dépense (6 mois en arrière),
      sans saut ni doublon.
- [x] Ajouter une dépense : elle apparaît sous « Aujourd'hui » et le total du
      jour se met à jour.
- [x] « Supprimer les données de démo » (après confirmation) : seules les
      dépenses saisies à la main restent.
- [x] Téléphone en anglais : « Today », « Yesterday », dates en anglais.
- [x] Lisible en thème clair et sombre.
- [x] Mise à jour depuis la version de `main` avec `adb install -r` (données
      conservées) : les dépenses existantes apparaissent groupées.

## 4. Conformité aux specs

- [x] Aucun `double` dans le calcul des totaux.
- [ ] Section Développement absente d'un build `--release`.
- [x] Décisions D1–D11 de [requirements.md](requirements.md) respectées (ou
      modification notée dans ce dossier).
- [x] `docs/database.md` et `specs/roadmap.md` à jour.

## 5. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Une fois le dépôt GitHub créé : CI verte sur la pull request.
