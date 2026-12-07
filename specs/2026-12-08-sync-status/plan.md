# Étape 6.8 — État de synchro : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. État dans le coordinateur

1.1. `SyncStatus` (syncing, synced, offline, retrying, accessNeeded,
     fileProblem) et son flux dans `AutoSyncCoordinator` (D1).
1.2. Transitions : début et fin de chaque synchro automatique, échecs selon la
     politique de 6.7, levée des problèmes à la réussite.
1.3. Synchro manuelle : le coordinateur reçoit début et issue
     (succès, échec) et met l'état à jour ; l'arrêt est levé par un succès.
1.4. Tests en temps simulé : chaque transition, synchro manuelle comprise,
     état initial `synced`.

## 2. Providers et textes

2.1. `syncStatusProvider` (flux du coordinateur) et un minuteur d'une minute
     lié à l'écran pour rafraîchir le texte relatif (D4).
2.2. Formatage « il y a X min / h » (pluriels FR/EN) et textes des six états,
     libellé « Réessayer » ; `flutter gen-l10n`.
2.3. Tests : formatage aux seuils (0 min, 1, 59, 60, 23 h, 24 h), rafraîchissement
     d'une minute.

## 3. Interface

3.1. Tuile : sous-titre selon l'état, bouton « Réessayer » pour
     `accessNeeded` et `fileProblem`, tuile inchangée si la synchro
     automatique n'est pas active (D2, D3).
3.2. Pastille sur l'onglet Réglages via un widget de `lib/features/account/`
     (D5) ; `HomeShell` n'importe aucun provider de synchro.
3.3. Garde-fous : aucune fenêtre sans geste, aucun nouveau lecteur des
     providers hors des dossiers autorisés (test existant étendu), sans
     compte rien n'est affiché.
3.4. Tests de widgets : chaque état et son texte (FR et EN), bouton
     « Réessayer », pastille présente/absente, retour à `synced` après reprise.

## 4. Essai réel et finalisation

4.1. Compléter `docs/google-cloud-setup.md` (états, reprise, pastille).
4.2. Cocher 6.8 dans `specs/roadmap.md` avec le lien vers ce dossier.
4.3. Essai à la main sur le Pixel (D7), dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
