# Étape 4.6 — Activation et permissions : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Dépendance et manifeste

1.1. ✅ Ajouter `permission_handler` à `pubspec.yaml` (D4).
1.2. ✅ Déclarer `RECEIVE_SMS` et `READ_SMS` dans
     `android/app/src/main/AndroidManifest.xml`, rien d'autre (D4).
1.3. ✅ Vérifier que `flutter build apk --debug` passe (minSdk 23, version
     de Kotlin/Gradle compatible) — `compileSdk` passé à 37 (voir
     ajustements dans requirements.md).

## 2. État et réglage

2.1. ✅ `SettingsRepository` : clé `mobile_money_sms_enabled`,
     `watchMobileMoneySmsEnabled` (faux si absente ou illisible) et
     `setMobileMoneySmsEnabled` (D4, D7).
2.2. ✅ `SmsPermissionService` : interface, implémentation
     `permission_handler`, provider ; faux service pour les tests (D9).
2.3. ✅ `mobileMoneySmsAvailableProvider` (Android seulement) et
     `mobileMoneySmsStateProvider` combinant disponibilité, réglage et
     permission, relu au retour au premier plan (D6, D8, D9).
2.4. ✅ Tests : réglage par défaut, écriture, valeur illisible ; les quatre
     états ; permission retirée sans toucher au réglage.

## 3. Écran d'explication et activation

3.1. ✅ Route `/mobile-money-sms` (premier niveau, voir ajustements) et
     écran d'explication (D3).
3.2. ✅ Activation : demande, accord → réglage + SnackBar ; refus →
     message ; refus définitif → dialogue « Ouvrir les réglages » ; relecture
     au retour (D4, D5).

## 4. Points d'entrée et désactivation

4.1. ✅ Tuile « Mobile Money (SMS) » dans les Réglages : interrupteur et
     sous-titre d'état (D1, D6).
4.2. ✅ Désactivation : dialogue de confirmation, réglage à `false`, action
     « Ouvrir les réglages Android » (D7).
4.3. ✅ Carte « Activer » en tête de la boîte « À valider » tant que l'état
     n'est pas `enabled` (D2).
4.4. ✅ Rien de tout cela hors Android (D8).

## 5. Textes et tests d'écran

5.1. ✅ Textes FR/EN (ARB) et libellés d'accessibilité (D10).
5.2. ✅ Tests de widget (faux service, plateforme surchargée) : tuile dans
     chaque état ; activer depuis les Réglages et depuis la boîte ; accord,
     refus, refus définitif ; « Plus tard » ne demande rien ; désactiver ;
     permission retirée ; rien sur iOS ; anglais ; **360 dp** FR et EN.

## 6. Finalisation

6.1. ✅ Cocher l'étape 4.6 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
6.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md) (dont la revue sur le Pixel), puis
     fusionner la PR dans `main`.
