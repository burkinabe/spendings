# Étape 4.7 — Réception en temps réel : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts
(et `./gradlew testDebugUnitTest` dès le groupe 1).

## 1. File et filtre natifs (Kotlin)

1.1. ✅ Filtre des expéditeurs `isMobileMoneySender` (D2).
1.2. ✅ `SmsQueue` : fichier JSON Lines dans `noBackupFilesDir`, ajout,
     lecture, acquittement, vidage, limite de 500, lignes illisibles
     ignorées (D3).
1.3. ✅ Tests unitaires JVM (`android/app/src/test`) : filtre (mêmes
     expéditeurs que les tests Dart) et file.
1.4. ✅ Job Android de la CI : `./gradlew testDebugUnitTest` (D10).

## 2. Récepteur et canal (Kotlin)

2.1. ✅ `MobileMoneySmsReceiver` : parties regroupées par expéditeur et
     concaténées, filtre, ajout à la file, événement si l'app tourne (D1,
     D2).
2.2. ✅ Déclaration dans le manifeste, `enabled="false"`, permission
     `BROADCAST_SMS` (D1).
2.3. ✅ `MethodChannel` et `EventChannel`, enregistrés dans
     `MainActivity.configureFlutterEngine` ; activation du composant (D4,
     D6).
2.4. ✅ `flutter build apk --debug` vert.

## 3. Côté Dart

3.1. ✅ `NativeSmsChannel` : interface, implémentation par canaux, faux pour
     les tests (D4, D9).
3.2. ✅ `MobileMoneySmsSync` : traitement de la file, acquittement, erreurs,
     un seul traitement à la fois (D5).
3.3. ✅ Synchronisation du composant avec l'état 4.6 ; désactivation → file
     vidée (D6, D7).
3.4. ✅ Déclencheurs : démarrage, retour au premier plan, événement ;
     branchement à la racine de l'app, seulement sur Android (D5, D9).
3.5. ✅ Tests : chaque entrée importée puis acquittée ; doublon et SMS non
     reconnu acquittés ; erreur → entrée gardée ; rien quand l'état n'est
     pas `enabled` ; composant suivi l'état ; désactivation vide la file ;
     événement → traitement ; deux déclencheurs rapprochés → pas de double
     traitement ; badge « À valider » mis à jour (test de widget).

## 4. Finalisation

4.1. ✅ Cocher l'étape 4.7 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md) (émulateur puis Pixel), puis fusionner
     la PR dans `main`.
