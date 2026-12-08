# Multi-devises (étape 7.4)

Les deux graphiques de l'Accueil (« Dépenses par catégorie » et « Évolution
sur 6 mois ») s'affichent dans **une seule devise à la fois**. Les cartes du
mois, elles, montraient déjà une carte par devise.

## Règles

- Aucune conversion, aucun taux de change, aucun accès réseau : les montants de
  devises différentes ne sont jamais additionnés.
- Devises proposées : celles qui ont au moins une transaction dans le mois
  affiché (dépenses) ou dans la fenêtre de 6 mois, la devise par défaut
  d'abord, les autres par code.
- Avec moins de deux devises, aucune rangée de puces et aucun code dans les
  titres : l'Accueil est inchangé.
- Avec deux devises ou plus, une rangée de puces (une par devise) apparaît
  au-dessus des graphiques ; le choix s'applique aux deux. Les titres portent
  le code, par exemple « Dépenses par catégorie · EUR ».
- Devise affichée : le choix s'il est encore proposé, sinon la devise par
  défaut, sinon la première devise présente.
- Le choix reste en mémoire seulement : il n'est pas stocké (aucune écriture
  dans `app_meta`) et redevient la devise par défaut au lancement suivant.

## Limite connue

Toucher une part du graphique ouvre la liste des transactions filtrée par
catégorie et par mois, sans filtre de devise.

## Essai sur appareil

1. Ajouter des dépenses dans deux devises le même mois : la rangée de puces
   apparaît ; chaque puce change les deux graphiques et leurs titres.
2. Changer de mois : le choix est conservé tant que la devise est proposée.
3. Relancer l'app : la devise par défaut est de nouveau affichée.
4. Avec une seule devise : aucune rangée.
