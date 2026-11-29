# Étape 1.6 — Filtres : exigences

Branche : `feat/transaction-filters` · Roadmap : étape 1.6 · Date : 2026-11-29

## Contexte

L'onglet Transactions montre tout l'historique, groupé par jour et chargé
par pages (étape 1.3). Les transactions se saisissent, se modifient et se
suppriment (étapes 1.2 à 1.5). Pour savoir « où passe son argent », la
mission demande de pouvoir **filtrer** : par période (mois), par type et par
catégorie.

Le tableau de bord (étape 3) donnera les résumés du mois. Ici, le total de
la sélection répond déjà à la question la plus directe : « combien ai-je
dépensé en alimentation en novembre ? ».

## Périmètre

### Inclus

1. Une rangée de **puces de filtre** sous la barre de titre de l'onglet
   Transactions : Mois, Type, Catégories, et « Effacer » quand un filtre est
   actif.
2. **Mois** : désactivé par défaut (liste complète) ; une fois activé, une
   barre « ‹ novembre 2026 › » permet de passer au mois précédent ou
   suivant.
3. **Type** : Tout, Dépenses ou Revenus.
4. **Catégories** : une ou plusieurs, choisies dans une feuille du bas.
5. **Total de la sélection** en tête de liste quand un filtre est actif :
   revenus, dépenses et solde, par devise.
6. État vide propre aux filtres.

### Exclus (phases suivantes)

- Filtre par plage de dates libre, par montant, par note → plus tard (la
  recherche texte est l'étape 7.1).
- Filtres retenus après la fermeture de l'application.
- Graphiques et comparaisons entre mois → étape 3.
- Filtre par source (manuel / SMS) → étape 4, si besoin.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Un objet immuable `TransactionFilter` : mois (année + mois, facultatif), type (facultatif), ensemble d'`id` de catégories (vide = toutes). Sans aucun critère, il est « inactif ». | Un seul objet à passer aux requêtes, facile à comparer et à tester. |
| D2 | Les filtres vivent **en mémoire** dans un provider Riverpod : ils tiennent en changeant d'onglet, et se réinitialisent au redémarrage de l'application. | Rien à stocker ni à synchroniser ; on ne retrouve pas une liste filtrée sans s'en souvenir. |
| D3 | Les filtres s'appliquent **en SQL**, dans la requête paginée et dans les totaux. Changer de filtre remet la pagination à 100. | La pagination et les totaux restent justes ; l'index `(deleted_at, date)` sert aussi au filtre par mois. |
| D4 | Le **total du jour** suit les filtres : avec le filtre « Alimentation », l'en-tête de jour donne le total de l'alimentation ce jour-là. | L'en-tête reste cohérent avec les lignes affichées sous lui. |
| D5 | Puce **Mois** : la toucher active le mois **en cours** et affiche sous les puces une barre « ‹ novembre 2026 › ». La flèche › est inactive sur le mois en cours. Toucher la puce active la désactive. Le libellé du mois est localisé (« November 2026 » en anglais). | Le cas le plus courant (ce mois-ci) en une touche ; la navigation mois par mois couvre le reste. |
| D6 | Puce **Type** : un menu Tout / Dépenses / Revenus ; la puce affiche le choix (« Dépenses »). | Trois choix exclusifs, un seul geste. |
| D7 | Puce **Catégories** : une feuille du bas avec la liste des catégories (icône, couleur, nom) et des cases à cocher, plus « Tout effacer » et « Appliquer ». Si un type est choisi, seules ses catégories sont proposées, et les catégories de l'autre type déjà cochées sont retirées du filtre. La puce affiche le nom de la catégorie s'il n'y en a qu'une, sinon « 3 catégories ». | Choix multiple sans encombrer l'écran ; jamais de filtre contradictoire (type Revenus + catégorie Alimentation). |
| D8 | Puce **Effacer** : visible seulement si un filtre est actif ; remet tous les filtres à zéro. | Retour rapide à la liste complète. |
| D9 | **Total de la sélection** : avec un filtre actif, une carte en tête de liste (qui défile avec elle) affiche « Revenus +X », « Dépenses −Y » et « Solde ±Z » pour chaque devise présente, calculés en SQL sur **toutes** les transactions filtrées, pas seulement celles chargées. Les couleurs suivent la règle D6 de 1.4 (vert pour le positif). | Répond à « combien ce mois-ci, dans cette catégorie ? » sans attendre le tableau de bord. |
| D10 | État vide filtré : « Aucune transaction ne correspond à ces filtres » avec un bouton « Effacer les filtres ». Il remplace le message « Aucune dépense ni rentrée d'argent pour le moment », qui reste réservé à la liste vraiment vide. | L'utilisateur comprend pourquoi la liste est vide et en sort en une touche. |
| D11 | Une transaction ajoutée, modifiée ou restaurée qui ne correspond pas aux filtres **n'apparaît pas**. Le message de confirmation s'affiche quand même, sans retirer les filtres. | Comportement prévisible : les filtres décident de ce qui est affiché. |

## Contraintes héritées (mission et stack)

- Hors-ligne, aucune donnée ne quitte l'appareil.
- Jamais de `double` dans les totaux (somme en unités mineures entières).
- Jamais d'addition entre devises.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).
- Pas de migration.

## Notes d'implémentation

- Changer de filtre relance la requête ; pendant les quelques millisecondes
  du rechargement, l'ancienne liste reste affichée au lieu d'un indicateur
  de chargement, pour éviter un clignotement.
- Les catégories proposées dans la feuille sont les catégories actives ;
  une transaction dont la catégorie a été supprimée ne peut donc pas être
  isolée par le filtre Catégories (elle reste visible sans ce filtre).
- `formatSigned` a été déplacé dans `amount_format.dart`, utilisé par la
  liste et par la carte du total.
