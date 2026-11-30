# Étape 3.1 — Résumé du mois : exigences

Branche : `feat/month-summary` · Roadmap : étape 3.1 · Date : 2026-11-30

## Contexte

L'onglet Accueil (tableau de bord) est encore vide : il n'affiche que le
mois en cours et « dashboardEmpty ». Les transactions se saisissent, se
listent et se filtrent (étape 1), et le filtre par mois de 1.6 donne déjà,
en SQL, les totaux revenus / dépenses / solde par devise
(`TransactionRepository.watchSummary`). Cette étape remplit l'Accueil avec
le **résumé du mois** : la première réponse à « où va mon argent ? »
(mission, problème 1).

## Périmètre

### Inclus

1. Carte de **résumé du mois** sur l'Accueil : revenus, dépenses, solde.
2. **Navigation entre les mois** : « ‹ novembre 2026 › ».
3. Une carte **par devise** présente dans le mois.
4. Toucher une carte ouvre **Transactions filtré sur ce mois**.
5. États vides : aucune transaction du tout, aucune transaction ce mois-ci.
6. Textes FR/EN.

### Exclus (phases suivantes)

- Résumé des dettes → 3.2 ; graphique par catégorie → 3.3 ; évolution sur
  6 mois → 3.4.
- Comparaison avec le mois précédent.
- Conversion entre devises (jamais) ; totaux multi-devises avancés → 7.4.
- Aucune migration de schéma.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | L'Accueil affiche, sous la barre de titre, un sélecteur **« ‹ novembre 2026 › »** (libellé localisé). Au démarrage : le **mois en cours** (jour de `clockProvider`). La flèche › est inactive sur le mois en cours ; ‹ remonte sans limite. Le mois choisi vit **en mémoire** (provider Riverpod) : il tient en changeant d'onglet, et revient au mois en cours au redémarrage. | Le mois en cours en priorité ; les mois passés à un geste ; même règle que le filtre par mois (D2 et D5 de 1.6). |
| D2 | **Carte de résumé** : trois lignes « Revenus +X », « Dépenses −Y », « Solde ±Z » ; le solde en grand. Couleurs : revenus et solde positif en vert (règle D6 de 1.4), dépenses et solde négatif dans la couleur du texte. | Lecture immédiate ; mêmes couleurs que la liste des transactions. |
| D3 | **Une carte par devise** présente dans le mois : la **devise par défaut** (1.8) d'abord, puis les autres dans l'ordre des codes. Les montants ne sont **jamais additionnés entre devises**. Si seule la devise par défaut est présente, une seule carte, sans mention de devise en titre ; avec plusieurs, chaque carte porte le code de sa devise. | Exactitude ; pas de conversion ; le cas courant (une devise) reste épuré. |
| D4 | Les totaux viennent de **`watchSummary`** (SQL, entiers en unités mineures) avec un `TransactionFilter` limité au mois : rien de nouveau en SQL. Les transactions supprimées sont exclues. Mise à jour **en direct** après ajout, modification, suppression ou « Annuler ». | Réutilise une requête déjà testée ; totaux toujours justes. |
| D5 | **Toucher une carte** : bascule sur l'onglet Transactions avec le filtre remplacé par **« ce mois uniquement »** (type et catégories effacés). | Passer du total au détail en un geste ; le résultat correspond exactement à la carte. |
| D6 | **États vides** : aucune transaction dans l'application → « Ajoutez votre première dépense » avec un bouton « Ajouter une dépense » (formulaire de 1.2). Transactions ailleurs mais aucune ce mois-ci → carte « Aucune transaction en novembre 2026 » ; la navigation reste active. | Le nouvel utilisateur sait quoi faire (mission : première dépense en moins d'une minute) ; un mois vide n'est pas une erreur. |
| D7 | Le titre de l'Accueil reste « Accueil » ; la ligne du mois sous le titre est remplacée par le sélecteur de D1. | Pas de doublon du mois. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures, jamais de `double` ; jamais d'addition entre
  devises.
- Hors-ligne ; aucune donnée ne quitte l'appareil.
- Pas de migration de schéma.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN), mois et
  montants localisés.
- Riverpod pour l'état ; `fl_chart` n'est pas nécessaire ici (graphiques en
  3.3 et 3.4).
