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
- [x] CI verte sur la pull request (analyse, tests Dart, tests Kotlin,
      build Android).
      → Verte le 2026-12-01 ; `:app:testDebugUnitTest` bien exécutée
      dans le job Android (build iOS ignoré).

## 4. Revue sur appareil (remplace la revue sur émulateur)

Aucun émulateur Android n'est installé sur le poste ; décision de
l'utilisateur le 2026-12-01 : faire ces vérifications sur le Pixel 8 Pro.
Le SMS long et le doublon dépendent de vraies opérations (un vrai SMS ne
se renvoie pas) : ils restent couverts par les tests automatiques
(`SmsPartsTest`, `mobile_money_sms_sync_test.dart`) et non vérifiés sur
appareil.

- [x] **App ouverte** sur « À valider » : la proposition apparaît en
      quelques secondes, badge à jour.
- [x] **App tuée** (balayée des récentes) : la proposition est là à
      l'ouverture.
      → Ces deux points : vraie opération sur le Pixel, section 5.
- [x] **Autre expéditeur** (SMS ordinaire reçu, app en arrière-plan) :
      rien dans « À valider », file `no_backup/` vide.
      → SMS ordinaire reçu le 2026-12-01, app en arrière-plan, récepteur
      actif : file inchangée (vide), rien dans « À valider ».
- [x] **Lecture désactivée** : récepteur absent de
      `query-receivers`, file vide ; réactivée → récepteur de retour.
      → Désactivée : récepteur dans `disabledComponents`, file vide ;
      réactivée : de retour dans `enabledComponents` et `query-receivers`.

## 5. Revue sur le Pixel 8 Pro

**Mise à jour par-dessus** la version installée, avec les vraies données
(`adb install -r`, sans désinstaller, APK reconstruit après
`flutter pub get`).

- [x] Aucune donnée perdue après la mise à jour ; la lecture reste dans
      l'état choisi en 4.6.
      → Confirmé par l'utilisateur le 2026-12-01 (mise à jour par-dessus la
      version 4.6) ; lecture restée activée, récepteur activé à
      l'ouverture.
- [x] **Une vraie petite opération** Orange Money ou Moov Money reçue
      (app fermée ou en arrière-plan) : la proposition apparaît dans
      « À valider » avec le bon montant, sens, frais et contrepartie ;
      validée, elle apparaît dans la liste avec le badge « SMS ».
      → Confirmé par l'utilisateur sur le Pixel 8 Pro le 2026-12-01 (app
      ouverte puis app fermée) ; récepteur activé à l'ouverture, file
      `no_backup/` vide après traitement, aucune erreur dans le journal.
- [x] Désactiver la lecture dans les Réglages : le composant est
      désactivé (`adb shell pm query-receivers` ou `dumpsys package`).
      → `disabledComponents` contient `MobileMoneySmsReceiver` après la
      désactivation (12:28:14), absent de `query-receivers`, file vide.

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
