# Étape 7.2 — Rappels d'échéance : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Calcul des rappels (Dart pur)

1.1. `DueReminder` (identifiant stable, dette, date et heure, type
     `soon`/`today`) et `computeDueReminders(debts, now, {limit = 60})` :
     dettes non soldées avec échéance, J−3 et J à 9 h locale, rappels passés
     écartés, tri chronologique, plafond (D1, D2).
1.2. Identifiant de notification entier stable dérivé de l'id de la dette et
     du type, sans collision entre les deux rappels.
1.3. Tests : cas J−10, J−3, J−2, J, J+1, dette soldée, sans échéance, dette
     supprimée, heure exactement 9 h, plafond à 60, ordre.

## 2. Programmation et réglage

2.1. Dépendances `flutter_local_notifications`, `timezone`, `flutter_timezone`
     et configuration Android (manifeste : permission de notification,
     récepteurs de redémarrage et de programmation ; icône) et iOS.
2.2. Interface `ReminderScheduler` (annuler tout, programmer une liste,
     demander la permission, lire le toucher initial) et son adaptateur
     plugin ; fausse implémentation pour les tests.
2.3. Réglage `due_reminders_enabled` dans `SettingsRepository` (D3).
2.4. Service de resynchronisation : lit les dettes et leurs restes, calcule,
     annule puis reprogramme ; déclenché à l'ouverture, au retour au premier
     plan, après chaque modification de dette ou remboursement et après une
     synchro (D2, D6). Sans effet si le réglage est désactivé.
2.5. Tests : activé/désactivé, idempotence, modification d'une échéance,
     solde d'une dette, suppression, après fusion de synchro, permission
     refusée.

## 3. Interface

3.1. Tuile « Rappels d'échéance » dans les Réglages : interrupteur,
     explication avant la permission, message si la permission est refusée
     (D3).
3.2. Toucher une notification : navigation vers `/debts/<id>`, app ouverte
     ou lancée à froid ; repli sur l'onglet Dettes (D4).
3.3. Textes FR/EN (ARB), `flutter gen-l10n`, contenu des notifications (D5).
3.4. Tests de widgets : tuile, activation avec permission accordée et
     refusée, désactivation, tuile masquée sans plateforme, navigation depuis
     une notification, textes en anglais.

## 4. Essai réel et finalisation

4.1. Documentation (`docs/`) : permissions de notification, limites (mode
     inexact, redémarrage) ; `specs/roadmap.md` : 7.2 cochée avec le lien
     vers ce dossier.
4.2. Essai à la main sur le Pixel (D8), dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
