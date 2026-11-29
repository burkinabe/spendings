# Étape 1.4 — Ajouter un revenu : exigences

Branche : `feat/add-income` · Roadmap : étape 1.4 · Date : 2026-11-29

## Contexte

La phase 1.2 a livré la saisie d'une dépense, et la phase 1.3 la liste
groupée par jour. Celle-ci sait déjà afficher un revenu en positif (D4 de
1.3), et la table `transactions` a déjà une colonne `type`, qui vaut
`expense` ou `income` (D1 de 1.2). Les catégories de revenu par défaut
existent depuis la phase 1.1 : salaire, commerce, cadeau reçu, autre revenu.

Il manque l'écran pour saisir un revenu, et une couleur qui distingue les
revenus des dépenses dans la liste. La mission demande de savoir « où va son
argent » : sans les rentrées, le solde n'a pas de sens.

## Périmètre

### Inclus

1. Le formulaire de saisie devient **générique** (dépense ou revenu), avec un
   sélecteur Dépense / Revenu en haut.
2. Les catégories proposées suivent le type choisi.
3. Enregistrement d'un revenu en local, avec le message « Revenu
   enregistré ».
4. **Couleur des revenus** : montants positifs en vert dans la liste (lignes
   et totaux du jour), et dans le champ montant du formulaire en mode Revenu.
5. Des **revenus dans les données de démo** : un salaire mensuel, plus
   quelques revenus ponctuels.

### Exclus (phases suivantes)

- Modifier ou supprimer une transaction → 1.5. Le formulaire générique est
  conçu pour y être réutilisé.
- Filtrer par type → 1.6.
- Choisir la devise → 1.8 (toujours XOF).
- Totaux du mois et solde → 3.1.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Un seul écran `TransactionFormScreen`, avec un `SegmentedButton` Dépense / Revenu sous la barre de titre, sur **Dépense par défaut**. Le titre suit le type : « Nouvelle dépense » ou « Nouveau revenu ». | La dépense reste en 3 interactions (règle de la mission) ; le revenu, moins fréquent, en demande 4. Un seul formulaire à maintenir, réutilisé en 1.5. |
| D2 | Changer de type **conserve** le montant, la date et la note, mais **efface la catégorie choisie** (les catégories de dépense et de revenu sont distinctes). | Pas de saisie perdue ; jamais de dépense rangée dans une catégorie de revenu. |
| D3 | La route reste `/transactions/new`, avec un paramètre facultatif `?type=income` qui ouvre le formulaire sur Revenu. Une valeur inconnue revient à Dépense. | Le bouton « + » ne change pas ; lien direct et tests possibles. |
| D4 | `addExpense` devient `addTransaction({required TransactionType type, …})`. Le repository n'impose pas que le type de la catégorie corresponde : c'est le rôle du formulaire. | Une seule écriture testée. Pas de contrôle en base, pour la même raison que D6 de 1.2 (catégorie supprimée ou arrivée par la synchro). |
| D5 | Les textes communs passent de `addExpense*` à `transactionForm*` (montant, catégorie, date, note, erreurs). Seuls le titre, le message de succès et le message d'erreur d'enregistrement existent en deux versions : dépense et revenu. | Clés ARB justes pour les deux types ; pas de doublons. |
| D6 | **Vert pour les revenus seulement.** Une `ThemeExtension` `AppColors` définit `income`, avec un vert différent en clair et en sombre (contraste ≥ 4,5:1 sur la surface). Les dépenses gardent la couleur du texte normal. Le total d'un jour est vert s'il est positif, neutre sinon. | Liste calme, revenus repérables d'un coup d'œil. La couleur s'ajoute au signe « + » / « − » sans le remplacer (accessibilité). |
| D7 | Le message après l'enregistrement dépend du type : « Dépense enregistrée » ou « Revenu enregistré ». Le formulaire se ferme avec le type enregistré au lieu de `true`. | L'onglet Transactions affiche le bon message sans relire la base. |
| D8 | Données de démo : un **salaire** chaque mois (montant fixe, le 28 ou la veille si le 28 tombe un dimanche), plus 0 à 3 revenus « Ventes et activité » ou « Cadeaux reçus » par mois (5 000 à 75 000 XOF, arrondis à 25). Les revenus sont tirés d'un générateur aléatoire **séparé**, avec des IDs `demo-income:<n>`. La suppression efface les deux séries d'IDs. | Les dépenses de démo déjà générées gardent les mêmes IDs : régénérer n'ajoute que les revenus. Les totaux du jour deviennent parfois positifs, ce qui permet de vérifier la couleur. |

## Contraintes héritées (mission et stack)

- Hors-ligne, aucune donnée ne quitte l'appareil.
- Jamais de `double` pour un montant.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).
- Pas de migration : le schéma v3 contient déjà `type`.
- Saisie d'une dépense toujours en 3 interactions au plus.
