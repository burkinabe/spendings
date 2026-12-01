# Étape 4.8 — Import ponctuel des anciens SMS : validation

La branche `feat/sms-history-import` peut être fusionnée dans `main` quand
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

```powershell
flutter build apk --debug
```

```powershell
cd android; .\gradlew.bat testDebugUnitTest; cd ..
```

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests Dart passent, y compris les 768 tests existants
      (adaptés si besoin).
- [ ] Tests unitaires Kotlin verts, y compris les 19 existants.
- [ ] Build Android debug réussi après `flutter pub get` (plugins
      enregistrés).

## 2. Couverture attendue par les tests

- [ ] **Page native** : seuls les expéditeurs Mobile Money retenus ;
      limite ; curseur `(date, _id)` ; page vide ; fin de période.
- [ ] **Import** : ajoutées, déjà connues (dont opérations déjà validées
      ou ignorées), non reconnues ; plusieurs pages ; réimport → aucune
      ajoutée.
- [ ] **Annulation** : arrêt, ce qui est importé reste ; **erreur de
      lecture** : message, rien de perdu.
- [ ] **Période** : 7 jours, 30 jours, 3 mois, dates ; jours entiers ;
      12 mois au plus ; pas de futur.
- [ ] **Écrans** : accès seulement si `enabled` ; progression ;
      résultat et « Voir » ; proposition après activation (Importer,
      Plus tard) ; rien hors Android.
- [ ] **Accessibilité et langues** : libellés ; anglais ; **360 dp** FR
      et EN sans débordement.

## 3. Pull request et CI

- [ ] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests Dart, tests Kotlin,
      build Android).

## 4. Revue sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller, APK reconstruit après
`flutter pub get`).

- [ ] Aucune donnée perdue après la mise à jour.
- [ ] **30 jours** : les propositions correspondent aux SMS Orange Money
      et Moov Money visibles dans Messages sur cette période (montant,
      sens, frais, contrepartie) ; aucune pour les opérations déjà
      validées ou ignorées en 4.7 (comptées « déjà connues »).
- [ ] **3 mois** : les SMS plus anciens s'ajoutent, ceux des 30 jours sont
      « déjà connus ».
- [ ] **Réimport** de la même période : « 0 ajoutée ».
- [ ] **Annuler** pendant un import : arrêt propre, ce qui est importé
      reste.
- [ ] **Proposition après activation** : désactiver puis réactiver la
      lecture → le dialogue apparaît ; « Plus tard » ne fait rien.
- [ ] Téléphone en anglais, 360 dp (taille d'affichage maximale) : rien ne
      déborde.

## 5. Conformité aux specs

- [ ] Seule la boîte de réception est lue, seulement si l'état est
      `enabled` ; aucun SMS d'un autre expéditeur ne sort du code natif.
- [ ] Aucune transaction créée sans validation ; SMS non reconnus jamais
      stockés ; rien de journalisé.
- [ ] Aucune modification du schéma, aucune permission ni dépendance Dart
      ajoutée.
- [ ] Textes uniquement dans les ARB (FR, EN).
- [ ] Décisions D1–D10 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
- [ ] `specs/roadmap.md` à jour (4.8 cochée, lien vers ce dossier).

## 6. Fusion

- [ ] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
