# Étape 7.4 — Multi-devises : validation

La branche `feat/multi-currency` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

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
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Calcul (tests)

- [x] Répartition et évolution calculées dans la devise reçue ; les autres
      devises sont ignorées, jamais additionnées.
- [x] Devises proposées : celles présentes, devise par défaut d'abord, les
      autres par code.
- [x] Devise effective : choix conservé s'il est proposé, sinon devise par
      défaut, sinon première, sinon devise par défaut.

## 3. Choix de la devise (tests)

- [x] Bascule des deux graphiques ; choix conservé en changeant de mois tant
      que la devise est proposée, repli sinon.
- [x] Devise par défaut sans donnée : le graphique s'affiche dans la première
      devise présente.
- [x] Choix non stocké : aucune écriture dans `app_meta`.

## 4. Interface (tests de widgets)

- [x] Rangée de puces visible à partir de deux devises, masquée avec une
      seule ; Accueil inchangé dans ce cas.
- [x] Titres avec le code de la devise ; plus de mention « non incluses ».
- [x] Textes FR et EN, libellé d'accessibilité.

## 5. Essai réel sur le Pixel

- [ ] Avec deux devises : rangée visible, les deux graphiques changent de
      devise, montants et pourcentages corrects.
- [ ] Choix conservé en changeant de mois ; devise par défaut au lancement
      suivant.
- [ ] Avec une seule devise : aucune rangée.

## 6. Confidentialité et périmètre

- [x] Aucune donnée journalisée ou envoyée ; aucune table, migration ni
      changement du format du snapshot ; aucune conversion ni accès réseau.
- [x] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 7. Finalisation

- [x] `specs/roadmap.md` : 7.4 cochée avec le lien vers `2026-12-13-multi-currency`.
- [ ] Pull request ouverte, CI verte.
