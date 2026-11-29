# Étape 2.8 — Filtres des dettes : exigences

Branche : `feat/debt-filters` · Roadmap : étape 2.8 · Date : 2026-11-29

## Contexte

Les onglets « Je dois » / « On me doit » (2.3) montrent toutes les dettes,
la plus récente d'abord, soldées comprises (grisées, D5 de 2.5). Avec le
temps, les dettes soldées s'accumulent et noient celles qui restent à
payer ; et l'ordre par date ne répond pas à la question « qu'est-ce qui
arrive à échéance en premier ? ». Cette étape **masque les dettes soldées**
par défaut et ajoute un **tri par échéance**.

## Périmètre

### Inclus

1. Puce **« Afficher les soldées »** dans les deux onglets, désactivée par
   défaut.
2. Menu de **tri** à deux choix : « Plus récentes » (ordre actuel) et
   « Échéance la plus proche ».
3. Les deux choix sont **mémorisés** sur l'appareil (`app_meta`) et
   communs aux deux onglets.
4. États vides adaptés quand tout est soldé et masqué.
5. Textes FR/EN.

### Exclus (phases suivantes)

- Filtre par personne (la vue par personne de 2.7 y répond).
- Masquer les soldées dans le détail d'une personne : il montre tout.
- Recherche texte → 7.1 ; rappels d'échéance → 7.2.
- Synchronisation de ces choix : ils sont propres à l'appareil.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | **Dettes soldées masquées par défaut** dans les onglets « Je dois » et « On me doit ». Une puce « Afficher les soldées » (`FilterChip`) en tête de liste les fait réapparaître, grisées comme en 2.5. | Les listes montrent d'abord ce qui reste à payer. |
| D2 | Le **total** de la carte d'en-tête (reste par devise) ne change pas : une dette soldée a un reste de 0 (un remboursement ne peut pas dépasser le reste, D5 de 2.4 ; le montant ne descend pas sous le remboursé, D7 de 2.6). Le **nombre** de la carte compte les dettes **affichées** ; le nombre en retard est inchangé (une soldée n'est jamais en retard). | Totaux toujours exacts ; le nombre correspond aux lignes visibles. |
| D3 | **Tri** : un bouton de tri dans la barre de l'onglet Dettes ouvre un menu à deux choix, le choix actif coché. **« Plus récentes »** : ordre actuel (date, dernière modification, `id`). **« Échéance la plus proche »** : d'abord les dettes **en retard** (échéance la plus ancienne d'abord), puis les dettes avec échéance à venir (la plus proche d'abord), puis les dettes **sans échéance** (la plus récente d'abord) ; les soldées affichées viennent en dernier ; à égalité, l'ordre « Plus récentes ». | Ce qui presse en premier ; un ordre total et stable. |
| D4 | Le tri se fait **en Dart** sur la liste déjà fournie par `debtsProvider` (fonction pure testée), le masquage aussi. Le statut « en retard » dépend du jour de l'horloge (`clockProvider`). | Le statut n'est pas en SQL (calculé, jamais stocké) ; les listes sont petites. |
| D5 | Les deux choix sont **mémorisés** dans `app_meta` (clés `debts_show_settled`, `debts_sort`), lus en direct, **communs aux deux onglets**. Valeur absente ou inconnue : soldées masquées, « Plus récentes ». | Le choix tient au redémarrage ; même règle que la devise par défaut (1.8). |
| D6 | **États vides** : onglet sans aucune dette → message actuel inchangé. Onglet dont toutes les dettes sont soldées et masquées → « Toutes vos dettes sont remboursées. » / « Toutes vos créances sont remboursées. » avec un bouton « Afficher les soldées ». | L'utilisateur comprend pourquoi la liste est vide et en sort en une touche. |
| D7 | Une dette qui devient **soldée** (remboursement complet depuis son détail) **disparaît** de la liste au retour si les soldées sont masquées ; « Annuler » le remboursement la fait réapparaître. | Les filtres décident de ce qui est affiché (comme D11 de 1.6). |
| D8 | Le **détail d'une personne** (2.7) n'est pas filtré ni trié par ces choix. | Il sert d'historique complet avec une personne. |

## Contraintes héritées (mission et stack)

- Statut calculé, jamais stocké ; montants en unités mineures ; jamais
  d'addition entre devises.
- Pas de migration de schéma : `app_meta` existe déjà (clé / valeur).
- Les réglages `app_meta` sont propres à l'appareil, jamais synchronisés.
- Textes de l'interface uniquement via les fichiers ARB (FR, EN).
