# Étape 4.7 — Réception en temps réel : validation

La branche `feat/sms-receiver` peut être fusionnée dans `main` quand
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
- [x] Tous les tests Dart passent, y compris les 747 tests existants
      (adaptés si besoin).
      → 768 tests verts sur copie propre le 2026-12-01 (747 existants,
      non modifiés, + 21 nouveaux).
- [x] Tests unitaires Kotlin verts.
      → 19 tests (filtre 3, réassemblage 5, file 11) au commit final.
- [x] Build Android debug réussi ; `GeneratedPluginRegistrant` et le canal
      `spendings/mobile_money_sms` présents (leçon de 4.6 : reconstruire
      après `flutter pub get`).
      → Dans le dépôt de travail au commit final (sur la copie propre, le
      téléchargement de sqlite3 depuis GitHub reste bloqué localement) ;
      récepteur `enabled="false"` vérifié dans le manifeste fusionné.

## 2. Couverture attendue par les tests

- [x] **Filtre** : mêmes expéditeurs acceptés et refusés en Kotlin et en
      Dart (`OrangeMoney`, `Orange Money`, `MOOV MONEY`… ; numéros et
      autres noms refusés).
- [x] **File** : ajout, lecture, acquittement partiel, vidage, limite de
      500, ligne illisible ignorée sans perdre les autres.
- [x] **Traitement** : chaque entrée importée puis acquittée ; doublon et
      SMS non reconnu acquittés sans proposition ; erreur d'import →
      entrée gardée.
- [x] **État** : rien traité ni activé hors `enabled` ; composant activé
      et désactivé avec l'état ; désactivation ou permission retirée →
      file vidée, propositions conservées.
- [x] **Déclencheurs** : démarrage, retour au premier plan, événement ;
      pas de double traitement.
- [x] **Hors Android** : aucun appel au canal.

## 3. Pull request et CI

- [x] Branche poussée, pull request ouverte vers `main`.
- [ ] CI verte sur la pull request (analyse, tests Dart, tests Kotlin,
      build Android).

## 4. Revue sur émulateur

Émulateur Android (API 34 ou plus), app installée, lecture activée.
SMS injectés depuis la console de l'émulateur avec le texte d'une fixture
anonymisée (`test/fixtures/sms/`) :

```powershell
adb emu sms send OrangeMoney "<texte de la fixture>"
```

Vérifier d'abord que l'émulateur accepte un expéditeur alphanumérique ;
sinon, le noter ici et s'appuyer sur la section 5 pour ce point.

- [ ] **App ouverte** sur « À valider » : la proposition apparaît en
      quelques secondes, badge à jour.
- [ ] **App en arrière-plan** : la proposition est là au retour.
- [ ] **App tuée** (balayée des récentes) : la proposition est là à
      l'ouverture.
- [ ] **SMS long** (2 parties) : une seule proposition, montant correct.
- [ ] **Même SMS deux fois** : une seule proposition.
- [ ] **Autre expéditeur** (numéro, autre nom) : rien dans la boîte, rien
      dans la file.
- [ ] **Lecture désactivée** : SMS injecté → rien ; réactivée → toujours
      rien pour ce SMS (il n'a jamais été vu).

## 5. Revue sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller, APK reconstruit après
`flutter pub get`).

- [ ] Aucune donnée perdue après la mise à jour ; la lecture reste dans
      l'état choisi en 4.6.
- [ ] **Une vraie petite opération** Orange Money ou Moov Money reçue
      (app fermée ou en arrière-plan) : la proposition apparaît dans
      « À valider » avec le bon montant, sens, frais et contrepartie ;
      validée, elle apparaît dans la liste avec le badge « SMS ».
- [ ] Désactiver la lecture dans les Réglages : le composant est
      désactivé (`adb shell pm query-receivers` ou `dumpsys package`).

## 6. Conformité aux specs

- [x] Aucun SMS d'un autre expéditeur stocké ni journalisé.
- [x] File dans `noBackupFilesDir`, jamais synchronisée ; vidée à la
      désactivation.
- [x] Aucune transaction créée sans validation.
- [x] Aucune modification du schéma, aucune permission ni dépendance Dart
      ajoutée.
- [x] Décisions D1–D10 de [requirements.md](requirements.md) respectées
      (ou modification notée dans ce dossier).
- [x] `specs/roadmap.md` à jour (4.7 cochée, lien vers ce dossier).

## 7. Fusion

- [x] Commits clairs sur la branche, arbre de travail propre.
- [ ] Pull request fusionnée dans `main`, branche supprimée.
