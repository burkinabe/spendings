# Étape 6.6 — Synchro avec verrou optimiste : exigences

Branche : `feat/sync` · Roadmap : étape 6.6 · Date : 2026-12-05

## Contexte

6.3 écrase le fichier distant (avec confirmation si un autre appareil l'a
modifié), 6.4 remplace les données locales, 6.5 sait fusionner deux
snapshots (`mergeSnapshots`). 6.6 les assemble en une vraie **synchro
manuelle** : télécharger → fusionner → téléverser avec verrou optimiste →
écrire en local, sans jamais perdre de données ni demander de confirmation
d'écrasement. Les déclencheurs automatiques (6.7), l'indicateur d'état (6.8)
et la purge des tombstones (6.9) restent hors périmètre.

Règles reprises : sans compte, rien n'est visible ni actif (5.3) ; aucune
fenêtre (connexion, consentement) sans geste explicite (5.3, 6.1) ; le
snapshot ne passe que par la mémoire, jamais journalisé ni affiché (6.2, D6) ;
`sms_imports` et `app_meta` ne sont jamais synchronisés ; `driveClientProvider`
et les providers de sauvegarde ne sont lus que dans `lib/features/account/`
et `lib/features/settings/`.

## Périmètre

### Inclus

1. **`SyncService.sync()`** : cycle complet avec verrou optimiste (D1, D3).
2. **Écriture locale sans perte** : la base est relue et re-fusionnée au
   moment d'écrire (D2).
3. **Interface** : bouton « Synchroniser » dans la tuile Sauvegarde, qui
   remplace « Sauvegarder maintenant » ; « Restaurer » reste (D4).
4. **Textes FR et EN** (ARB).
5. **Essai réel** : deux appareils simulés sur le même fichier de test, puis
   essai à la main sur le Pixel (D6).

### Exclus

- Déclencheurs automatiques (démarrage, réseau, après modification) → 6.7.
- Indicateur d'état, « modifications en attente », hors-ligne détaillé → 6.8.
- Purge des tombstones → 6.9.
- Fusion champ par champ, choix manuel d'une version en cas de conflit.
- Nouvelles tables ou migrations.

## Décisions

- **D1. Cycle.** `sync()` :
  1. Chercher le fichier. **Absent** : exporter le local, créer le fichier,
     mémoriser la révision.
  2. **Présent** : lire, `fromBytes`, `validate()` ; exporter le local ;
     `mergeSnapshots(local, distant)` ; `update(..., expectedRevision:
     révision lue)`.
  3. Si Drive répond `modifiedElsewhere` (le fichier a changé entre la lecture
     et l'envoi) : **recommencer** à l'étape 2 (nouvelle lecture, nouvelle
     fusion). **Trois essais** au total ; ensuite l'issue `retryLater` est
     renvoyée et rien n'a été modifié en local.
  4. Après un envoi réussi : écriture locale (D2), puis mémorisation de la
     révision et de la date dans `BackupState` (6.3, clés `backup_*`
     inchangées).
  Il n'y a **plus de confirmation d'écrasement** : la fusion remplace ce
  contrôle. L'accès Drive suit D5 de 6.4 : au tap, jeton sans fenêtre ;
  « non autorisé » → `requestAccess()` puis un seul nouvel essai ; refus =
  `accessDenied`.
- **D2. Écriture locale sans perte.** Le réseau est lent : l'utilisateur peut
  saisir pendant la synchro. L'écriture locale se fait dans **une seule
  transaction** qui relit la base, la re-fusionne avec le snapshot envoyé
  (`mergeSnapshots`) puis remplace les cinq tables, avant `seedDefaultCategories()`.
  Une saisie faite pendant la synchro est conservée en local et partira à la
  synchro suivante. La transaction réutilise la validation de 6.4 ; tout ou
  rien.
- **D3. Échecs.** Hors-ligne, quota, accès, fichier distant illisible ou de
  version trop récente (`SnapshotException`) : l'exception remonte, **ni la
  base ni `BackupState` ne changent**. Un échec après l'envoi réussi mais
  avant l'écriture locale laisse Drive à jour et le local inchangé : la
  prochaine synchro règle tout (la fusion est idempotente).
- **D4. Interface.** Dans la tuile Sauvegarde (compte connecté seulement) :
  titre « Synchronisation », bouton « Synchroniser » (indicateur et bouton
  désactivé pendant l'opération), dernière synchro affichée (date locale,
  sans l'e-mail). « Restaurer depuis Drive » et l'invitation de 6.4 restent
  tels quels. Résultats par snackbar : synchronisé, accès refusé, « le
  fichier change trop souvent, réessayez », fichier illisible, version trop
  récente, hors-ligne, quota, autre. `BackupService` et sa confirmation
  d'écrasement sont retirés ; ses tests sont repris pour `SyncService`.
- **D5. Confidentialité.** Aucun contenu de snapshot, jeton ni e-mail dans
  les journaux ni les messages d'erreur ; les écrans se mettent à jour par
  les flux Drift.
- **D6. Validation réelle.** Un test d'intégration manuel (hors CI) simule
  deux appareils (deux bases, deux `deviceId`) sur le fichier
  `spendings-sync-test.json` : création, fusion de saisies différentes,
  modification concurrente, suppression. Puis essai à la main sur le Pixel :
  synchroniser, constater la date, mode avion.
