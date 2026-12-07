# Étape 6.7 — Synchro automatique : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Briques de données

1.1. `SyncService.sync({bool interactive = true})` : en mode non interactif,
     accès non accordé = `accessDenied` sans `requestAccess()` (D3).
1.2. Empreinte du contenu local : fonction déterministe sur le snapshot
     canonique sans métadonnées d'export (D5) ; mémorisée avec le compte
     après chaque synchro réussie (`app_meta`).
1.3. Interrupteur mémorisé : lecture/écriture de `auto_sync_off` (D2).
1.4. Tests : mode non interactif (aucune fenêtre, accès refusé), empreinte
     stable / sensible à chaque table / insensible à l'ordre et à la date
     d'export, mémorisation après synchro et non mémorisée sur échec,
     interrupteur.

## 2. Coordinateur

2.1. `AutoSyncCoordinator` (Dart pur, minuteurs et horloge injectés) :
     démarrage 5 s, reprise (≥ 5 min), retour du réseau, modification
     (30 s, empreinte), une synchro à la fois avec regroupement (D1, D4).
2.2. Politique d'échec : arrêt sur accès refusé ou snapshot illisible ;
     attente du réseau si hors-ligne ; délais 1, 2, 4 … 30 min sinon ;
     remise à zéro après succès ou synchro manuelle (D3).
2.3. Tests avec temps simulé : chaque déclencheur, regroupement des
     modifications, aucune synchro sans changement réel, demande pendant une
     synchro, chaque cas d'échec, désactivation et déconnexion.

## 3. Branchement et interface

3.1. Dépendance `connectivity_plus` ; abstraction `isOnline` / flux de
     connectivité, remplaçable dans les tests (D1).
3.2. Hôte `AutoSyncHost` à la racine de l'app : fournit le coordinateur,
     écoute les cycles de vie, le réseau et les mises à jour des cinq tables ;
     invalide `syncLastProvider` après chaque synchro (D6).
3.3. Interrupteur « Synchronisation automatique » dans la tuile ; textes
     FR/EN (ARB), `flutter gen-l10n`.
3.4. Garde-fous : aucune fenêtre sans geste, aucun nouveau lecteur des
     providers hors des dossiers autorisés, sans compte rien ne tourne.
3.5. Tests de widgets et d'intégration légère : interrupteur absent avant la
     première synchro, présent après, coupé = aucune synchro, modification
     puis temporisation = synchro, sans compte = rien.

## 4. Essai réel et finalisation

4.1. Compléter `docs/google-cloud-setup.md` (synchro automatique, règles,
     arrêts).
4.2. Cocher 6.7 dans `specs/roadmap.md` avec le lien vers ce dossier.
4.3. Essai à la main sur le Pixel (D7), dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
