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

- [x] Formatage conforme, analyse sans aucun problème.
- [x] Tous les tests Dart passent, y compris les 768 tests existants
      (adaptés si besoin).
      → 809 tests verts sur copie propre le 2026-12-01 (768 existants,
      non modifiés, + 41 nouveaux).
- [x] Tests unitaires Kotlin verts, y compris les 19 existants.
      → 30 tests (19 existants + 11 sur les pages) au commit final.
- [x] Build Android debug réussi après `flutter pub get` (plugins
      enregistrés).
      → Dans le dépôt de travail au commit final (sur la copie propre, le
      téléchargement de sqlite3 depuis GitHub reste bloqué localement).

## 2. Couverture attendue par les tests

- [x] **Page native** : seuls les expéditeurs Mobile Money retenus ;
      limite ; curseur `(date, _id)` ; page vide ; fin de période.
- [x] **Import** : ajoutées, déjà connues (dont opérations déjà validées
      ou ignorées), non reconnues ; plusieurs pages ; réimport → aucune
      ajoutée.
- [x] **Annulation** : arrêt, ce qui est importé reste ; **erreur de
      lecture** : message, rien de perdu.
- [x] **Période** : 7 jours, 30 jours, 3 mois, dates ; jours entiers ;
      12 mois au plus ; pas de futur.
- [x] **Écrans** : accès seulement si `enabled` ; progression ;
      résultat et « Voir » ; proposition après activation (Importer,
      Plus tard) ; rien hors Android.
- [x] **Accessibilité et langues** : libellés ; anglais ; **360 dp** FR
      et EN sans débordement.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [x] CI verte sur la pull request (analyse, tests Dart, tests Kotlin,
      build Android).
      → Verte le 2026-12-01 sur `6340766` ; `:app:testDebugUnitTest` bien
      exécutée (build iOS ignoré).

## 4. Revue sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller, APK reconstruit après
`flutter pub get`).

- [x] Aucune donnée perdue après la mise à jour.
- [x] **30 jours** : les propositions correspondent aux SMS Orange Money
      et Moov Money visibles dans Messages sur cette période (montant,
      sens, frais, contrepartie) ; aucune pour les opérations déjà
      validées ou ignorées en 4.7 (comptées « déjà connues »).
- [x] **3 mois** : les SMS plus anciens s'ajoutent, ceux des 30 jours sont
      « déjà connus ».
- [x] **Réimport** de la même période : « 0 ajoutée ».
- [x] **Annuler** pendant un import : arrêt propre, ce qui est importé
      reste.
- [x] **Proposition après activation** : désactiver puis réactiver la
      lecture → le dialogue apparaît ; « Plus tard » ne fait rien.
- [x] Téléphone en anglais, 360 dp (taille d'affichage maximale) : rien ne
      déborde.
      → Revue faite sur le Pixel 8 Pro le 2026-12-01, mise à jour
      par-dessus la version 4.7, confirmée par l'utilisateur.

## 5. Conformité aux specs

- [x] Seule la boîte de réception est lue, seulement si l'état est
      `enabled` ; aucun SMS d'un autre expéditeur ne sort du code natif.
- [x] Aucune transaction créée sans validation ; SMS non reconnus jamais
      stockés ; rien de journalisé.
- [x] Aucune modification du schéma, aucune permission ni dépendance Dart
      ajoutée.
- [x] Textes uniquement dans les ARB (FR, EN).
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
      → D2 (route de premier niveau, `?start=now`, annulation en quittant
      l'écran) et D6 (« Voir » seulement si une opération est ajoutée) :
      notés dans requirements.md.
- [x] `specs/roadmap.md` à jour (4.8 cochée, lien vers ce dossier).

## 6. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
