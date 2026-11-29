# Étape 1.8 — Devise par défaut : exigences

Branche : `feat/default-currency` · Roadmap : étape 1.8 · Date : 2026-11-29

## Contexte

La mission demande une application **multi-devises** : « devise par défaut
configurable (XOF, EUR, USD…) ». Le type `Money` et la table `transactions`
portent déjà une devise par montant, et les totaux (jour, sélection) sont
calculés **par devise**, sans jamais les additionner. Mais la saisie utilise
une constante `defaultCurrency = Currency.xof` : impossible aujourd'hui
d'enregistrer une dépense en euros.

Cette étape rend la devise réglable et l'applique aux nouvelles saisies,
sans rien changer aux transactions existantes.

## Périmètre

### Inclus

1. Réglage **Devise par défaut** dans Réglages, parmi les 12 devises de
   `Currency.all`, avec nom localisé, code et symbole.
2. Le formulaire d'une **nouvelle** transaction part de la devise par
   défaut ; on peut choisir une autre devise pour cette seule transaction.
3. La **modification** d'une transaction garde sa propre devise (et peut la
   changer de la même façon).
4. Noms des devises en français et en anglais.

### Exclus (phases suivantes)

- Conversion entre devises, taux de change.
- Totaux du tableau de bord par devise → étape 7.4 (les totaux de la liste
  sont déjà séparés par devise).
- Synchronisation du réglage entre appareils.
- Devises hors de `Currency.all`.
- Thème et autres préférences.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | Le réglage est stocké dans la table locale **`app_meta`** (clé `default_currency`, code ISO), lue en direct par un provider. Pas de `shared_preferences` ni de migration. Écart avec `tech-stack.md` (qui citait `shared_preferences`), noté dans ce dossier et dans `docs/database.md`. | Table déjà là, flux Drift réactif, testable en mémoire ; une dépendance de moins. |
| D2 | Le réglage est **propre à l'appareil**, non synchronisé. | Simple ; la synchronisation (étape 6) pourra le reprendre si besoin. |
| D3 | Valeur absente ou code inconnu (version future, donnée corrompue) → **XOF**. | Public visé ; l'application ne plante jamais sur un réglage illisible. |
| D4 | Changer la devise par défaut **ne modifie aucune transaction** : chacune garde sa devise d'enregistrement. L'écran de choix le dit en une phrase. | Exactitude des montants : 1 500 F CFA ne deviennent jamais 1 500 €. |
| D5 | **Réglages › Devise par défaut** : une ligne affichant la devise choisie (« Franc CFA (BCEAO) · XOF »). La toucher ouvre une feuille du bas : la liste des 12 devises (nom localisé, code, symbole), la devise courante cochée. Un choix l'enregistre et ferme la feuille. | Un seul geste ; même feuille réutilisée dans le formulaire. |
| D6 | Formulaire, **nouvelle saisie** : devise par défaut au moment de l'ouverture. Le suffixe du champ montant (« CFA », « € ») devient un bouton qui ouvre la même feuille ; le choix ne vaut que pour cette transaction et ne change pas le réglage. | Saisie d'une dépense en voyage sans toucher aux réglages ; toujours 3 interactions dans le cas courant. |
| D7 | Formulaire, **modification** : la transaction s'ouvre dans **sa** devise, quel que soit le réglage ; le montant est relu et réécrit dans cette devise. Changer la devise est possible, comme à la saisie. | Corrige le comportement actuel (montant relu en devise par défaut) qui deviendrait faux dès qu'on change de devise. |
| D8 | Changer de devise dans le formulaire garde le texte saisi ; il est relu dans la nouvelle devise à l'enregistrement (`12,50` refusé en XOF, accepté en EUR). Le clavier propose la virgule seulement si la devise a des décimales. | Pas de conversion implicite ; les règles de saisie existantes s'appliquent. |
| D9 | Noms des devises via l'ARB (`select` sur le code), avec repli sur le code. Symbole via `intl` (`NumberFormat.simpleCurrency`). | Textes uniquement dans les ARB ; symbole cohérent avec l'affichage des montants. |
| D10 | Les données de démo restent en XOF. | Montants pensés en F CFA ; outil de développement seulement. |

## Contraintes héritées (mission et stack)

- Jamais de `double` ; montants en unités mineures selon les décimales de la
  devise.
- Jamais d'addition entre devises.
- Hors-ligne, aucune donnée ne quitte l'appareil.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).
- Pas de migration de schéma.

## Notes d'implémentation

- Le symbole du franc CFA fourni par `intl` est « CFA » (et non « F CFA ») :
  c'est lui qui s'affiche sur le bouton devise, comme dans les montants.
- Le formulaire lit le réglage en direct ; tant qu'il n'est pas lu (les
  premières millisecondes), « Enregistrer » est inactif plutôt que
  d'enregistrer dans une devise peut-être fausse.
- Une saisie dont la devise a été choisie à la main garde ce choix même si
  le réglage change pendant que le formulaire est ouvert.

