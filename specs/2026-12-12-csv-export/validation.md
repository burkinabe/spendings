# Étape 7.3 — Export CSV : validation

La branche `feat/csv-export` peut être fusionnée dans `main` quand **toutes**
les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
```

```powershell
flutter gen-l10n
```

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
```

```powershell
flutter analyze
```

```powershell
flutter test
```

```powershell
flutter build apk --debug
```

- [x] Formatage conforme, analyse sans aucun problème.
- [x] Tous les tests passent, y compris les existants.
- [x] La CI GitHub Actions est verte sur la branche.

## 2. Écriture CSV (tests)

- [x] Séparateur `;`, fin de ligne `\r\n`, BOM UTF-8, guillemets doublés,
      cellules à `;`, `"` ou saut de ligne entre guillemets.
- [x] Une note commençant par `=`, `+`, `-`, `@`, tabulation ou retour
      chariot reçoit une apostrophe ; un montant n'est jamais modifié.
- [x] Montants : 5000 XOF → `5000`, 1250 EUR → `12,50`, devises à 0, 2 et 3
      décimales, valeur absolue, aucun séparateur de milliers.

## 3. Données et fichiers (tests)

- [x] Trois tableaux avec les colonnes et l'ordre de D2, en FR et en EN.
- [x] Lignes supprimées exclues ; catégories archivées et dettes soldées
      incluses ; catégorie par défaut traduite ; personne absente = cellule
      vide.
- [x] Statut de la dette au jour de l'export ; reste = montant - remboursé.
- [x] Base vide : rien à exporter ; fichier sans ligne non partagé.
- [x] Fichiers supprimés si la feuille est fermée ou en cas d'erreur ;
      sinon conservés jusqu'au prochain export ou lancement, qui les
      nettoient.

## 4. Interface (tests de widgets)

- [x] Tuile dans les Réglages ; un toucher partage les fichiers attendus.
- [x] Base vide : message « Rien à exporter », aucun partage ; erreur :
      message générique.
- [x] Textes FR et EN.

## 5. Essai réel sur le Pixel

- [x] Export, enregistrement des fichiers et ouverture dans un tableur :
      accents, colonnes et montants à virgule corrects.
- [x] Note commençant par `=` affichée comme du texte, jamais calculée.
- [x] Aucun fichier résiduel dans le dossier de l'app après le prochain
      export ou le prochain lancement.

## 6. Confidentialité et périmètre

- [x] Aucune donnée, nom ou montant journalisé ; aucune table, migration ni
      changement du format du snapshot ; aucun envoi réseau par l'export.
- [x] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 7. Finalisation

- [x] `specs/roadmap.md` : 7.3 cochée avec le lien vers `2026-12-12-csv-export`.
- [x] Pull request ouverte, CI verte.
