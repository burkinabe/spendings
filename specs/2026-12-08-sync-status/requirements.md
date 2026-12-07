# Étape 6.8 — État de synchro : exigences

Branche : `feat/sync-status` · Roadmap : étape 6.8 · Date : 2026-12-08

## Contexte

6.7 synchronise toute seule et en silence : l'utilisateur ne sait ni quand a
eu lieu la dernière synchro, ni si elle est bloquée (accès à renouveler,
fichier illisible), ni si l'appareil attend le réseau. 6.8 rend cet état
visible, sans jamais rien ouvrir de soi-même. La purge des tombstones (6.9)
vient ensuite.

Règles reprises : sans compte, rien n'est visible ni actif (5.3) ; **aucune
fenêtre (connexion, consentement) sans geste explicite** ; seul le bouton de
reprise, sur geste, peut ouvrir le consentement (synchro manuelle, 6.6) ;
`googleAccountProvider`, `driveClientProvider` et les providers de synchro ne
sont lus que dans `lib/features/account/` et `lib/features/settings/`
(le badge de la barre de navigation passe par un widget de
`lib/features/account/`) ; aucun contenu de snapshot, jeton, e-mail ni
détail d'erreur technique affiché ou journalisé.

## Périmètre

### Inclus

1. **État de synchro** exposé par le coordinateur, en direct (D1).
2. **Tuile Synchronisation** : la ligne « Dernière synchronisation » devient
   l'état courant, avec « il y a X min » rafraîchi chaque minute (D2, D4).
3. **Bouton de reprise** en un tap quand l'état demande une action (D3).
4. **Pastille** discrète sur l'onglet Réglages quand une action est
   nécessaire (D5).
5. Textes FR/EN, pluriels compris.
6. **Essai réel** sur le Pixel (D7).

### Exclus

- Purge des tombstones → 6.9.
- Historique des synchros, journal, détail technique des erreurs.
- Notifications système, tâches en arrière-plan.
- État mémorisé entre deux lancements (D4), nouvelles tables ou migrations.
- Réglage de la fréquence ou des déclencheurs.

## Décisions

- **D1. État en direct.** `AutoSyncCoordinator` expose un `SyncStatus` (flux
  + valeur courante), mis à jour à chaque changement. États :
  - `syncing` : une synchro (automatique ou manuelle) est en cours ;
  - `synced` : la dernière tentative a réussi (la date vient de
    `lastSync()`) ;
  - `offline` : hors-ligne, en attente du retour du réseau (aucun minuteur) ;
  - `retrying` : échec temporaire (`retryLater`, quota, autre erreur), un
    nouvel essai est programmé ;
  - `accessNeeded` : accès Drive refusé ou jeton refusé, la synchro
    automatique est arrêtée (D3 de 6.7) ;
  - `fileProblem` : fichier distant illisible ou d'une version plus récente,
    arrêtée aussi.
  Les trois derniers « problème » se lèvent à la prochaine synchro réussie
  (automatique ou manuelle) ou au prochain lancement. La synchro manuelle
  signale son début et son issue au coordinateur : une seule source d'état.
- **D2. Où et quand.** L'état n'est affiché que si la synchro automatique est
  active (compte connecté, une première synchro réussie, interrupteur non
  coupé). Sinon la tuile reste exactement comme en 6.6 (« Jamais
  synchronisé » / « Dernière synchronisation … »). Quand elle est active, le
  sous-titre de la tuile donne l'état :
  - `synced` : « Synchronisé à l'instant » (< 1 min), « Synchronisé il y a
    X min » (< 1 h), « il y a X h » (< 24 h), sinon la date et l'heure ;
  - `syncing` : « Synchronisation en cours… » ;
  - `offline` : « Hors-ligne — reprise au retour du réseau » ;
  - `retrying` : « Problème temporaire — nouvel essai automatique » ;
  - `accessNeeded` : « Accès à Google Drive à renouveler » ;
  - `fileProblem` : « Fichier Drive illisible ou d'une version plus
    récente ».
  L'interrupteur reste disponible dans tous les états.
- **D3. Reprise en un tap.** Pour `accessNeeded` et `fileProblem`, le bouton
  « Synchroniser » de la tuile devient « Réessayer » (même action : synchro
  manuelle, qui seule peut ouvrir le consentement Drive, et affiche ses
  messages habituels). Pour `retrying` et `offline`, le bouton garde son
  libellé « Synchroniser » : c'est une synchro manuelle ordinaire. Une synchro
  manuelle réussie lève tout état de problème et remet à zéro les délais.
- **D4. Fraîcheur, en mémoire.** Aucune persistance : l'état vit dans le
  coordinateur ; au lancement il vaut `synced` (date de `lastSync()`) et la
  synchro de démarrage le recalcule. « Il y a X min » se rafraîchit chaque
  minute tant que la tuile est affichée (minuteur lié à l'écran, annulé quand
  il disparaît). Aucune table ni migration.
- **D5. Pastille.** Un `Badge` (point) sur l'icône de l'onglet Réglages quand
  l'état est `accessNeeded` ou `fileProblem` et que la synchro automatique
  est active. Jamais pour `offline`, `retrying` ni `syncing` (états normaux ou
  passagers). Le point disparaît dès que le problème est levé. Le badge est
  un petit widget de `lib/features/account/` utilisé par `HomeShell` ;
  `HomeShell` ne lit aucun provider de synchro.
- **D6. Silence et confidentialité.** Aucun nouveau message ni fenêtre
  déclenché par l'état ; les textes sont fixes, sans détail technique,
  e-mail, identifiant ou contenu. Rien dans les journaux.
- **D7. Validation réelle.** Sur le Pixel : voir « Synchronisé il y a … »
  avancer d'une minute à l'autre ; mode avion → « Hors-ligne » puis retour →
  « Synchronisé » ; révoquer l'accès de l'app dans le compte Google →
  « Accès à renouveler » + pastille, « Réessayer » rouvre le consentement et
  rétablit l'état.
