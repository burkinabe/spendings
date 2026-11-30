# Étape 3.3 — Graphique par catégorie : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Dépendance et données

1.1. Noter la taille de l'APK de release **avant** l'ajout, puis ajouter
     `fl_chart` à `pubspec.yaml`.
1.2. `TransactionRepository.watchExpensesByCategory(month)` : `SUM` des
     dépenses actives du mois par catégorie et par devise, en direct (D3).
1.3. Fonction pure `categoryBreakdown(totals, categories, defaultCurrency)`
     : devise par défaut seulement, autres devises listées ; tri ; top 5 +
     « Autres » si au moins 2 restantes ; catégorie introuvable dans
     « Autres » (D2–D4).
1.4. Fonction pure `percentages(amounts)` : plus fort reste, somme 100,
     marqueur « < 1 % » (D5).
1.5. `categoryBreakdownProvider` : mois de l'Accueil, catégories, devise
     par défaut.
1.6. Tests : totaux SQL (mois voisins, revenus, supprimées exclus ;
     archivées incluses) ; regroupement (≤ 5, 6, 7+, égalités) ; autres
     devises ; catégorie introuvable ; pourcentages (somme 100 sur de
     nombreux cas, < 1 %) ; mise à jour en direct.

## 2. Écran Accueil

2.1. `CategoryChartCard` entre le résumé du mois et les dettes : anneau
     `fl_chart`, total au centre, libellé d'accessibilité (D1, D6).
2.2. Légende : icône, nom, montant, pourcentage ; « Autres » ; mention des
     devises non incluses (D2, D4, D5).
2.3. Toucher une ligne : filtre mois + catégorie(s) + Dépenses, onglet
     Transactions (D7).
2.4. Carte masquée sans dépense dans la devise par défaut, au chargement
     ou en erreur (D8).

## 3. Textes et tests d'écran

3.1. Textes FR/EN (titre, « Autres », « < 1 % », mention des devises,
     accessibilité).
3.2. Tests de widget : carte entre le mois et les dettes ; montants,
     pourcentages, ordre ; « Autres » ; mention d'une autre devise ; suit
     le mois choisi ; masquée sans dépense ; toucher une ligne et
     « Autres » ouvre Transactions filtré ; mise à jour après un ajout ;
     anglais ; 360 dp FR et EN avec des noms longs et de grands montants.
3.3. Adapter les tests existants touchés par la nouvelle carte.

## 4. Finalisation

4.1. Noter la taille de l'APK de release **après** l'ajout dans
     [validation.md](validation.md).
4.2. Cocher l'étape 3.3 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.3. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md), puis fusionner la PR dans `main`.
