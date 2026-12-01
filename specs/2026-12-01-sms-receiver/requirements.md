# Étape 4.7 — Réception en temps réel : exigences

Branche : `feat/sms-receiver` · Roadmap : étape 4.7 · Date : 2026-12-01

## Contexte

Depuis 4.6, l'utilisateur peut activer la lecture des SMS Mobile Money
après une explication, et l'app sait si elle en a le droit
(`mobileMoneySmsStateProvider`, `canReadSms`). Mais aucun SMS n'est encore
lu : les propositions n'arrivent dans « À valider » que si l'utilisateur
**colle** le SMS (4.5).

Cette phase tient la promesse de la mission : « sur Android, une
transaction Mobile Money apparaît dans « À valider » quelques secondes après
la réception du SMS, sans doublon ». Le tech-stack fixe l'architecture : un
`BroadcastReceiver` Kotlin **minimal** sur `SMS_RECEIVED`, qui ne garde que
les expéditeurs Mobile Money connus et les met en **file** (stockage privé
de l'app) pour qu'ils soient traités même si l'app était fermée ; toute la
logique métier reste en Dart (parseurs, `importSms`, dédoublonnage).

## Périmètre

### Inclus

1. `BroadcastReceiver` Kotlin sur `SMS_RECEIVED`, filtre des expéditeurs,
   SMS en plusieurs parties réassemblés.
2. **File native** dans le stockage privé de l'app, exclue des sauvegardes
   Android.
3. **Canal** Dart ↔ Kotlin : activer/désactiver le récepteur, lire et
   acquitter la file, être prévenu d'un nouveau SMS quand l'app tourne.
4. **Traitement** de la file en Dart : au démarrage, au retour au premier
   plan et aussitôt qu'un SMS arrive si l'app est ouverte.
5. Récepteur **actif seulement** quand l'état 4.6 est `enabled`.
6. Tests Dart (canal simulé) et tests unitaires Kotlin (file, filtre).

### Exclus (phases suivantes ou plus tard)

- Lecture des anciens SMS (`READ_SMS`, `content://sms/inbox`) → 4.8.
- **Notification** à l'arrivée d'un SMS : la file suffit, le badge
  « À valider » le montre à l'ouverture (décision de l'utilisateur).
- Traitement en arrière-plan sans ouvrir l'app (moteur Flutter sans
  interface, WorkManager).
- Nouveaux opérateurs ou pays → 7.7.
- Synchronisation Drive (la file et `sms_imports` restent locales).

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | **Récepteur** `MobileMoneySmsReceiver` déclaré dans le manifeste sur `android.provider.Telephony.SMS_RECEIVED`, `android:permission="android.permission.BROADCAST_SMS"` (seul le système peut l'appeler), `android:exported="true"`, **`android:enabled="false"`** par défaut. Il lit les parties avec `Telephony.Sms.Intents.getMessagesFromIntent`, les **regroupe par expéditeur** et concatène les corps dans l'ordre (SMS longs en plusieurs parties). Date de réception = horodatage de la première partie. Aucune logique métier en Kotlin. | Tech-stack ; un SMS Mobile Money long arrive souvent en 2 parties. |
| D2 | **Filtre des expéditeurs** en Kotlin, même règle qu'en Dart : espaces retirés, minuscules, égal à `orangemoney` ou `moovmoney`. Tout autre SMS est **ignoré sur-le-champ** : ni stocké, ni journalisé. Ce filtre n'est qu'un premier tri : Dart refiltre et analyse (`parseMobileMoneySms`). La liste Kotlin et la liste Dart sont gardées identiques (test de chaque côté avec les mêmes expéditeurs). | Mission : seuls les SMS des expéditeurs reconnus sont analysés. |
| D3 | **File native** : un fichier JSON Lines `mobile_money_sms_queue.jsonl` dans `Context.noBackupFilesDir` (privé, **exclu de la sauvegarde automatique Android**). Une ligne par SMS : `id` (UUID), `sender`, `body`, `receivedAt` (ms UTC). Écriture synchronisée (verrou), en ajout ; au plus **500** entrées (les plus anciennes sont abandonnées au-delà). Jamais de texte SMS dans les journaux (`Log`). | Survit à la fermeture de l'app ; le texte brut ne part ni vers Drive ni vers la sauvegarde Google. |
| D4 | **Canal** `spendings/mobile_money_sms` (`MethodChannel`) : `setReceiverEnabled(bool)` (via `PackageManager.setComponentEnabledSetting`, `DONT_KILL_APP`), `isReceiverEnabled()`, `pending()` → liste des entrées, `acknowledge(ids)` → retire ces entrées, `clear()`. `EventChannel` `spendings/mobile_money_sms/events` : un événement sans contenu quand une entrée est ajoutée et que l'app tourne. Branché dans `MainActivity.configureFlutterEngine`. | Petit, contrôlé, testable ; le texte ne transite que par `pending()`. |
| D5 | **Traitement en Dart** (`MobileMoneySmsSync`) : lit `pending()`, appelle `importSms(sender, body, receivedAt)` pour chaque entrée, puis `acknowledge` des entrées traitées (importées, doublons **et** non reconnues). Si `importSms` lève une erreur, l'entrée reste dans la file pour la fois suivante. Déclencheurs : démarrage de l'app, retour au premier plan, événement du canal. Un seul traitement à la fois ; un déclencheur pendant un traitement en relance un à la fin. | « Quelques secondes » si l'app est ouverte (décision de l'utilisateur) ; rien de perdu si l'app est fermée ; le dédoublonnage de 4.4 rend le retraitement sans danger. |
| D6 | **Interrupteur** : le composant est activé si et seulement si l'état 4.6 est `enabled`. Dart synchronise le composant à chaque changement d'état et au démarrage. Désactivé, Android ne réveille pas l'app : aucun SMS n'est vu. Le traitement de la file n'a lieu que si l'état est `enabled`. | Décision de l'utilisateur ; respecte « désactivée par défaut » sans copie du réglage côté natif. |
| D7 | **Désactivation** (réglage éteint ou permission retirée) : composant désactivé **et file vidée** (`clear()`) ; les propositions déjà dans « À valider » restent. | Le texte des SMS non encore traités ne reste pas sur l'appareil après le retrait du consentement. |
| D8 | **Pas de notification** : rien ne signale l'arrivée d'un SMS hors de l'app ; à l'ouverture, la file est traitée et le badge « À valider » se met à jour. | Décision de l'utilisateur ; aucune permission en plus. |
| D9 | **Hors Android** : aucun appel au canal (`mobileMoneySmsAvailableProvider`) ; le service natif est une interface remplacée par un faux dans les tests. | D8 de 4.6. |
| D10 | **Tests** : Dart avec un faux canal (traitement, acquittement, erreurs, déclencheurs, interrupteur, désactivation) ; Kotlin en tests unitaires JVM (`android/app/src/test`) pour la file (ajout, lecture, acquittement, limite, fichier abîmé) et le filtre. La CI exécute `./gradlew testDebugUnitTest` dans le job Android. | La logique native est petite mais doit être prouvée ; la CI n'exécutait jusqu'ici aucun test Kotlin. |

## Contraintes héritées (mission et stack)

- Lecture des SMS désactivée par défaut ; rien n'est lu sans l'état
  `enabled` de 4.6.
- Les SMS ne quittent jamais le téléphone : file et `sms_imports` ni
  synchronisées ni sauvegardées ; texte brut effacé après la décision
  (règles de 4.4/4.5) ou à la désactivation.
- Aucune transaction créée sans validation dans « À valider ».
- Aucune modification du schéma de la base ; aucune nouvelle permission ;
  aucune dépendance Dart ajoutée.
- `READ_SMS` reste inutilisée jusqu'à 4.8.

## Ajustements pendant l'implémentation

- **Validation** : pas d'émulateur sur le poste ; la revue sur émulateur
  (validation.md, section 4) est remplacée par des vérifications sur le
  Pixel 8 Pro (décision de l'utilisateur). SMS long et doublon : couverts
  par les tests automatiques seulement.
