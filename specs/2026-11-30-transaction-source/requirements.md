# Étape 4.1 — Transactions avec source : exigences

Branche : `feat/transaction-source` · Roadmap : étape 4.1 · Date : 2026-11-30

## Contexte

L'étape 4 lit les SMS de confirmation Mobile Money (Android) pour proposer
des transactions à valider (mission, problème 5). Avant les parseurs (4.2,
4.3), la boîte « À valider » (4.5) et le canal natif (4.6–4.8), le modèle
de données doit savoir **d'où vient** une transaction et porter la
**référence de l'opérateur**.

Les colonnes `source` (`manual` / `sms`) et `externalRef` existent déjà
sur `transactions` depuis l'étape 1.2 (anticipation de la tech-stack),
mais rien ne les remplit : toute transaction est `manual`. Il manque aussi
la catégorie par défaut **« Frais Mobile Money »**, où iront les frais
(tech-stack : « les frais deviennent une dépense séparée »).

Cette étape **termine la couche de données** et rend les transactions SMS
reconnaissables à l'écran.

## Périmètre

### Inclus

1. Catégorie par défaut **« Frais Mobile Money »** (dépense).
2. Le dépôt sait **créer une transaction SMS** (source `sms` + référence
   opérateur) ; la modification garde source et référence.
3. **Index** sur la référence opérateur (migration v7 → v8).
4. Petit badge **« SMS »** sur ces transactions, dans la liste et le
   détail.
5. Textes FR/EN ; `docs/database.md` à jour.

### Exclus (phases suivantes)

- Parseurs → 4.2, 4.3 ; table `sms_imports` et dédoublonnage → 4.4 ;
  boîte « À valider » et frais en dépense séparée → 4.5 ; permissions et
  canal natif → 4.6–4.8.
- Aucun moyen, dans l'interface, de créer une transaction SMS : seul le
  code (et les tests) le peut jusqu'à 4.5.
- Filtre « SMS / manuelles » dans la liste.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Nouvelle catégorie par défaut de dépense, clé **`mobile_money_fees`**, nom « Frais Mobile Money » / « Mobile Money fees », icône portefeuille, couleur propre. Ajoutée **à la fin de la liste des catégories par défaut** (ordre 15) : aucune catégorie existante ne change d'ordre. Elle se comporte comme les autres : visible dans le formulaire et dans Catégories, renommable, archivable. | Cohérent avec 1.1 et 1.7 ; aucune règle spéciale à maintenir. |
| D2 | Ajout sur les installations existantes par le **remplissage habituel au démarrage** (`seedDefaultCategories`, `INSERT OR IGNORE` sur l'id déterministe) : jamais en double, jamais recréée si l'utilisateur l'a supprimée. | Mécanisme déjà prévu et testé (1.1). |
| D3 | Fonction `mobileMoneyFeesCategory` (pour 4.5) : la catégorie « Frais Mobile Money » si elle est active, sinon **« Autres dépenses »**, sinon la première catégorie de dépense active. | Les frais ont toujours une catégorie, même si l'utilisateur a archivé ou supprimé celle-ci. |
| D4 | `TransactionRepository.addTransaction` accepte `source` (défaut `manual`) et `externalRef`. Une référence n'est acceptée **qu'avec** la source `sms`, non vide et d'au plus 100 caractères (après `trim`). La modification (`updateTransaction`) **ne change jamais** source ni référence : une transaction SMS modifiée reste SMS. | Garde-fous simples ; la provenance ne se perd pas à l'édition. |
| D5 | Migration **v7 → v8** : index non unique `transactions(external_ref)` pour retrouver vite une transaction par référence (dédoublonnage en 4.4). Pas d'unicité en SQL : deux opérateurs peuvent produire la même référence, et une transaction supprimée garde la sienne ; la règle d'unicité appartient à 4.4. Aucune autre modification du schéma. | Prépare 4.4 sans figer une règle trop tôt. |
| D6 | Badge **« SMS »** (petite étiquette, icône message) sur les transactions de source `sms` : dans la ligne de la liste, à côté de la catégorie, et dans le détail / formulaire de modification avec la mention « Importée d'un SMS ». Rien ne change pour les transactions manuelles. Libellé d'accessibilité : « Importée d'un SMS ». | L'utilisateur sait d'où vient une ligne ; discret pour le cas courant. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures ; jamais de `double`.
- Les SMS ne quittent jamais le téléphone : cette étape ne lit aucun SMS
  et ne stocke aucun texte brut.
- Migration testée (Drift `make-migrations`, `docs/database.md`).
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).

## Ajustements pendant l'implémentation

- **D3** : `mobileMoneyFeesCategory` renvoie `null` si aucune catégorie de
  dépense n'est active (toutes archivées) ; 4.5 devra gérer ce cas.
- **D5** : le défaut SQL de `source` est écrit en littéral (`'manual'`)
  dans la table, au lieu de `TransactionSource.manual.name`. L'export du
  schéma v8 par `drift_dev` ne peut pas exécuter le code (Flutter est
  atteint par les imports) et recopiait l'expression telle quelle, ce qui
  ne compilait pas dans les schémas de test. Même valeur, même SQL ; un
  test vérifie que le défaut vaut `TransactionSource.manual`.
