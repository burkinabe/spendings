# Étape 4.6 — Activation et permissions : exigences

Branche : `feat/sms-activation` · Roadmap : étape 4.6 · Date : 2026-12-01

## Contexte

Les étapes 4.2 à 4.5 savent analyser un SMS Orange Money ou Moov Money,
le garder en attente sans doublon et le faire valider dans la boîte
« À valider » — mais seulement si l'utilisateur **colle** le SMS. Avant de
lire les SMS automatiquement (4.7 réception, 4.8 import ponctuel), l'app
doit obtenir l'**accord explicite** de l'utilisateur.

La mission l'exige : « la lecture des SMS est optionnelle et **désactivée
par défaut** ; seuls les SMS des expéditeurs Mobile Money reconnus sont
analysés, sur l'appareil ». Google Play aussi : `READ_SMS` et
`RECEIVE_SMS` sont des permissions restreintes, demandées au moment
d'activer la fonctionnalité, après une explication (tech-stack).

Cette phase livre l'activation, la demande de permissions et le réglage
pour désactiver. **Aucun SMS n'est encore lu** : 4.7 et 4.8 s'appuieront
sur l'état « activé » livré ici.

## Périmètre

### Inclus

1. Réglage **« Mobile Money (SMS) »** dans l'écran Réglages, avec un
   interrupteur ; carte d'invitation dans la boîte « À valider ».
2. **Écran d'explication** avant toute demande de permission.
3. Demande de **`RECEIVE_SMS` et `READ_SMS`** (manifeste +
   `permission_handler`) ; refus, refus définitif, retrait ultérieur.
4. **Désactivation** depuis les Réglages.
5. Tout est **masqué sur iOS**.
6. Textes FR/EN, accessibilité, affichage à 360 dp.

### Exclus (phases suivantes)

- Réception des SMS, `BroadcastReceiver`, file native → 4.7.
- Lecture de la boîte SMS sur une période → 4.8.
- Déclaration Play Console et vidéo → 8.2 ; politique de confidentialité
  → 8.1.
- Écran d'accueil ou parcours de première ouverture.
- Suppression des propositions en attente à la désactivation.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | **Réglages** : tuile « Mobile Money (SMS) » avec un interrupteur et un sous-titre d'état : « Désactivé », « Activé — seuls les SMS Orange Money et Moov Money sont analysés, sur le téléphone », ou « Autorisation retirée » (D6). Allumer l'interrupteur ouvre l'écran d'explication (D3) ; l'éteindre désactive (D7). | Décision de l'utilisateur : le réglage durable vit dans les Réglages. |
| D2 | **Boîte « À valider »** : tant que la lecture n'est pas activée, une carte en tête de la boîte (au-dessus de la liste ou de l'état vide) : « Détecter automatiquement vos opérations Mobile Money » + bouton « Activer », qui ouvre le même écran d'explication. « Coller un SMS » reste disponible. | Décision de l'utilisateur : c'est là que la fonctionnalité sert. |
| D3 | **Écran d'explication** (route `/settings/mobile-money-sms`) : ce que fait la fonctionnalité ; ce qui est lu (uniquement les SMS des expéditeurs Mobile Money reconnus) ; que les SMS **ne quittent jamais le téléphone** et que le texte est effacé après la décision ; que rien n'est enregistré sans validation ; qu'on peut désactiver à tout moment. Boutons « Autoriser l'accès aux SMS » et « Plus tard ». La demande système n'apparaît qu'après « Autoriser ». | Mission (principes « SMS ne quittent jamais le téléphone », « l'utilisateur garde la main ») ; exigence Google Play d'une explication préalable. |
| D4 | **Permissions** : `RECEIVE_SMS` et `READ_SMS` déclarées dans `AndroidManifest.xml` (aucune autre permission SMS) ; demandées **ensemble** par `permission_handler` (`Permission.sms`). Accordées → réglage `mobile_money_sms_enabled = true` dans `app_meta`, retour à l'écran d'origine avec un SnackBar « Lecture des SMS activée ». | Décision de l'utilisateur ; tech-stack (`permission_handler`, `app_meta`). |
| D5 | **Refus** : le réglage reste désactivé, message « Sans accès aux SMS, la détection automatique est impossible. Vous pouvez toujours coller un SMS. » **Refus définitif** (`permanentlyDenied`) : dialogue expliquant d'autoriser depuis les réglages Android, bouton « Ouvrir les réglages » (`openAppSettings`). Au retour dans l'app, l'état est relu ; si la permission est alors accordée, l'activation se termine. | Décision de l'utilisateur : on guide sans insister. |
| D6 | **État effectif** = réglage activé **et** permission accordée. Il est relu au démarrage et au retour au premier plan (`AppLifecycleState.resumed`). Réglage activé mais permission retirée dans Android → tuile « Autorisation retirée », interrupteur éteint ; l'allumer redemande (D3–D5). Le réglage n'est jamais remis à `false` automatiquement. | L'utilisateur peut retirer la permission hors de l'app ; 4.7 ne doit lire que si les deux conditions sont vraies. |
| D7 | **Désactiver** : réglage à `false`, rien d'autre n'est supprimé (propositions en attente et transactions conservées). Un dialogue de confirmation explique que l'app n'analysera plus les SMS et qu'Android ne permet pas à l'app de retirer elle-même la permission, avec un bouton « Ouvrir les réglages Android » pour la retirer. | Décision de l'utilisateur ; une app Android ne peut pas révoquer ses propres permissions. |
| D8 | **iOS et autres plateformes** : tuile, carte et route absentes. Disponibilité donnée par un provider (`mobileMoneySmsAvailableProvider`, vrai seulement sur Android), surchargé dans les tests. | Mission : lecture des SMS interdite sur iOS. |
| D9 | **Code** : `SmsPermissionService` (interface : `status()`, `request()`, `openSettings()`) avec une implémentation `permission_handler` et un faux pour les tests ; `SettingsRepository.watchMobileMoneySmsEnabled` / `setMobileMoneySmsEnabled` ; `mobileMoneySmsStateProvider` (`unavailable`, `disabled`, `enabled`, `permissionRevoked`) que 4.7 utilisera. | Logique testable sans appareil ; un seul endroit pour l'état. |
| D10 | Textes uniquement dans les ARB (FR, EN) ; libellés d'accessibilité sur l'interrupteur, la carte et les boutons ; aucun débordement à 360 dp en FR et EN. | Règles du projet. |

## Contraintes héritées (mission et stack)

- Lecture des SMS optionnelle et **désactivée par défaut**.
- Permissions demandées **uniquement** à l'activation, après explication.
- Aucun SMS lu dans cette phase ; aucun texte de SMS ne quitte le
  téléphone.
- Aucune modification du schéma de la base (nouvelle clé dans
  `app_meta`).
- Une seule dépendance ajoutée : `permission_handler`.
- La déclaration de `READ_SMS` / `RECEIVE_SMS` bloquera toute publication
  Play hors test interne tant que le formulaire de 8.2 n'est pas rempli :
  sans effet sur l'installation par `adb`.

## Ajustements pendant l'implémentation

- **D4 / build Android** : `permission_handler` 13 (`permission_handler_android`)
  exige de compiler contre l'API 37 ; `compileSdk = 37` dans
  `android/app/build.gradle.kts`. `targetSdk` et `minSdk` restent ceux de
  Flutter : aucun changement de comportement sur l'appareil. La CI doit
  disposer de la plateforme 37 (téléchargée par Gradle si absente).
- **D3 / route** : `/mobile-money-sms`, route de **premier niveau** (pas
  `/settings/mobile-money-sms`) : poussée depuis la boîte « À valider »
  (onglet Transactions), une route de l'onglet Réglages changerait
  d'onglet sous l'écran. Hors Android, elle redirige vers les Réglages
  (D8). L'écran se ferme avec `true` une fois activé ; c'est l'appelant
  (tuile ou carte, groupe 4) qui affiche le SnackBar « Lecture des SMS
  activée ».
- **D7 / désactivation** : le dialogue n'a que « Annuler » et
  « Désactiver » (trois boutons s'empilent mal à 360 dp). Après la
  désactivation, le SnackBar « Lecture des SMS désactivée » porte l'action
  « Réglages Android », seulement si la permission est encore accordée.
  Le texte du dialogue explique qu'Android ne permet pas à l'app de
  retirer elle-même son accès.
- **D2 / carte** : affichée pour `disabled` et `permissionRevoked`, avec
  un texte propre au second (« … la détection automatique est en
  pause. »).
- **Revue sur le Pixel** : le premier APK installé n'enregistrait pas
  `permission_handler_android` (`.flutter-plugins-dependencies` local
  périmé) ; « Autoriser » levait `MissingPluginException` et l'écran
  restait bloqué, bouton grisé. Corrigé en reconstruisant après
  `flutter pub get` (la CI le fait toujours). L'écran affiche maintenant un
  message et réactive le bouton si la demande, la lecture ou l'ouverture
  des réglages échoue ; une lecture en échec compte comme « permission non
  accordée ».
- **iOS** : rien à configurer ; `permission_handler_apple` n'active aucune
  permission sans macro dans le `Podfile`, et la fonctionnalité est
  masquée sur iOS (D8).
