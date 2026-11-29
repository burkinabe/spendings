# Étape 2.3 — Listes « Je dois » / « On me doit » : exigences

Branche : `feat/debt-lists` · Roadmap : étape 2.3 · Date : 2026-11-29

## Contexte

Depuis l'étape 2.2, l'onglet Dettes affiche toutes les dettes et créances
dans une seule liste. La mission demande de savoir d'un coup d'œil
« combien je dois encore » et « combien on me doit » : cette étape sépare
les deux sens en deux listes, chacune avec le **reste à payer** de chaque
ligne et un total.

Les remboursements n'arrivent qu'à l'étape 2.4 : pour l'instant, le reste à
payer égale le montant initial. Le calcul est néanmoins isolé et testé dès
maintenant, pour que 2.4 n'ait qu'à y brancher les remboursements.

## Périmètre

### Inclus

1. Deux onglets **« Je dois »** et **« On me doit »** dans l'onglet Dettes.
2. Une **carte de total** en tête de chaque liste : reste par devise et
   nombre de lignes.
3. Le **reste à payer** sur chaque ligne, via un calcul isolé.
4. États vides propres à chaque liste.
5. Le bouton « + » préselectionne le sens de la liste affichée.

### Exclus (phases suivantes)

- Saisie des remboursements → 2.4 ; statut → 2.5 ; détail → 2.6 ;
  solde par personne → 2.7.
- Tri par échéance, masquer les soldées → 2.8.
- Totaux des dettes au tableau de bord → 3.2.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Sous la barre de l'onglet Dettes, un `TabBar` **« Je dois » / « On me doit »** ; on passe de l'un à l'autre en touchant l'onglet ou en glissant. « Je dois » est affiché au départ. L'icône « Personnes » reste dans la barre. | Deux registres séparés, comme le demande la mission. |
| D2 | Le sous-onglet choisi est **gardé en mémoire** quand on change d'onglet principal ; il revient à « Je dois » au redémarrage. | Même logique que les filtres (1.6). |
| D3 | **Reste à payer** : fonction pure `remaining(debt, repayments)` = montant − somme des remboursements (même devise), en unités mineures, **sans plafond** (un trop-perçu donne un reste négatif, que le statut de 2.5 interprétera). Sans remboursement, elle vaut le montant. | Calcul testable, prêt pour 2.4 ; jamais de `double`. |
| D4 | **Carte de total** en tête de chaque liste (elle défile avec la liste) : « Reste à payer » (Je dois) ou « Reste à recevoir » (On me doit), une ligne par devise présente, et le nombre de lignes (« 3 dettes », « 1 créance »). Les devises ne sont **jamais additionnées**. Le total est calculé sur toutes les dettes de la liste (non paginée). | Répond à « combien je dois encore ? » sans attendre le tableau de bord. |
| D5 | **Ordre** : la plus récente d'abord (date, puis dernière modification), comme en 2.2. | Le tri par échéance est l'objet de 2.8. |
| D6 | **Ligne** : pastille et nom de la personne ; sous-titre : date de la dette, et l'échéance si elle existe (« 20 nov. 2026 · échéance 15 déc. 2026 ») — le sens n'est plus répété ; à droite, le **reste** signé : « −20,00 € » dans Je dois, « +15 000 CFA » en vert dans On me doit. | Le sous-onglet dit déjà le sens ; la date aide à reconnaître la dette. |
| D7 | **États vides** par liste : « Vous ne devez rien pour le moment. » / « Personne ne vous doit rien pour le moment. », avec un bouton « Ajouter une dette » / « Ajouter une créance » qui ouvre le formulaire avec ce sens. Les personnes restent accessibles par l'icône de la barre. | Chaque liste a son message ; un geste pour la remplir. |
| D8 | Le bouton **« + »** ouvre le formulaire avec le sens de la liste affichée (`/debts/new?direction=owed_to_me`) ; on peut toujours le changer. Après l'enregistrement, l'onglet affiche la liste du sens enregistré et le message de 2.2. | On ajoute là où l'on regarde ; on voit tout de suite ce qu'on vient d'ajouter. |

## Contraintes héritées (mission et stack)

- Montants en unités mineures ; jamais d'addition entre devises.
- Statut calculé, jamais stocké.
- Pas de migration de schéma dans cette étape.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).

## Notes d'implémentation

- Les totaux sont calculés en Dart sur la liste chargée (non paginée),
  avec `remaining()` : l'étape 2.4 n'aura qu'à lui passer les
  remboursements de chaque dette.
- L'ancien état vide global de l'onglet (« Ce que vous devez et ce qu'on
  vous doit apparaîtra ici », avec le bouton « Personnes ») est remplacé
  par les états vides de chaque liste ; les personnes restent accessibles
  par l'icône de la barre. Le texte `debtsEmpty` a été retiré des ARB.
- Chaque liste garde sa position de défilement (`PageStorageKey`) quand on
  passe de l'une à l'autre.
