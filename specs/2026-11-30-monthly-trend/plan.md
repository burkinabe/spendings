# Étape 3.4 — Évolution mensuelle : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et `flutter test` verts.

## 1. Données

1.1. `TransactionRepository.watchMonthlyTotals(from, to)` : revenus et
     dépenses actifs par mois et par devise, en SQL, en direct (D4).
1.2. Fonction pure `monthlyTrend(totals, lastMonth, defaultCurrency)` :
     les 6 mois se terminant à `lastMonth`, mois vides à 0, devise par
     défaut seule, autres devises listées, maximum de la fenêtre (D1, D4).
1.3. `monthlyTrendProvider` : mois de l'Accueil, devise par défaut.
1.4. `DashboardMonthNotifier.select(month)` pour le toucher (D5), sans
     dépasser le mois en cours.
1.5. Tests : fenêtre de 6 mois ; **passage d'année** (fenêtre finissant en
     février) ; mois voisins hors fenêtre exclus ; supprimées exclues ;
     mois vides ; devises jamais additionnées ; mise à jour en direct ;
     `select`.

## 2. Écran Accueil

2.1. `MonthlyTrendCard` sous le graphique par catégorie : `BarChart`
     groupé, libellés des mois, mois choisi en gras, légende (D1, D2).
2.2. Axe vertical compact localisé (D3).
2.3. Mention des autres devises (D4).
2.4. Toucher un groupe choisit le mois (D5).
2.5. Description et boutons pour les lecteurs d'écran (D6).
2.6. Carte masquée sans transaction dans la fenêtre, au chargement ou en
     erreur (D7).

## 3. Textes et tests d'écran

3.1. Textes FR/EN (titre, légende, mention des devises, accessibilité).
3.2. Tests de widget : place sous le graphique par catégorie ; 6 mois et
     leurs libellés ; mois choisi en gras ; barres justes (valeurs du
     graphique) ; ‹ › déplace la fenêtre ; toucher un mois le choisit ;
     mention d'une autre devise ; masquée sans transaction ; description
     pour lecteur d'écran ; mise à jour après un ajout ; anglais ; 360 dp
     FR et EN avec de très grands montants.
3.3. Adapter les tests existants touchés par la nouvelle carte.

## 4. Finalisation

4.1. Cocher l'étape 3.4 dans `specs/roadmap.md` avec le lien vers ce
     dossier.
4.2. Copie propre, pousser la branche, ouvrir la pull request, dérouler
     [validation.md](validation.md), puis fusionner la PR dans `main`.
