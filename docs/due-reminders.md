# Rappels d'échéance (étape 7.2)

Notifications **locales** avant et le jour de l'échéance d'une dette ou d'une
créance non soldée. Rien ne quitte l'appareil et aucun serveur n'est utilisé.

## Fonctionnement

- Pour chaque dette non soldée avec échéance `E` : un rappel à `E − 3` et un à
  `E`, à 9 h, heure locale. Un rappel déjà passé n'est pas programmé ; une dette
  déjà en retard n'en reçoit pas.
- Le calcul est une fonction pure (`computeDueReminders`, dans
  `lib/features/reminders/domain/`). `DueReminderService` annule tout puis
  reprogramme l'ensemble : l'opération est idempotente.
- Le recalcul est déclenché par `DueRemindersHost` au démarrage, au retour au
  premier plan, au changement de langue et après toute modification des
  dettes, remboursements ou personnes — y compris une fusion de synchro, qui
  écrit dans les mêmes tables.
- 60 rappels au plus sont programmés (iOS en accepte 64), les plus proches
  d'abord.
- Le texte contient la personne et le sens, **jamais le montant** (écran
  verrouillé). Toucher la notification ouvre `/debts/<id>`, ou l'onglet Dettes
  si la dette n'existe plus.

## Réglage et permission

- Réglages → « Rappels d'échéance », désactivé par défaut. Clé `app_meta`
  `due_reminders_enabled`, propre à l'appareil : elle n'est pas synchronisée
  par Drive.
- L'activation affiche une explication, puis demande la permission de
  notification (Android 13+ : `POST_NOTIFICATIONS` ; iOS : alertes). En cas de
  refus, l'interrupteur reste désactivé.
- Si la permission est retirée plus tard dans le système, le prochain
  recalcul annule les rappels ; le réglage reste coché.

## Limites connues

- **Mode inexact** (`inexactAllowWhileIdle`) : pas de permission d'alarme
  exacte. Android peut retarder un rappel de quelques minutes, davantage en
  économie d'énergie.
- Après un **redémarrage** de l'appareil, le plugin reprogramme les rappels
  (récepteurs déclarés dans `AndroidManifest.xml`). Certains fabricants
  bloquent ce redémarrage pour les apps qu'ils jugent « inactives » ; le
  recalcul à l'ouverture de l'app corrige alors la situation.
- Les rappels sont calculés **sur cet appareil** : une dette créée ou modifiée
  sur un autre appareil n'est reprogrammée ici qu'après la synchro et
  l'ouverture de l'app.
- Une app **forcée à l'arrêt** par l'utilisateur ne reçoit plus de rappels
  jusqu'à sa prochaine ouverture.
- Le fuseau horaire est lu à l'initialisation ; un changement de fuseau
  s'applique au recalcul suivant (ouverture ou modification).

## Vérifier sur un appareil Android

```powershell
adb shell dumpsys notification --noredact | Select-String "com.veemit.spendings"
```

```powershell
adb shell dumpsys alarm | Select-String "com.veemit.spendings"
```

La seconde commande liste les alarmes programmées par l'app (une par rappel).
