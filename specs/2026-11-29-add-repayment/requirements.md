# Étape 2.4 — Ajouter un remboursement : exigences

Branche : `feat/add-repayment` · Roadmap : étape 2.4 · Date : 2026-11-29

## Contexte

La mission : « On m'a remboursé une partie, mais combien reste-t-il ? ».
Depuis l'étape 2.3, chaque liste « Je dois » / « On me doit » affiche un
reste à payer, calculé par `remaining(debt, repayments)` mais égal au
montant initial faute de remboursements. Cette étape permet d'enregistrer
un **remboursement partiel ou total** sur une dette ou une créance ; le
reste et les totaux en tiennent compte aussitôt.

L'historique des remboursements, leur modification et leur suppression
viendront avec le détail d'une dette (2.6) ; le statut (soldé, en
retard…) avec l'étape 2.5.

## Périmètre

### Inclus

1. Table synchronisée **`repayments`**, migration v6 → v7.
2. **Formulaire** de remboursement, ouvert en touchant une dette.
3. Montant limité au **reste**, bouton « Tout rembourser ».
4. Reste et totaux recalculés en direct.
5. « **Annuler** » pendant 5 s après l'ajout.
6. Textes FR/EN.

### Exclus (phases suivantes)

- Historique, modification et suppression d'un remboursement, détail
  d'une dette → 2.6.
- Statut affiché (en cours, partiellement remboursé, soldé, en retard)
  → 2.5 ; masquer les dettes soldées → 2.8.
- Transaction (dépense ou revenu) créée par un remboursement.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Table **`repayments`** avec `SyncColumns` : `debt_id` (UUID, sans clé étrangère SQL), `amount_minor` (> 0), `currency` (toujours celle de la dette), `date` (jour civil), `note` (200 caractères au plus). Index `(debt_id, deleted_at)`. Migration **v6 → v7**. | Modèle de `tech-stack.md` ; la devise est stockée pour que chaque ligne reste lisible seule (synchronisation, export). |
| D2 | **Reste** = montant de la dette − somme des remboursements **non supprimés**, calculé en SQL (somme par dette) et passé à `remaining()` de 2.3. Les listes et les cartes de total l'utilisent ; elles se mettent à jour en direct. | Une seule règle de calcul ; exact quel que soit le nombre de remboursements. |
| D3 | **Accès** : toucher une dette dans « Je dois » / « On me doit » ouvre le formulaire de remboursement (route `/debts/:id/repay`, au-dessus des onglets). En 2.6, la ligne ouvrira le détail, qui portera ce bouton. | Le geste le plus direct en attendant le détail. |
| D4 | **Formulaire** : en tête, un rappel de la dette (personne, sens, date, montant initial, **reste**). Champs : montant (focus automatique, **devise de la dette**, non modifiable), bouton « **Tout rembourser** » qui remplit le reste, date (aujourd'hui par défaut), note. Titre : « Remboursement versé » (je dois) ou « Remboursement reçu » (on me doit). | On voit ce qui reste avant de saisir ; le cas « tout est payé » en une touche. |
| D5 | **Montant** : règles de saisie des transactions (`parseAmount`), et **au plus le reste** : au-delà, « Le reste à payer est de 5 000 CFA. » Le repository vérifie la même règle dans une transaction SQL (pas de dépassement même si deux ajouts se croisent). | Pas de trop-perçu : le reste ne devient jamais négatif. |
| D6 | **Date** : pas avant la date de la dette ni après aujourd'hui ; sinon « La date doit être entre le jour de la dette et aujourd'hui. » | Un remboursement suit la dette. |
| D7 | **Dette soldée** (reste 0) : la ligne affiche un reste de 0 ; la toucher n'ouvre pas le formulaire mais affiche « Cette dette est déjà entièrement remboursée. » | Rien à rembourser ; la modification viendra en 2.6. |
| D8 | Après l'enregistrement : retour à la liste, message « Remboursement enregistré » avec « **Annuler** » pendant 5 s, qui supprime logiquement le remboursement (`deleted_at`). | Corriger une erreur de saisie tout de suite, comme pour les transactions (1.5). |
| D9 | Dette introuvable ou supprimée à l'ouverture : état vide « Cette dette n'existe plus. » | Même comportement que les autres formulaires. |
| D10 | Aucune transaction n'est créée. La carte de total compte toujours toutes les dettes, soldées comprises (le filtre viendra en 2.8). | Registres séparés (D10 de 2.2) ; périmètre maîtrisé. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures entières ; jamais d'addition entre devises.
- Statut calculé, jamais stocké.
- Toute table synchronisée garde `SyncColumns` ; pas de clé étrangère SQL.
- Migration Drift avec schéma exporté et test de migration.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).

## Notes d'implémentation

- La somme des remboursements par dette vient d'une sous-requête SQL
  (`GROUP BY debt_id`) jointe à la liste des dettes ; `DebtWithPerson`
  porte désormais `repaid`, et `rest` passe par `remaining()` de 2.3.
- `DebtTotals.of` reçoit maintenant les restes (`Money`) plutôt que les
  dettes.
- Le sélecteur de date du formulaire est borné (jour de la dette →
  aujourd'hui) ; la règle est aussi vérifiée par le repository, qui
  refuse avec `RepaymentRefused` (dette absente, montant, dépassement,
  date).
- Si un autre remboursement passe entre l'ouverture et l'enregistrement,
  le formulaire relit le reste et affiche l'erreur de dépassement.
- Comme en v4 à v6, l'export du schéma v7 est retombé en analyse
  statique : la ligne `default_dart` de `transactions.source` a été remise
  à sa forme habituelle avant tout commit.
