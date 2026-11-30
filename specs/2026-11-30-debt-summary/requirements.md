# Étape 3.2 — Résumé des dettes : exigences

Branche : `feat/debt-summary` · Roadmap : étape 3.2 · Date : 2026-11-30

## Contexte

L'Accueil montre depuis 3.1 le résumé du mois (revenus, dépenses, solde par
devise). Les dettes et créances (étape 2) ont leur onglet, avec un total
par sens et un nombre de retards (`DebtTotals`, `totalsOf`, statut calculé
de 2.5). Mais il faut ouvrir l'onglet Dettes pour savoir combien on doit
et combien on attend. Cette étape ajoute à l'Accueil le **résumé des
dettes** : ce que je dois, ce qu'on me doit, combien sont en retard
(mission, problème 2 : « qui me doit quoi ? »).

## Périmètre

### Inclus

1. Une carte **« Dettes »** sur l'Accueil, sous les cartes du mois.
2. Deux lignes : **« Je dois »** et **« On me doit »**, reste ouvert par
   devise, et **nombre en retard** par sens.
3. Toucher une ligne ouvre l'onglet **Dettes** sur ce sens.
4. Mise à jour en direct (nouvelle dette, remboursement, suppression,
   « Annuler »).
5. Refonte des états vides de l'Accueil pour que la carte des dettes reste
   visible.
6. Textes FR/EN.

### Exclus (phases suivantes)

- Graphique par catégorie → 3.3 ; évolution sur 6 mois → 3.4.
- Rappels d'échéance → 7.2.
- Filtre « en retard » dans l'onglet Dettes.
- Conversion entre devises (jamais) ; totaux multi-devises avancés → 7.4.
- Aucune migration de schéma.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Une seule carte **« Dettes »**, **sous** les cartes du résumé du mois, dans le même défilement. Elle montre l'état **au jour d'aujourd'hui** (`clockProvider`) et **ne dépend pas** du mois choisi. | Les dettes sont un état courant, pas un flux mensuel ; le sélecteur de mois reste près de ses cartes. |
| D2 | Deux lignes : **« Je dois »** (montants signés −, couleur du texte) et **« On me doit »** (montants signés +, vert, règle D6 de 1.4). Chaque ligne liste le reste ouvert **par devise** : devise par défaut d'abord, puis l'ordre des codes ; jamais d'addition entre devises. Sous le libellé, **« dont N en retard »** en rouge si N > 0 (texte de 2.5). Une ligne sans dette ouverte affiche « Rien » en couleur atténuée. | Les deux côtés d'un coup d'œil, avec les mêmes signes et couleurs que l'onglet Dettes. |
| D3 | **Dette ouverte** = non supprimée et statut ≠ **soldée** (2.5). Les soldées sont exclues, même en trop-perçu (reste négatif) : elles ne diminuent pas le total. Les retards suivent le statut calculé (échéance dépassée, à partir du lendemain). Données : `debtsProvider` + `DebtTotals` / statut existants ; rien de nouveau en SQL. | Le total répond à « combien reste-t-il à régler ? » ; réutilise des calculs déjà testés. |
| D4 | **Toucher une ligne** : `debtTabProvider` passe sur ce sens, puis bascule sur l'onglet Dettes. Le réglage « afficher les soldées » (2.8) n'est pas modifié. | Passer du total au détail en un geste. |
| D5 | La carte est **toujours affichée** quand au moins une dette est ouverte, même si l'application ou le mois n'a aucune transaction ; elle est **masquée** s'il n'y a aucune dette ouverte. Les états vides de 3.1 deviennent des **cartes** en tête de liste (même texte, même bouton « Ajouter une dépense ») au lieu d'occuper tout l'écran. | Un utilisateur qui ne note que des dettes voit quand même son résumé ; l'Accueil reste épuré sans dette. |
| D6 | Pendant le chargement ou en erreur des dettes, la carte n'est pas affichée ; le reste de l'Accueil n'est pas bloqué. | Les deux résumés sont indépendants. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures, jamais de `double` ; jamais d'addition entre
  devises.
- Statuts et soldes calculés, jamais stockés.
- Hors-ligne ; aucune donnée ne quitte l'appareil.
- Pas de migration de schéma.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).
- Riverpod pour l'état.

## Ajustements pendant l'implémentation

- **Titre de la carte** : « Dettes en cours » (EN « Open debts ») plutôt
  que « Dettes », pour dire que les soldées n'y sont pas (D3).
- **D4** : l'écran Dettes, gardé en vie par son onglet, ne lisait le
  sous-onglet mémorisé qu'à sa création ; il écoute maintenant
  `debtTabProvider` pour suivre le sens touché sur l'Accueil.
