# Étape 6.7 — Synchro automatique : exigences

Branche : `feat/auto-sync` · Roadmap : étape 6.7 · Date : 2026-12-07

## Contexte

6.6 livre une synchro manuelle complète et sûre (téléchargement, fusion,
verrou optimiste, écriture sans perte). 6.7 la déclenche toute seule : au
démarrage, au retour de l'app au premier plan, au retour du réseau et après
une modification (temporisée). L'indicateur d'état (6.8) et la purge des
tombstones (6.9) viennent ensuite : 6.7 est **silencieuse**, sans écran ni
message nouveau, hormis un interrupteur pour la couper.

Règles reprises : sans compte, rien n'est visible ni actif (5.3) ; **aucune
fenêtre (connexion, consentement) sans geste explicite** (5.3, 6.1) ;
`googleAccountProvider`, `driveClientProvider` et les providers de synchro ne
sont lus que dans `lib/features/account/` et `lib/features/settings/` ;
aucun contenu de snapshot, jeton ni e-mail journalisé ou affiché ;
`sms_imports` et `app_meta` ne sont jamais synchronisés.

## Périmètre

### Inclus

1. **Déclencheurs** : démarrage, reprise, retour du réseau, modification
   (D1).
2. **Synchro silencieuse** : jamais de fenêtre, jamais de message ; arrêt
   propre quand l'accès n'est pas accordé (D3).
3. **Une synchro à la fois**, temporisation, délai croissant après échec
   (D3, D4).
4. **Détection fiable des modifications** par empreinte du contenu local,
   sans boucle avec l'écriture de la synchro (D5).
5. **Activation** : interrupteur dans la tuile, actif après la première
   synchro manuelle réussie (D2).
6. **Détection réseau** : paquet `connectivity_plus` (D1).
7. **Essai réel** sur le Pixel (D7).

### Exclus

- Indicateur « Synchronisé il y a X min », erreurs visibles, hors-ligne
  affiché → 6.8.
- Purge des tombstones → 6.9.
- Tâches en arrière-plan quand l'app est fermée (aucun service, aucun
  `workmanager`) : tout se passe app ouverte.
- Réglage de la temporisation, choix des déclencheurs par l'utilisateur.
- Nouvelles tables ou migrations.

## Décisions

- **D1. Déclencheurs.** Quatre, plus le bouton manuel qui reste inchangé :
  - **démarrage** : une synchro, 5 s après que le compte est connu et la
    synchro automatique active (une fois par lancement) ;
  - **reprise** (app revenue au premier plan) : une synchro si la dernière
    tentative date de plus de **5 minutes** ;
  - **retour du réseau** (hors-ligne → en ligne, via `connectivity_plus`) :
    une synchro ;
  - **modification** des cinq tables synchronisées : synchro **30 s** après
    la dernière modification (les modifications rapprochées sont regroupées),
    seulement si le contenu local a réellement changé (D5).
  Une synchro manuelle réussie compte comme dernière synchro, annule les
  attentes et remet à zéro les délais d'échec.
- **D2. Activation.** La synchro automatique est active quand : un compte est
  connecté **et** une synchro manuelle a déjà réussi pour ce compte sur cet
  appareil (`lastSync()` non nul : le consentement Drive est donné) **et**
  l'utilisateur ne l'a pas coupée. Un interrupteur « Synchronisation
  automatique » dans la tuile Synchronisation n'apparaît qu'à partir de la
  première synchro réussie, activé par défaut. Seul l'état « coupé » est
  mémorisé (`app_meta`, clé `auto_sync_off`, propre à l'appareil, hors
  snapshot, sans table ni migration). Se déconnecter arrête tout.
- **D3. Silencieuse.** `SyncService.sync({bool interactive = true})` : en
  mode non interactif, un accès non accordé renvoie `accessDenied` **sans**
  appeler `requestAccess()`. La synchro automatique n'affiche rien, n'ouvre
  aucune fenêtre et n'écrit rien dans les journaux. Selon le résultat :
  - `synced` : délais d'échec remis à zéro ;
  - `accessDenied` ou jeton refusé : arrêt jusqu'à la prochaine synchro
    manuelle ou au prochain lancement ;
  - `SnapshotException` (fichier distant illisible ou plus récent) : arrêt
    jusqu'à la prochaine synchro manuelle ou au prochain lancement (inutile
    de retenter) ;
  - hors-ligne : attendre le retour du réseau, sans minuteur ;
  - `retryLater`, quota, autre erreur Drive : nouvel essai avec un délai qui
    double (1, 2, 4, … **30 min** au plus).
- **D4. Une à la fois.** Au plus une synchro en cours (manuelle ou
  automatique). Une demande reçue pendant une synchro est mémorisée et
  regroupée en une seule exécution ensuite. Après une synchro réussie, rien
  ne repart sans nouveau déclencheur.
- **D5. Empreinte du contenu local.** Écrire le résultat d'une synchro
  (`applyMerged`) réécrit les tables et déclenche donc des événements de
  modification : sans garde-fou, la synchro se déclencherait elle-même sans
  fin. À la fin de chaque synchro réussie, l'appareil mémorise l'**empreinte**
  du contenu local (hachage déterministe du snapshot canonique des cinq
  tables, sans date d'export ni `deviceId` de l'export ; `app_meta`, clé
  `sync_fingerprint`, avec l'identifiant du compte). Après les 30 s de
  temporisation, le déclencheur « modification » recalcule l'empreinte locale
  et ne synchronise que si elle diffère. Une saisie faite pendant une synchro
  est ainsi détectée ; l'écriture de la synchro elle-même ne l'est pas.
  Démarrage, reprise et retour du réseau synchronisent toujours (ils vont
  chercher les changements des autres appareils).
- **D6. Interface.** Seul changement visible : l'interrupteur de D2 et la
  mise à jour automatique de « Dernière synchronisation » (le provider est
  invalidé après chaque synchro, manuelle ou automatique). Textes FR et EN.
- **D7. Validation réelle.** Sur le Pixel : synchroniser à la main, voir
  l'interrupteur, modifier une donnée et constater que la date de dernière
  synchronisation avance après environ 30 s ; couper le réseau, modifier,
  rétablir : la synchro repart ; fermer et rouvrir : synchro au démarrage ;
  couper l'interrupteur : plus rien ne part.
- **D8. Confidentialité.** Ni jeton, ni e-mail, ni contenu du snapshot, ni
  empreinte dans les journaux ou les messages ; l'empreinte ne quitte pas
  l'appareil.
