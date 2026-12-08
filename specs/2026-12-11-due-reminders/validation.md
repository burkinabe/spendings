# Étape 7.2 — Rappels d'échéance : validation

La branche `feat/due-reminders` peut être fusionnée dans `main` quand
**toutes** les cases ci-dessous sont cochées.

## 1. Vérifications automatiques (en local)

```powershell
flutter pub get
```

```powershell
flutter gen-l10n
```

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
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

- [ ] Formatage conforme, analyse sans aucun problème.
- [ ] Tous les tests passent, y compris les existants.
- [ ] La CI GitHub Actions est verte sur la branche.

## 2. Calcul des rappels (tests)

- [ ] J−3 et J à 9 h locale ; échéance dans moins de 3 jours : seul le rappel
      restant ; rappel passé jamais programmé.
- [ ] Dette soldée, supprimée ou sans échéance : aucun rappel.
- [ ] Tri chronologique, plafond de 60, identifiants stables et distincts.

## 3. Programmation et réglage (tests)

- [ ] Réglage désactivé par défaut ; désactiver annule tout.
- [ ] Recalcul idempotent après modification d'échéance, remboursement
      soldant la dette, suppression, fusion de synchro, retour au premier
      plan.
- [ ] Permission refusée : réglage reste désactivé, rien n'est programmé.

## 4. Interface (tests de widgets)

- [ ] Tuile dans les Réglages avec explication avant la permission et message
      en cas de refus ; masquée sans plateforme compatible.
- [ ] Toucher une notification ouvre le détail de la dette ; repli sur
      l'onglet Dettes si elle n'existe plus.
- [ ] Textes FR et EN ; aucun montant dans le contenu des notifications.

## 5. Essai réel sur le Pixel

- [ ] Activation : explication, permission, programmation visible avec
      `adb shell dumpsys notification`.
- [ ] Rappel reçu app fermée, texte sans montant, toucher ouvre le détail de
      la dette.
- [ ] Échéance modifiée ou dette soldée : rappel retiré ; désactivation :
      plus aucun rappel programmé.

## 6. Confidentialité et périmètre

- [ ] Aucune donnée, nom ou montant journalisé ou envoyé ; aucune table,
      migration ni changement du format du snapshot.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.

## 7. Finalisation

- [ ] `specs/roadmap.md` : 7.2 cochée avec le lien vers `2026-12-11-due-reminders`.
- [ ] Pull request ouverte, CI verte.
