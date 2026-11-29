# Étape 1.3 — Liste des transactions : exigences

Branche : `feat/transaction-list` · Roadmap : étape 1.3 · Date : 2026-11-28

## Contexte

La phase 1.2 a livré la saisie d'une dépense et une **liste provisoire** (50
dernières transactions, sans regroupement). Cette phase la remplace par la
vraie liste de l'onglet Transactions : triée par date, **groupée par jour**,
réactive, et capable de tenir le volume de plusieurs années de saisie ou d'un
import de SMS Mobile Money (étape 4).

La mission demande de savoir « où va son argent » : l'en-tête de chaque jour
affiche donc le total de la journée.

## Périmètre

### Inclus

1. Liste de **toutes** les transactions actives, de la plus récente à la plus
   ancienne, groupées par jour.
2. **En-tête de jour collant** : libellé de date et total du jour.
3. **Chargement par pages** au défilement (100 transactions de plus à
   l'approche du bas), en restant réactif aux ajouts.
4. Ligne de transaction : icône et couleur de la catégorie, nom de la
   catégorie, note, montant.
5. **Données de démo** (builds de débogage uniquement) : entrée dans
   Réglages pour générer ~300 dépenses sur 6 mois, et pour les supprimer.

### Exclus (phases suivantes)

- Saisie d'un revenu et couleurs revenu/dépense → 1.4 (la liste sait déjà
  afficher un revenu, voir D4).
- Toucher une ligne pour la modifier, glisser pour supprimer → 1.5.
- Filtres par mois, type, catégorie → 1.6.
- Recherche → 7.1.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Ordre : `date` décroissante, puis `updatedAt` décroissant, puis `id` (départage stable). | Reprend D5 de la phase 1.2 ; l'`id` rend l'ordre total, nécessaire à une pagination sans doublon ni trou. |
| D2 | **Pagination par limite croissante** : une seule requête réactive `watch(limit: n)`, `n` passant de 100 à 200, 300… quand l'utilisateur approche du bas (à moins d'un écran de la fin). Rien de plus n'est chargé quand le nombre reçu est inférieur à `n`. | Un ajout ou une modification réémet la requête : la liste reste juste sans gestion de curseurs. Coût acceptable : SQLite lit quelques centaines de lignes indexées. |
| D3 | **Total du jour calculé en SQL** (`SUM … GROUP BY date, currency`) sur les jours chargés, et non à partir des lignes chargées. | Une page peut s'arrêter au milieu d'une journée : le total affiché doit rester exact. |
| D4 | Total du jour **net et signé** : revenus en positif, dépenses en négatif (`−2 500 F CFA`). Plusieurs devises le même jour → un total par devise, séparés par « · ». | Prêt pour les revenus (1.4) ; jamais d'addition entre devises. |
| D5 | Libellé du jour : « Aujourd'hui », « Hier », sinon jour de la semaine + date (« samedi 21 novembre ») ; l'année est ajoutée si elle diffère de l'année en cours (« mardi 3 décembre 2024 »). Localisé FR/EN. | Lecture rapide des jours récents ; pas d'ambiguïté sur les années passées. |
| D6 | En-têtes **collants** (`SliverMainAxisGroup` + en-tête épinglé par jour). | Le jour et son total restent visibles en parcourant une longue journée. |
| D7 | La ligne n'affiche plus la date (portée par l'en-tête) ; elle montre catégorie, note (une ligne, tronquée) et montant signé. Catégorie supprimée ou introuvable → icône de repli et libellé « Catégorie inconnue ». Pas d'action au toucher avant 1.5. | Lisibilité ; robustesse face à la synchro (D6 de 1.2). |
| D8 | Le regroupement par jour est une **fonction pure** (`List<Transaction>` + totaux → `List<DayGroup>`), testée sans Flutter. | Logique testable ; widget simple. |
| D9 | Données de démo : visibles seulement si `kDebugMode` (via un provider remplaçable dans les tests) ; **déterministes** (graine fixe) ; IDs en UUID v5 dérivés de `demo-<n>`, donc régénérer n'ajoute rien (`INSERT OR IGNORE`) et « Supprimer les données de démo » efface exactement ces lignes (suppression réelle, après confirmation). | Vérifier le défilement et le regroupement sur le Pixel sans saisie manuelle, sans risque pour les vraies données ni pour la version publiée. |
| D10 | Les dépenses de démo utilisent les catégories par défaut, des montants XOF réalistes (100 à 50 000), 0 à 4 dépenses par jour (≈ 1,9 en moyenne) sur les 6 derniers mois, une note sur environ une sur trois. | Données crédibles pour juger l'affichage. |
| D11 | L'indicateur de chargement en bas de liste n'apparaît que **pendant** le chargement d'une page (`isLoadingMore`), pas tant qu'il reste des pages. *(Ajouté pendant l'implémentation.)* | La page suivante est demandée un écran avant la fin : un indicateur permanent tournerait hors écran pour rien. |

## Contraintes héritées (mission et stack)

- Hors-ligne, aucune donnée ne quitte l'appareil.
- Jamais de `double` dans les totaux (somme en unités mineures entières).
- Textes de l'interface uniquement via les fichiers ARB (FR, EN), y compris
  ceux des données de démo.
- Pas de nouvelle migration : l'index `(deleted_at, date)` de la v3 suffit.
