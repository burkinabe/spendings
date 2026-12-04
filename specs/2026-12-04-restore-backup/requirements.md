# Étape 6.4 — Restauration : exigences

Branche : `feat/restore-backup` · Roadmap : étape 6.4 · Date : 2026-12-04

## Contexte

6.2 produit le snapshot, 6.3 le téléverse (`spendings-snapshot.json`,
verrou sur `headRevisionId`). 6.4 ferme la boucle : sur un **nouvel
appareil** (ou après une réinstallation), l'utilisateur se connecte et
retrouve ses données depuis Drive.

La fusion n'existe pas avant 6.5 : restaurer **remplace** les données
synchronisées de l'appareil par celles du snapshot. Ce remplacement est
donc fait avec des garde-fous (validation avant écriture, transaction unique,
confirmation si l'appareil contient déjà des données saisies).

Règles reprises : sans compte, rien n'est visible ni actif (5.3) ; aucune
fenêtre (connexion, consentement) sans geste explicite (5.3, 6.1) ;
`driveClientProvider` n'est lu que dans `lib/features/account/` et
`lib/features/settings/` ; le snapshot ne contient ni `sms_imports` ni
`app_meta` (6.2), ils ne sont donc jamais touchés.

## Périmètre

### Inclus

1. **Contrôle d'un snapshot** avant application : version supportée,
   cohérence des références entre tables, valeurs valides (D3).
2. **Application atomique** : remplacement des cinq tables synchronisées
   en une transaction (D2, D3).
3. **`RestoreService`** : trouve le fichier, le lit, le contrôle, demande
   confirmation si besoin, l'applique, mémorise la révision restaurée (D4,
   D5).
4. **Interface** : bouton « Restaurer depuis Drive » dans la tuile
   Sauvegarde, et invitation discrète quand l'appareil est vide et qu'un
   snapshot existe (D1, D6).
5. **Textes FR et EN** (ARB).
6. **Essai réel** sur le Pixel : sauvegarde, effacement des données de
   l'app, reconnexion, restauration (D8).

### Exclus

- Fusion fichier distant / base locale, résolution de conflits → 6.5.
- Synchronisation, restauration automatique, tout déclencheur sans geste
  → 6.6 et 6.7.
- Choix entre plusieurs sauvegardes : un seul fichier.
- Copie de secours locale avant remplacement (D2).
- Restauration de `sms_imports` et des réglages locaux (jamais exportés).
- Migration d'un snapshot d'une version de format ancienne (seule la
  version 1 existe ; une version plus récente est refusée).

## Décisions

- **D1. Déclenchement.** Deux entrées, toutes deux au geste :
  - bouton « Restaurer depuis Drive » dans la tuile Sauvegarde (compte
    connecté) ;
  - **invitation** (même tuile, texte + bouton) si l'appareil n'a aucune
    donnée utilisateur et qu'un snapshot est trouvé par une vérification
    **silencieuse** : jeton déjà accordé, aucune fenêtre. Pas de jeton
    accordé, hors-ligne ou erreur = pas d'invitation, jamais d'erreur
    affichée ; le bouton reste disponible.
- **D2. Effet local.** Les lignes des cinq tables synchronisées sont
  **remplacées** par celles du snapshot (tombstones comprises). Si
  l'appareil contient des données utilisateur (D7), une confirmation
  explicite précède : « Vos données locales seront remplacées ». Pas de
  copie de secours : la sauvegarde 6.3 et le snapshot Drive en tiennent
  lieu.
- **D3. Contrôle avant écriture.** Tout est lu et contrôlé avant la
  première écriture : `schemaVersion` supporté, identifiants uniques par
  table, références valides (`transactions.categoryId` → catégories,
  `debts.personId` → personnes, `repayments.debtId` → dettes), montants
  positifs, devises à trois lettres, identifiants à 36 caractères. Un
  défaut = `SnapshotException(invalid)` et **rien n'est modifié**.
  L'écriture est une seule transaction : tout ou rien.
- **D4. Après restauration.** `seedDefaultCategories()` (insertion sans
  écrasement) garantit que l'application a ses catégories par défaut, sans
  recréer une catégorie supprimée (sa ligne tombstone existe). La
  révision et la date du fichier restauré sont mémorisées (`BackupState`,
  6.3) : la prochaine sauvegarde se fait sans confirmation inutile.
- **D5. Autorisation.** Au tap : jeton sans fenêtre ; si « non autorisé »,
  `requestAccess()` puis un seul nouvel essai ; refus = « accès refusé ».
  La vérification silencieuse de l'invitation (D1) n'ouvre jamais de
  fenêtre.
- **D6. Interface.** Résultats affichés par snackbar : restauration
  terminée, aucune sauvegarde trouvée, sauvegarde créée par une version
  plus récente, fichier illisible, hors-ligne, quota, accès refusé,
  autre. Aucun texte brut d'erreur ni contenu affiché. Les écrans se
  mettent à jour seuls (flux Drift). Pendant l'opération : indicateur et
  bouton désactivé.
- **D7. « Données utilisateur ».** Au moins une ligne dans `people`,
  `transactions`, `debts` ou `repayments`, ou une catégorie qui n'est pas
  celle semée par défaut (créée ou modifiée par l'utilisateur). Les
  catégories par défaut intactes ne comptent pas.
- **D8. Validation réelle.** Sur le Pixel : sauvegarde, effacement des
  données de l'application, reconnexion, invitation puis restauration ;
  comparer les données avant et après. Un test d'intégration manuel
  (hors CI) couvre le cycle sauvegarde → base vide → restauration sur le
  fichier `spendings-restore-test.json`.
- **D9. Confidentialité.** Le snapshot ne passe que par la mémoire ; ni
  journal, ni affichage, ni jeton conservé.
