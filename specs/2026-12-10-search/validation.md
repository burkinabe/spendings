# Étape 7.1 — Recherche : validation

La branche `feat/search` peut être fusionnée dans `main` quand **toutes** les
cases ci-dessous sont cochées.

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

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Moteur de correspondance (tests)

- [ ] Insensible à la casse et aux accents (« cafe » trouve « Café »).
- [ ] Tous les mots requis, dans n'importe quel ordre ; un mot absent écarte.
- [ ] Requête vide ou d'espaces : aucun résultat, aucune erreur.
- [ ] Montants : « 5000 » trouve 5 000 F ; « 12,50 » et « 12.50 » trouvent
      12,50 EUR ; la devise se cherche par son code.

## 3. Données et regroupement (tests)

- [ ] Transactions trouvées par note, catégorie (traduite pour une catégorie
      par défaut, en FR et en EN), montant, devise.
- [ ] Dettes trouvées par note, personne, montant, et par la note ou le
      montant d'un remboursement.
- [ ] Personnes trouvées par nom et téléphone.
- [ ] Lignes supprimées jamais trouvées ; catégories archivées trouvées.
- [ ] 50 lignes au plus par groupe, total exact dans le titre, tris attendus.
- [ ] Aucune requête SQL par frappe ; la requête n'est ni stockée ni
      journalisée.

## 4. Interface (tests de widgets)

- [ ] Loupe présente dans les quatre onglets ; l'écran s'ouvre hors barre de
      navigation, champ focalisé.
- [ ] Texte d'aide avant saisie ; « Aucun résultat » sans correspondance.
- [ ] Chaque type de résultat ouvre le bon écran ; retour à la recherche
      rafraîchie.
- [ ] Mention « Précisez votre recherche » au-delà de 50 lignes.
- [ ] Textes FR et EN ; requête effacée à la réouverture.

## 5. Essai réel sur le Pixel

- [ ] Transaction trouvée par un mot de sa note sans accent, par sa catégorie
      et par son montant.
- [ ] Dette trouvée par le nom de la personne et par la note d'un
      remboursement ; personne trouvée par son téléphone.
- [ ] Chaque résultat ouvre le bon écran ; une ligne supprimée disparaît de
      la recherche.

## 6. Confidentialité et périmètre

- [ ] Aucune donnée, requête ni jeton journalisé ou envoyé ; aucune table,
      migration ni changement du format du snapshot.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 7. Finalisation

- [ ] `specs/roadmap.md` : 7.1 cochée avec le lien vers `2026-12-10-search`.
- [ ] Pull request ouverte, CI verte.
