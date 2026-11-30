# Étape 3.4 — Évolution mensuelle : exigences

Branche : `feat/monthly-trend` · Roadmap : étape 3.4 · Date : 2026-11-30

## Contexte

L'Accueil montre, pour le mois choisi, le résumé (3.1), la répartition des
dépenses par catégorie (3.3) et les dettes ouvertes (3.2). Il manque la
**tendance** : est-ce que je dépense plus ou moins que les mois
précédents, et plus ou moins que je ne gagne ? Cette étape ajoute un
graphique **revenus vs dépenses sur 6 mois**, dernière étape du tableau de
bord (mission, problème 1). `fl_chart` est déjà dans le projet (3.3).

## Périmètre

### Inclus

1. Une carte **« Évolution sur 6 mois »** sur l'Accueil : barres groupées
   par mois, revenus et dépenses côte à côte.
2. Les 6 mois qui **se terminent au mois choisi** ; ‹ › déplace la
   fenêtre.
3. Toucher un mois le choisit dans le sélecteur de l'Accueil.
4. Devise par défaut uniquement, avec une mention des autres devises.
5. Description pour les lecteurs d'écran.
6. Textes FR/EN.

### Exclus (phases suivantes)

- Période réglable (3, 12 mois…), solde en courbe, moyenne.
- Un graphique par devise ; conversion (jamais) ; totaux multi-devises
  avancés → 7.4.
- Info-bulle au toucher d'une barre.
- Aucune migration de schéma.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | La carte se place **sous le graphique par catégorie** et **au-dessus des dettes**. Elle couvre les **6 mois se terminant au mois choisi** (inclus) : avec novembre 2026, de juin à novembre 2026. ‹ › déplace la fenêtre d'un mois. | Le mois choisi garde le contexte de ses 5 prédécesseurs ; rien de nouveau à apprendre. |
| D2 | **Barres groupées** (`fl_chart` `BarChart`) : pour chaque mois, une barre **revenus** (vert, règle D6 de 1.4) et une barre **dépenses** (couleur atténuée du texte), côte à côte. Sous chaque groupe, le mois abrégé (« juin », « juil. »…), localisé. Le mois choisi (toujours le dernier groupe) a son libellé en gras. Une légende « Revenus » / « Dépenses » sous le graphique. | Comparer revenus et dépenses d'un mois et d'un mois à l'autre d'un seul coup d'œil. |
| D3 | **Axe vertical** de 0 au plus grand montant de la fenêtre, avec quelques graduations en format **compact localisé** (« 250 k », « 1,2 M ») dans la devise par défaut. Les `double` ne servent qu'à la géométrie et aux graduations, jamais aux totaux. | Lisible sur un téléphone, même avec de grands montants. |
| D4 | **Données** : une seule requête SQL, revenus et dépenses **par mois et par devise** sur la fenêtre (entiers en unités mineures), transactions supprimées exclues, en direct. Un mois sans transaction a 0 et 0 (barres absentes, mois toujours affiché). Seule la **devise par défaut** est tracée ; si la fenêtre a des transactions dans d'autres devises, une mention : « Revenus et dépenses en EUR non inclus ». | Totaux justes ; pas d'addition entre devises ; même règle qu'en 3.3. |
| D5 | **Toucher un groupe** (n'importe où dans sa colonne) choisit ce mois dans le sélecteur de l'Accueil : tout l'Accueil passe à ce mois, et la fenêtre se termine désormais à ce mois. | Explorer un mois passé en un geste. |
| D6 | **Accessibilité** : le graphique a une description qui liste chaque mois : « juin 2026 : revenus 250 000 F CFA, dépenses 180 000 F CFA ; … ». Chaque groupe est annoncé comme un bouton « Choisir juin 2026 ». | Les chiffres restent accessibles sans voir les barres. |
| D7 | La carte est **masquée** si les 6 mois n'ont aucune transaction dans la devise par défaut, pendant le chargement ou en erreur. | Pas de graphique vide. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures, jamais de `double` pour l'argent.
- Hors-ligne ; aucune donnée ne quitte l'appareil.
- Pas de migration de schéma.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN), mois et
  montants localisés.
- `fl_chart` pour les graphiques ; Riverpod pour l'état.
