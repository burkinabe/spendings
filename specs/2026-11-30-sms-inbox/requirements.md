# Étape 4.5 — Boîte « À valider » : exigences

Branche : `feat/sms-inbox` · Roadmap : étape 4.5 · Date : 2026-11-30

## Contexte

Les étapes 4.2 à 4.4 savent lire un SMS Orange Money ou Moov Money et
garder l'opération détectée en attente (`sms_imports`, statut `pending`),
sans doublon. Il manque l'écran où l'utilisateur **décide** : c'est la
promesse de la mission (problème 5) — « transactions proposées à valider en
un geste » — et son principe « l'utilisateur garde la main » : rien n'est
enregistré sans validation explicite.

La lecture automatique des SMS n'arrive qu'en 4.6–4.8. Pour que la boîte
serve dès maintenant (et sur iPhone, où les SMS ne peuvent pas être lus),
elle propose aussi de **coller le texte d'un SMS**.

## Périmètre

### Inclus

1. Écran **« À valider »** : liste des propositions en attente, accès
   depuis la liste des transactions avec le nombre en attente.
2. **Valider en un geste** avec une catégorie suggérée, modifiable avant
   de valider ; **ignorer** ; **annuler** la dernière décision.
3. Création de la transaction (source `sms`, référence opérateur) et des
   **frais en dépense séparée** (« Frais Mobile Money »).
4. **Coller un SMS** : texte + opérateur, importé par `importSms`.
5. Textes FR/EN, accessibilité, affichage à 360 dp.

### Exclus (phases suivantes)

- Permissions, lecture automatique, import ponctuel → 4.6–4.8.
- Modifier le montant ou la date avant de valider (la transaction créée
  reste modifiable dans la liste, comme toute transaction).
- Valider ou ignorer plusieurs propositions d'un coup.
- Notification ou badge hors de l'application.

## Décisions

| # | Décision | Raison |
|---|---|---|
| D1 | **Accès** : bouton « À valider » (icône boîte de réception) dans la barre de l'écran Transactions, avec un **badge** du nombre en attente (`watchPendingCount`) ; route `/transactions/inbox`. Visible sur Android et iOS. | Là où l'utilisateur regarde ses transactions ; le badge signale le travail en attente sans nouvel onglet. |
| D2 | **Liste** : cartes triées de la plus récente à la plus ancienne (`watchPending`) ; chaque carte montre opérateur, nature (« Envoi », « Réception », « Paiement », « Crédit / forfait », « Dépôt », « Retrait »), montant signé et coloré comme dans la liste des transactions, frais s'il y en a, contrepartie, date et heure, et la catégorie suggérée. « Voir le SMS » affiche le texte brut s'il existe. État vide : message et bouton « Coller un SMS ». | Tout ce qu'il faut pour décider d'un coup d'œil. |
| D3 | **Sens → type** : sortant → dépense, entrant → revenu. Montant, devise, référence (`externalRef`), source `sms`. Date = jour civil de `occurredAt` dans le fuseau de l'appareil. Note = contrepartie (tronquée à 200), sinon vide. | Règles de 4.1 ; la contrepartie est l'information la plus utile dans la liste. |
| D4 | **Dépôt et retrait** : le mouvement lui-même n'est **ni une dépense ni un revenu** (espèces ↔ portefeuille) ; valider ne crée que les **frais** s'il y en a. La carte l'explique (« Mouvement entre espèces et portefeuille : seuls les frais sont enregistrés »). Sans frais, valider marque simplement la proposition acceptée. | Décision de l'utilisateur ; ne fausse pas les totaux du mois. |
| D5 | **Frais** : si `fees > 0`, une dépense séparée dans `mobileMoneyFeesCategory` (« Frais Mobile Money », sinon « Autres dépenses », sinon première dépense active), même jour, même référence, source `sms`, note « Frais » + contrepartie. Si aucune catégorie de dépense active n'existe, valider est impossible (message). | Tech-stack ; repli de 4.1. |
| D6 | **Catégorie suggérée** : (1) la catégorie de la dernière proposition **acceptée** pour la même contrepartie (même opérateur, contrepartie normalisée comme en 4.4) si cette transaction existe encore et que sa catégorie est active et du bon type ; (2) sinon par nature : crédit/forfait → `phone_internet` ; paiement à `SONABEL` ou `ONEA` → `utilities` ; autre paiement → `shopping` ; envoi → `other_expense` ; réception → `other_income` ; (3) si elle est archivée ou supprimée : « Autres dépenses » / « Autres revenus », sinon première catégorie active du type. Pas de catégorie pour un dépôt ou un retrait (seuls les frais). | Décision de l'utilisateur ; apprend sans nouvelle table (via `sms_imports.transaction_id`). |
| D7 | **Valider en un geste** : bouton « Valider » sur la carte, avec la catégorie suggérée. Toucher la puce de catégorie ouvre le choix des catégories actives du type pour changer avant de valider. Tout se fait dans **une transaction SQL** : création de la transaction, des frais, `markAccepted`. | Promesse « en un geste » ; jamais d'état à moitié écrit. |
| D8 | **Ignorer** : bouton « Ignorer » → `markIgnored`. Après valider ou ignorer, un SnackBar « Validée » / « Ignorée » avec **« Annuler »** : remet la proposition `pending` et supprime (logiquement) les transactions créées. Le texte brut, déjà effacé, n'est pas restauré. | Même confort que la suppression d'une transaction (1.5) ; une erreur de doigt se rattrape. |
| D9 | **Coller un SMS** : action de la barre de l'écran « À valider » ; écran avec un champ texte (collé depuis le presse-papiers ou saisi) et le choix de l'opérateur (Orange Money, Moov Money) ; importé par `importSms` avec l'expéditeur de l'opérateur et l'heure actuelle comme réception. Résultat affiché : « Ajouté à valider », « Déjà connu », ou « SMS non reconnu ». Le texte n'est stocké que s'il est reconnu (règle de 4.4). | Décision de l'utilisateur : testable avant 4.7 et utile sur iPhone. |
| D10 | **Dépôt** : `SmsImportRepository` gagne `accept(id, {categoryId})` (crée les transactions et marque acceptée, D3–D7), `undoDecision(id)` (D8) et `suggestCategory(import)` (D6). `markAccepted` accepte un `transactionId` absent (dépôt/retrait sans frais) ; sinon il pointe sur la transaction principale, ou sur les frais pour un dépôt/retrait. | La logique reste dans le dépôt, testable sans écran. |
| D11 | Textes uniquement dans les ARB (FR, EN) ; libellés d'accessibilité sur le badge, les boutons et les cartes ; aucun débordement à 360 dp en FR et EN. | Règles du projet. |

## Contraintes héritées (mission et stack)

- Une transaction détectée n'est jamais enregistrée sans validation
  explicite.
- Les SMS ne quittent jamais le téléphone : le texte brut n'est ni
  synchronisé ni gardé après la décision ; seules les transactions
  validées sont synchronisées (plus tard).
- Montants en unités mineures entières ; jamais de `double`.
- Aucune modification du schéma de la base.

## Ajustements pendant l'implémentation

- **D5** : la note des frais est la contrepartie seule, comme la
  transaction principale (pas « Frais » + contrepartie) : le dépôt n'a pas
  accès aux traductions et la catégorie « Frais Mobile Money » dit déjà
  ce que c'est.
- **D8 / D10** : `undoDecision(id, {transactionIds})` reçoit les
  identifiants renvoyés par `accept` : la ligne `sms_imports` ne garde que
  la transaction principale, pas celle des frais.
- **D9** : sur « Ajouter », un SMS reconnu ferme l'écran et la boîte
  affiche « Ajouté à valider » ; « Déjà connu » et « SMS non reconnu »
  s'affichent sous le champ, l'écran reste ouvert pour corriger.
- **D7** : le choix de catégorie est une feuille avec la liste des
  catégories actives du type (pas la grille du formulaire).
- **Catégories** : `CategoryRepository.activeByType` (lecture simple) est
  ajouté et utilisé par `mobileMoneyFeesCategory` à la place de
  `watchByType(type).first` : le premier événement d'un flux Drift
  n'arrive jamais sous l'horloge simulée des tests de widgets, ce qui
  bloquait la suggestion et la validation dans ces tests. Même requête,
  même résultat.
