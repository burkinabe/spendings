# Étape 6.7 — Synchro automatique : validation

La branche `feat/auto-sync` peut être fusionnée dans `main` quand **toutes**
les cases ci-dessous sont cochées.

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

## 2. Déclencheurs et cadence (tests, temps simulé)

- [ ] Démarrage : une synchro 5 s après, une seule par lancement.
- [ ] Reprise : synchro seulement si la dernière tentative date de plus de
      5 minutes.
- [ ] Retour du réseau : une synchro à la transition hors-ligne → en ligne.
- [ ] Modification : les modifications rapprochées sont regroupées, synchro
      30 s après la dernière, et seulement si l'empreinte locale a changé.
- [ ] L'écriture de la synchro elle-même ne relance pas de synchro (pas de
      boucle) ; une saisie faite pendant la synchro déclenche la suivante.
- [ ] Une seule synchro à la fois ; les demandes pendant une synchro sont
      regroupées en une.
- [ ] Une synchro manuelle réussie remet à zéro attentes et délais.

## 3. Silence et échecs (tests)

- [ ] Mode non interactif : jamais d'appel à `requestAccess()`, jamais de
      fenêtre, aucun message.
- [ ] Accès refusé ou fichier distant illisible / plus récent : arrêt jusqu'à
      la prochaine synchro manuelle ou au prochain lancement.
- [ ] Hors-ligne : attente du retour du réseau, aucun minuteur.
- [ ] `retryLater`, quota, autre erreur : délais 1, 2, 4 … 30 min au plus,
      remis à zéro après un succès.
- [ ] Sans compte, compte déconnecté, ou synchro automatique coupée : rien
      ne tourne.
- [ ] L'empreinte est stable, sensible à chaque table, insensible à l'ordre et
      à la date d'export ; mémorisée après une synchro réussie, pas après un
      échec.

## 4. Interface (tests de widgets)

- [ ] Interrupteur absent tant qu'aucune synchro manuelle n'a réussi ;
      présent et activé ensuite ; le couper mémorise `auto_sync_off`.
- [ ] « Dernière synchronisation » se met à jour après une synchro
      automatique ; textes FR et EN.

## 5. Essai réel sur le Pixel

- [ ] Après une synchro manuelle, l'interrupteur apparaît, activé.
- [ ] Une modification entraîne, environ 30 s plus tard, une nouvelle date de
      dernière synchronisation, sans aucune fenêtre.
- [ ] Mode avion, modification, retour du réseau : la synchro repart toute
      seule.
- [ ] Fermer puis rouvrir l'app : une synchro a lieu au démarrage.
- [ ] Interrupteur coupé : plus aucune synchro automatique.

## 6. Confidentialité et périmètre

- [ ] Aucun jeton, e-mail, contenu de snapshot ni empreinte journalisé ou
      affiché ; aucune table ni migration ; aucune tâche en arrière-plan.
- [ ] Aucune fenêtre sans geste explicite ; aucun nouveau lecteur de
      `googleAccountProvider` ni de `driveClientProvider` hors des dossiers
      autorisés.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie aucun secret.
- [ ] `docs/google-cloud-setup.md` est à jour.

## 7. Finalisation

- [ ] `specs/roadmap.md` : 6.7 cochée avec le lien vers
      `2026-12-07-auto-sync`.
- [ ] Pull request ouverte, CI verte.
