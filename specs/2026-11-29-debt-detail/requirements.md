# Étape 2.6 — Détail d'une dette : exigences

Branche : `feat/debt-detail` · Roadmap : étape 2.6 · Date : 2026-11-29

## Contexte

Les dettes et créances s'enregistrent (2.2), se rangent en deux listes
(2.3), se remboursent (2.4) et ont un statut calculé (2.5). Mais on ne voit
pas encore **l'historique** des remboursements, et une erreur de saisie ne
se corrige pas : ni la dette, ni un remboursement ne se modifient ou ne se
suppriment. Cette étape ajoute l'écran de **détail** d'une dette, avec la
modification et la suppression.

## Périmètre

### Inclus

1. Écran **détail** ouvert en touchant une dette : résumé, statut,
   historique des remboursements.
2. « Ajouter un remboursement » depuis le détail.
3. **Supprimer un remboursement** (avec « Annuler »).
4. **Modifier une dette**, avec garde-fous si elle est remboursée.
5. **Supprimer une dette** et ses remboursements (avec « Annuler »).
6. Textes FR/EN.

### Exclus (phases suivantes)

- Modifier un remboursement (on le supprime et on en ressaisit un).
- Solde par personne → 2.7 ; filtres et tri → 2.8 ; rappels → 7.2.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | **Accès** : toucher une dette (soldée ou non) ouvre son **détail** (`/debts/:id`, écran plein au-dessus des onglets). Remplace l'ouverture directe du formulaire de remboursement et le message « déjà entièrement remboursée » de 2.4. | Un seul point d'entrée vers tout ce qui concerne une dette. |
| D2 | **En-tête** : pastille et nom de la personne, sens, pastille de statut ; montant initial, **remboursé**, **reste** (en grand, coloré comme dans les listes) ; date, échéance (ou « Sans échéance ») ; note si elle existe. Barre : « Modifier » et « Supprimer ». | Tout ce qu'on sait d'une dette, d'un coup d'œil. |
| D3 | Bouton **« Ajouter un remboursement »** sous l'en-tête, qui ouvre le formulaire de 2.4 ; au retour, le détail affiche « Remboursement enregistré » et « Annuler ». Dette soldée : bouton remplacé par « Entièrement remboursée ». | Le remboursement se fait là où l'on voit le reste. |
| D4 | **Historique** : remboursements non supprimés, le plus récent d'abord (date, puis dernière modification) ; chaque ligne : date, montant, note. Vide : « Aucun remboursement pour le moment. » | Répond à « qui m'a remboursé quoi, et quand ». |
| D5 | **Supprimer un remboursement** : bouton sur la ligne de l'historique, sans confirmation ; suppression logique, message « Remboursement supprimé » et « Annuler » pendant 5 s. Reste et statut se recalculent aussitôt. Si « Annuler » ferait dépasser le reste (un autre remboursement saisi entre-temps), il est refusé avec « Impossible d'annuler : le reste ne le permet plus. » | Corriger une erreur ; jamais de trop-perçu (D5 de 2.4). |
| D6 | **Modifier une dette** : le formulaire de 2.2 en mode modification (`/debts/:id/edit`), pré-rempli, titre « Modifier la dette » / « Modifier la créance ». Sens, personne, montant, devise, date, échéance et note modifiables. Enregistrer sans changement ne réécrit rien. | Même formulaire, mêmes règles. |
| D7 | **Garde-fous** quand des remboursements existent : montant **≥ déjà remboursé** (« Déjà remboursé : 5 000 CFA. Le montant ne peut pas être inférieur. ») ; **devise figée** (bouton devise inactif) ; date **pas après le premier remboursement** (« La date doit être au plus tard le jour du premier remboursement. »). L'échéance reste ≥ date. Le repository vérifie les mêmes règles dans une transaction SQL. | Une modification ne rend jamais l'historique incohérent. |
| D8 | **Supprimer une dette** : depuis le détail, sans confirmation ; la dette **et ses remboursements actifs** sont supprimés logiquement dans une transaction, avec le **même** `deleted_at`. Retour à la liste avec « Dette supprimée » / « Créance supprimée » et « Annuler » pendant 5 s, qui restaure la dette et les remboursements supprimés avec elle (pas ceux supprimés avant). | Réversible et exact ; aucune ligne orpheline. |
| D9 | Toute modification, suppression ou restauration rend `updated_at` **strictement croissant** (+1 ms si l'horloge n'a pas avancé). | Règle commune de synchronisation. |
| D10 | Dette introuvable ou supprimée à l'ouverture du détail ou du formulaire : état vide « Cette dette n'existe plus. » Une personne dont toutes les dettes sont supprimées peut de nouveau être supprimée. | Comportement cohérent avec les autres écrans. |

## Contraintes héritées (mission et stack)

- Statut calculé, jamais stocké ; montants en unités mineures ; jamais
  d'addition entre devises.
- On ne supprime jamais physiquement une ligne synchronisée.
- Pas de migration de schéma.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).

## Notes d'implémentation

- Les tests ont révélé un cas limite de D8 : sans horloge qui avance, la
  suppression d'une dette pouvait recevoir le même horodatage qu'un
  remboursement supprimé juste avant, que « Annuler » aurait alors
  restauré aussi. Le `deleted_at` commun est désormais plus récent que
  tous les remboursements de la dette, supprimés compris (voir
  `docs/database.md`).
- Le message « Cette dette est déjà entièrement remboursée. » de 2.4
  n'est plus utilisé : une dette soldée ouvre son détail, qui affiche
  « Entièrement remboursée » (D1, D3). Le texte a été retiré des ARB.
- Le formulaire de remboursement de 2.4 est maintenant une sous-route du
  détail (`/debts/:id/repay`) ; la route `/debts/:id` est déclarée après
  `/debts/people` pour ne pas l'avaler.
