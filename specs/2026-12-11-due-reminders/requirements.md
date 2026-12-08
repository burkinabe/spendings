# Étape 7.2 — Rappels d'échéance : exigences

Branche : `feat/due-reminders` · Roadmap : étape 7.2 · Date : 2026-12-11

## Contexte

Une dette ou une créance peut avoir une **échéance** (2.2) et l'app calcule
son statut « en retard » (2.5), mais rien ne prévient l'utilisateur tant
qu'il n'ouvre pas l'app. 7.2 ajoute des **notifications locales** avant et le
jour de l'échéance, pour ne plus laisser passer une date.

Règles reprises : tout se fait **sur l'appareil**, aucune donnée ne part ;
textes uniquement via les ARB (FR, EN) ; jamais de `double` pour un montant ;
pas de migration ni de changement du format du snapshot ; rien du contenu
saisi n'est journalisé.

## Périmètre

### Inclus

1. **Deux rappels** par dette non soldée ayant une échéance : 3 jours avant
   et le jour J, à 9 h, heure locale (D1).
2. **Programmation par le système** (D2) : recalculée à chaque changement
   des dettes, à l'ouverture, au retour au premier plan et après une synchro.
3. **Interrupteur dans les Réglages**, désactivé par défaut, permission de
   notification demandée à l'activation (D3).
4. **Toucher une notification** ouvre le détail de la dette (D4).
5. Contenu discret : personne et sens, jamais le montant (D5).
6. Textes FR/EN, accessibilité de l'interrupteur.
7. **Essai réel** sur le Pixel (D8).

### Exclus

- Délai ou heure réglables, rappels répétés après l'échéance, notification
  pour les dettes déjà en retard.
- Rappels pour les transactions, résumés quotidiens ou hebdomadaires.
- Tâche de fond, service permanent, alarmes exactes (permission
  `SCHEDULE_EXACT_ALARM`).
- Synchronisation du réglage via Drive : il reste propre à l'appareil.
- Notifications distantes (push), compte ou serveur.

## Décisions

- **D1. Quand.** Pour chaque dette **non soldée** (reste > 0, non supprimée)
  avec échéance `E` : un rappel « bientôt » le jour `E − 3` à 9 h et un
  rappel « aujourd'hui » le jour `E` à 9 h, heure locale de l'appareil. Un
  rappel dont l'heure est déjà passée n'est pas programmé ; une échéance
  passée ne produit rien. Si l'échéance tombe dans moins de 3 jours, seul le
  rappel restant est programmé.
- **D2. Mécanisme.** Notifications **programmées** du plugin
  `flutter_local_notifications`, avec `timezone` et `flutter_timezone` pour
  l'heure locale. Mode **inexact** (pas de permission d'alarme exacte :
  quelques minutes de retard sont acceptables). Aucune tâche de fond :
  l'app recalcule tout en annulant les rappels existants puis en reprogrammant
  l'ensemble, ce qui rend l'opération **idempotente**. Le plugin rétablit les
  rappels après un redémarrage de l'appareil. Au plus 60 rappels en attente
  (limite d'iOS : 64), les plus proches d'abord.
- **D3. Réglage et permission.** Clé `due_reminders_enabled` dans `app_meta`
  (locale, non synchronisée), absente = désactivé. Activer l'interrupteur
  affiche une courte explication puis demande la permission (Android 13+
  `POST_NOTIFICATIONS`, iOS : autorisation d'alertes). Refusée : l'interrupteur
  reste désactivé et un texte explique comment l'autoriser dans les réglages
  du système. Désactiver annule tous les rappels. Plateforme sans
  notifications programmables (tests, bureau) : tuile masquée.
- **D4. Ouverture.** La notification porte l'identifiant de la dette ;
  toucher ouvre `/debts/<id>` (étape 2.6), y compris si l'app était fermée.
  Dette supprimée ou introuvable entre-temps : ouverture de l'onglet Dettes.
- **D5. Contenu.** Titre : « Échéance de dette » / « Échéance de créance » ;
  texte : « Moussa : à régler dans 3 jours » ou « … aujourd'hui ». Le
  **montant n'apparaît jamais** (écran verrouillé) ; le nom de la personne
  suffit. Une dette sans personne utilise « Une dette ».
- **D6. Cohérence.** Le calcul des rappels est une **fonction pure** de la
  liste des dettes, de leurs restes, de la date et de l'heure courantes ; le
  service qui programme est un adaptateur fin, remplaçable en test. Après une
  fusion de synchro, les rappels sont recalculés comme après n'importe quelle
  modification locale.
- **D7. Confidentialité.** Aucune donnée ne quitte l'appareil ; aucun nom ni
  montant n'est journalisé ; pas de nouvelle table ni de migration.
- **D8. Validation réelle.** Sur le Pixel : activer l'interrupteur (explication
  puis permission), vérifier la programmation avec `adb shell dumpsys
  notification`, déclencher un rappel proche (échéance du jour, heure de
  test), le recevoir app fermée, le toucher et arriver sur le détail de la
  dette ; désactiver et vérifier que plus rien n'est programmé.
