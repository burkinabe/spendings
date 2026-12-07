# Étape 6.9 — Purge des tombstones : exigences

Branche : `feat/tombstone-purge` · Roadmap : étape 6.9 · Date : 2026-12-09

## Contexte

Supprimer une ligne ne l'efface pas : elle devient un *tombstone*
(`deletedAt` renseigné), pour que la suppression se propage aux autres
appareils (6.5, 6.6). Sans purge, ces lignes s'accumulent pour toujours dans la
base et dans `spendings-snapshot.json`. 6.9 retire les tombstones de plus de
90 jours (règle de `specs/tech-stack.md`). C'est la dernière étape de l'étape
6 de la roadmap.

Règles reprises : sans compte, rien n'est actif (5.3) ; aucune fenêtre sans
geste explicite ; aucun contenu de snapshot, jeton ni e-mail journalisé ou
affiché ; `sms_imports` et `app_meta` ne sont jamais synchronisés ni purgés ;
aucune table ni migration, aucun changement du format du snapshot.

## Périmètre

### Inclus

1. **Fonction pure de purge** sur un snapshot : retire les tombstones assez
   anciens, selon les règles de référence (D1, D2, D3).
2. **Purge pendant la synchro** : avant l'envoi et à l'écriture locale, de
   sorte que Drive et l'appareil soient nettoyés ensemble (D4).
3. **Aucun changement visible** : pas d'écran, pas de réglage, pas de message.
4. **Essai réel** sur le vrai Drive, par un test d'intégration manuel (D7).

### Exclus

- Purge sans synchro : un appareil qui ne synchronise jamais ne purge rien
  (D4).
- Garde-fou contre un appareil resté absent plus de 90 jours (D5).
- Réglage de la durée, purge manuelle, indicateur.
- Nouveau champ dans le snapshot, nouvelle table, migration.

## Décisions

- **D1. Ce qui est périmé.** Une ligne est candidate à la purge quand elle
  porte `deletedAt` **strictement antérieur** à `now − 90 jours` (90 × 24 h,
  UTC). La date retenue est `deletedAt`, pas `updatedAt`. Une ligne active
  (`deletedAt` nul) n'est **jamais** purgée, quel que soit son âge ; une
  date de suppression dans le futur (horloge décalée) n'est jamais périmée.
- **D2. Références.** Une candidate n'est purgée que si **aucune ligne
  conservée** ne la référence : un remboursement ne bloque rien ; une dette
  est purgée seulement si tous ses remboursements le sont ; une transaction
  ne bloque rien ; une personne seulement si toutes ses dettes le sont ; une
  catégorie seulement si toutes ses transactions le sont. Le calcul va du
  plus dépendant au moins dépendant (remboursements, dettes, transactions,
  personnes, catégories). Le résultat est toujours cohérent : le contrôle
  `validate()` du snapshot passe, sinon la purge échoue sans rien écrire.
- **D3. Catégories par défaut.** Le tombstone d'une catégorie par défaut
  (`key` non nulle) n'est jamais purgé : sans lui, `seedDefaultCategories`
  recréerait au démarrage une catégorie que l'utilisateur a supprimée.
- **D4. Quand.** Uniquement pendant une synchro réussie. `SyncService`
  applique la purge au snapshot fusionné **avant l'envoi** (Drive est
  nettoyé) ; `SnapshotRestorer.applyMerged` l'applique aussi **après sa
  re-fusion** avec la base courante, dans la même transaction (sinon les
  lignes encore présentes en local les feraient revenir). L'empreinte du
  contenu local (6.7, D5) est calculée sur le snapshot purgé : aucune
  nouvelle synchro n'est déclenchée par la purge. Le restaurateur
  (6.4, `apply`) ne purge pas : il reproduit le fichier tel quel. L'horloge
  est injectée (`clockProvider`).
- **D5. Limite connue.** Un appareil resté plus de 90 jours sans synchroniser
  peut faire réapparaître des lignes supprimées entre-temps (la suppression
  n'existe plus dans le fichier). Aucun garde-fou : 90 jours est la marge
  annoncée ; la limite est écrite dans `docs/google-cloud-setup.md`.
- **D6. Silence et confidentialité.** La purge ne journalise rien, n'affiche
  rien, ne renvoie aucun contenu dans ses erreurs. Elle ne modifie ni
  `sms_imports` ni `app_meta`.
- **D7. Validation réelle.** Test d'intégration manuel sur le vrai Drive
  (`integration_test/purge_real_test.dart`, fichier de test dédié nettoyé à
  la fin) : deux appareils simulés, des tombstones anciens et récents ; après
  la synchro, les anciens ont disparu du fichier Drive et de la base, les
  récents, les lignes actives et les références sont intacts.
