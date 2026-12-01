# Étape 4.8 — Import ponctuel des anciens SMS : exigences

Branche : `feat/sms-history-import` · Roadmap : étape 4.8 · Date : 2026-12-01

## Contexte

Depuis 4.7, chaque SMS Orange Money ou Moov Money **reçu** arrive seul
dans « À valider ». Mais les opérations antérieures à l'activation restent
invisibles : un nouvel utilisateur commence avec une boîte vide alors que
sa messagerie contient des semaines d'historique.

La mission prévoit l'« import ponctuel des anciens SMS sur une période
choisie », et le tech-stack l'architecture : une méthode native qui lit
`content://sms/inbox` sur une période donnée, sans logique métier en
Kotlin ; l'analyse, le dédoublonnage et la validation restent ceux de
4.2–4.5. `READ_SMS` est accordée avec `RECEIVE_SMS` depuis 4.6 mais n'a
encore jamais servi.

## Périmètre

### Inclus

1. Action **« Importer d'anciens SMS »** dans « À valider » et dans les
   Réglages, quand la lecture est activée.
2. **Choix de la période** : 7 jours, 30 jours, 3 mois, ou dates
   personnalisées (12 mois au plus).
3. **Proposition après l'activation** : « Importer aussi les SMS des
   30 derniers jours ? ».
4. **Lecture native paginée** de la boîte de réception, filtrée sur les
   expéditeurs Mobile Money, hors du fil principal.
5. **Import en Dart** par `importSms` (dédoublonnage de 4.4), progression,
   annulation, résultat chiffré.
6. Textes FR/EN, accessibilité, affichage à 360 dp.

### Exclus

- Messages envoyés, brouillons, MMS : seule la boîte de réception compte.
- Import automatique sans demande, ou périodique.
- Import au-delà de 12 mois.
- Nouveaux opérateurs ou pays → 7.7.
- Validation en masse des propositions importées (exclue depuis 4.5).

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | **Accès** : icône « Importer d'anciens SMS » (historique) dans la barre de « À valider », et une tuile du même nom sous l'interrupteur « Mobile Money (SMS) » des Réglages. Visibles **seulement** si l'état 4.6 est `enabled` ; sinon la carte « Activer » de 4.6 reste le chemin. Hors Android : absentes. | Décision de l'utilisateur ; là où l'on regarde les propositions, et là où l'on règle la fonctionnalité. |
| D2 | **Écran d'import** (route de premier niveau `/mobile-money-sms/import`) : choix 7 jours, **30 jours** (par défaut), 3 mois, « Dates… » (sélecteur de plage, début au plus 12 mois avant aujourd'hui, fin au plus aujourd'hui). Période = du début du premier jour à la fin du dernier jour, heure de l'appareil. Bouton « Importer ». | Décision de l'utilisateur : choix rapides pour le cas courant, dates pour le reste. |
| D3 | **Proposition après l'activation** : quand l'écran d'explication de 4.6 se ferme sur une activation réussie (depuis la tuile ou la carte), un dialogue « Importer aussi les SMS des 30 derniers jours ? » — « Importer » lance l'import de 30 jours, « Plus tard » ne fait rien. Proposé à chaque activation (pas de mémoire). | Décision de l'utilisateur : la boîte n'est pas vide au premier usage. |
| D4 | **Lecture native** : méthode `readInbox(fromMs, toMs, afterDate, afterId, limit)` sur le canal `spendings/mobile_money_sms`, exécutée hors du fil principal. Requête sur `content://sms/inbox`, colonnes `_id`, `address`, `body`, `date` uniquement, `date >= from AND date < to`, pagination par **curseur** `(date, _id)` croissant. Seules les lignes dont l'expéditeur passe `MobileMoneySenders` sont renvoyées (au plus `limit`, 200 par défaut), avec le curseur suivant ; les autres lignes sont parcourues sans être copiées. Aucune journalisation de contenu. | Décision de l'utilisateur ; pagination stable même si un SMS arrive pendant l'import ; la file de 4.7 et sa limite de 500 ne sont pas touchées. |
| D5 | **Import en Dart** (`SmsHistoryImporter`) : page après page, `importSms(sender, body, receivedAt = date)`. Compte **ajoutées**, **déjà connues** (doublons, dont les opérations déjà validées ou ignorées), **non reconnues**. Progression affichée (« 120 SMS analysés »), bouton « Annuler » (arrêt entre deux SMS, ce qui est importé reste). Un seul import à la fois. | Dédoublonnage de 4.4 : réimporter est sans danger ; l'utilisateur voit ce qui s'est passé. |
| D6 | **Résultat** : « 12 opérations ajoutées à valider · 30 déjà connues · 2 SMS non reconnus » (pluriels gérés, parties à zéro omises ; « Aucun SMS Mobile Money sur cette période » si rien n'est trouvé). Bouton « Voir » → « À valider ». | Retour clair, cohérent avec « Coller un SMS » (4.5). |
| D7 | **Garde-fous** : import refusé si l'état n'est pas `enabled` ; permission refusée ou erreur de lecture → message « Impossible de lire les SMS de ce téléphone », rien de partiel n'est perdu (ce qui est importé reste). Les erreurs ne contiennent jamais de texte de SMS. | Même règle qu'en 4.6–4.7. |
| D8 | **Confidentialité** : seuls les SMS des expéditeurs reconnus quittent le code natif ; le texte n'est gardé qu'en mémoire le temps de l'analyse ; SMS non reconnus jamais stockés (règle de 4.4) ; rien n'est synchronisé. | Mission : « les SMS ne quittent jamais le téléphone ». |
| D9 | **Code** : `NativeSmsChannel.readInbox` (+ faux) ; filtrage des lignes en fonction pure Kotlin testée en JVM ; `SmsHistoryImporter` testé en Dart avec le faux canal et une base en mémoire. | Même découpage qu'en 4.7. |
| D10 | Textes uniquement dans les ARB (FR, EN) ; libellés d'accessibilité ; progression annoncée ; aucun débordement à 360 dp en FR et EN. | Règles du projet. |

## Contraintes héritées (mission et stack)

- Lecture des SMS seulement si l'état 4.6 est `enabled`.
- Aucune transaction créée sans validation dans « À valider ».
- Les SMS ne quittent jamais le téléphone ; texte brut effacé après la
  décision (4.5).
- Aucune modification du schéma ; aucune permission ni dépendance Dart
  ajoutée.

## Ajustements pendant l'implémentation

- **D2 / route** : `/mobile-money-sms/import` est une route de premier
  niveau, voisine de `/mobile-money-sms` (même redirection hors Android) ;
  `?start=now` lance aussitôt l'import des 30 jours (proposition D3).
  Quitter l'écran pendant un import l'annule (ce qui est importé reste).
- **D6** : « Voir » n'apparaît que si au moins une opération a été ajoutée ;
  « Fermer » est toujours là. Après une annulation ou une erreur, le
  message précède les comptes de ce qui a été importé.
