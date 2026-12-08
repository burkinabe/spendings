# Étape 7.4 — Multi-devises : plan

Exigences : [requirements.md](requirements.md) · Validation : [validation.md](validation.md)

Chaque groupe se termine par `dart format`, `flutter analyze` et
`flutter test` verts.

## 1. Calcul dans une devise donnée

1.1. `categoryBreakdown(totals, categories, currency)` et
     `monthlyTrend(totals, lastMonth, currency)` : la devise reçue remplace la
     devise par défaut ; suppression de `otherCurrencies` (D4).
1.2. `chartCurrencies(expenseTotals, monthlyTotals, defaultCurrency)` :
     devises présentes, devise par défaut d'abord (D2).
1.3. `effectiveChartCurrency(selected, available, defaultCurrency)` : la
     devise choisie si proposée, sinon la devise par défaut si proposée, sinon
     la première, sinon la devise par défaut (D3).
1.4. Tests : devises multiples, devise sans donnée, ordre, devise choisie
     disparue, aucune donnée, jamais d'addition entre devises.

## 2. Choix de la devise

2.1. `chartCurrencyProvider` (notifier en mémoire, `null` = automatique) et
     `chartCurrenciesProvider`, `effectiveChartCurrencyProvider` (D3).
2.2. `categoryBreakdownProvider` et `monthlyTrendProvider` utilisent la devise
     effective.
2.3. Tests des providers sur base en mémoire : bascule, mois suivant,
     disparition de la devise choisie, devise par défaut sans donnée.

## 3. Interface

3.1. Rangée de puces `ChartCurrencySelector` entre le résumé et les
     graphiques ; masquée avec moins de deux devises (D1).
3.2. Titres des deux cartes avec le code de la devise (D5) ; suppression des
     mentions « non incluses » et de leurs textes ARB.
3.3. Textes FR/EN (ARB), libellé d'accessibilité du sélecteur,
     `flutter gen-l10n`.
3.4. Tests de widgets : rangée visible à partir de deux devises, bascule des
     deux graphiques, titres, choix conservé en changeant de mois, une seule
     devise inchangée, textes en anglais.

## 4. Essai réel et finalisation

4.1. Documentation (`docs/`) : comportement et limite D8 ; `specs/roadmap.md` :
     7.4 cochée avec le lien vers ce dossier.
4.2. Essai à la main sur le Pixel (D7), dérouler `validation.md`, pousser la
     branche, ouvrir la pull request.
