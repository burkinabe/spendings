# Étape 3.3 — Graphique par catégorie : exigences

Branche : `feat/category-chart` · Roadmap : étape 3.3 · Date : 2026-11-30

## Contexte

L'Accueil montre le résumé du mois choisi (3.1 : revenus, dépenses, solde
par devise) et les dettes ouvertes (3.2). Il dit combien on a dépensé,
mais pas **où** est allé l'argent. Cette étape ajoute la **répartition des
dépenses du mois par catégorie**, en graphique : la réponse directe à « où
va mon argent ? » (mission, problème 1). La stack prévoit `fl_chart` pour
les graphiques ; il n'est pas encore dans le projet.

## Périmètre

### Inclus

1. Ajout de la dépendance **`fl_chart`**.
2. Une carte **« Dépenses par catégorie »** sur l'Accueil : anneau
   (*donut*) aux couleurs des catégories, total au centre.
3. Sous l'anneau, une **légende en liste** : icône, nom, montant,
   pourcentage, du plus gros au plus petit ; les 5 premières catégories
   puis « Autres ».
4. Toucher une ligne ouvre **Transactions filtré** sur le mois et la (ou
   les) catégorie(s).
5. Devise par défaut uniquement, avec une mention des autres devises.
6. Textes FR/EN.

### Exclus (phases suivantes)

- Évolution sur 6 mois → 3.4.
- Revenus par catégorie.
- Un graphique par devise ou un choix de devise ; conversion (jamais) ;
  totaux multi-devises avancés → 7.4.
- Toucher une part de l'anneau (seule la liste est interactive).
- Aucune migration de schéma.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | La carte se place **entre** les cartes du résumé du mois et la carte des dettes. Elle suit le **mois choisi** par le sélecteur de l'Accueil (D1 de 3.1). | Elle détaille le mois affiché ; les dettes, indépendantes du mois, restent en bas. |
| D2 | **Dépenses uniquement**, de la **devise par défaut** (1.8) uniquement : jamais d'addition ni de conversion entre devises. Si le mois a des dépenses dans d'autres devises, une mention sous la liste : « Dépenses en EUR non incluses » (codes dans l'ordre, séparés par des virgules). | Exactitude ; le cas courant (une devise) reste simple. |
| D3 | Totaux calculés **en SQL** (`SUM` par catégorie, entiers en unités mineures) sur les dépenses actives du mois, en direct. Les transactions supprimées sont exclues ; les catégories **archivées** apparaissent normalement (leurs dépenses ont eu lieu). Une transaction dont la catégorie est introuvable compte dans « Autres ». | Totaux justes ; aucune dépense perdue. |
| D4 | **Regroupement** : catégories triées par montant décroissant (à égalité, dans l'ordre des catégories) ; les **5 premières** affichées, le reste regroupé en **« Autres »** (gris, icône neutre), seulement s'il reste au moins 2 catégories ; avec exactement 6, toutes sont affichées. | Un anneau lisible ; pas d'« Autres » qui ne contiendrait qu'une catégorie. |
| D5 | **Pourcentages** entiers, arrondis par la **méthode du plus fort reste** : leur somme fait toujours **100 %**. Une part non nulle dont le pourcentage arrondi vaut 0 s'affiche « < 1 % ». | Pas de « 99 % » ou « 101 % » au total. |
| D6 | **Anneau** `fl_chart` (`PieChart` avec un rayon central), une part par ligne de la légende, aux couleurs des catégories ; au centre le **total** des dépenses du mois dans la devise par défaut. Pas d'animation à la mise à jour au-delà de celle par défaut de `fl_chart`. Libellé d'accessibilité : « Dépenses par catégorie, total X ». | Lecture immédiate ; la liste porte les détails. |
| D7 | **Toucher une ligne** : filtre des transactions remplacé par **ce mois + cette catégorie** (type « Dépenses ») ; pour « Autres », ce mois + toutes les catégories regroupées. Puis onglet Transactions. | Du total au détail en un geste, comme la carte du mois (D5 de 3.1). |
| D8 | La carte est **masquée** si le mois n'a aucune dépense dans la devise par défaut (le résumé du mois ou son état vide suffit). Masquée aussi pendant le chargement ou en erreur. | Pas de graphique vide. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures, jamais de `double` pour l'argent (les
  `double` ne servent qu'à la géométrie de l'anneau).
- Hors-ligne ; aucune donnée ne quitte l'appareil.
- Pas de migration de schéma.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN), montants
  et pourcentages localisés.
- `fl_chart` pour les graphiques (tech-stack) ; Riverpod pour l'état.

## Ajustements pendant l'implémentation

- **D4** : à égalité de montant, ordre des catégories (`sortOrder`) plutôt
  que par nom : le nom affiché dépend de la langue.
- **D5** : « < 1 % » pour toute part non nulle dont le pourcentage arrondi
  vaut 0 (une part de 0,5 % pile peut tomber à 0 avec le plus fort reste).
- **Carte du mois (3.1)** : le test à 360 dp a révélé que le montant
  débordait à côté de son libellé avec un mois d'environ un milliard de
  F CFA. Le montant se réduit désormais s'il ne tient pas (comme ceux du
  graphique).
