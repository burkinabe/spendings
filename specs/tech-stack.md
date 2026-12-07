# Stack technique

## Vue d'ensemble

Application **Flutter** (Android + iOS), **local-first** : une base SQLite sur l'appareil est la source de vérité de l'interface ; Google Drive sert de stockage distant pour la sauvegarde et la synchronisation entre appareils. **Aucun backend propre.**

```
┌──────────── Appareil ─────────────┐          ┌──── Google Drive de l'utilisateur ────┐
│ UI Flutter (widgets)               │          │                                        │
│   ↕ Riverpod (état, providers)     │          │  appDataFolder (caché à l'utilisateur) │
│ Repositories (domaine)             │  sync    │    └─ spendings-snapshot.json          │
│   ↕ Drift (SQLite local)  ─────────┼─────────▶│                                        │
│ Google Sign-In (OAuth)             │◀─────────┼                                        │
│ SMS Mobile Money (Android, local)  │          │                                        │
└────────────────────────────────────┘          └────────────────────────────────────────┘
```

## Choix principaux

| Besoin | Choix | Raison |
|---|---|---|
| Framework | **Flutter** (stable, Dart 3) | Un seul code pour Android et iOS |
| Gestion d'état | **Riverpod** (`flutter_riverpod` + `riverpod_generator`) | Testable, pas de dépendance au `BuildContext`, bon support asynchrone |
| Base locale | **Drift** (SQLite) | Typé, requêtes réactives (`watch`), migrations versionnées |
| Navigation | **go_router** | Routage déclaratif, deep links |
| Modèles | **freezed** + **json_serializable** | Immutabilité, égalité, (dé)sérialisation JSON pour la synchro |
| Authentification | **google_sign_in** | Connexion Google native sur Android et iOS |
| API Drive | **googleapis** (`drive/v3`) + **googleapis_auth** + **http** | Client officiel de l'API Drive ; le jeton vient de `google_sign_in` (autorisation à la demande), sans l'extension `extension_google_sign_in_as_googleapis_auth` (étape 6.1, D3) |
| i18n | **flutter_localizations** + **intl** (fichiers ARB) | Français d'abord, formats de dates et montants localisés |
| Formats monétaires | **intl** `NumberFormat.currency` | Affichage par devise et par locale |
| Identifiants | **uuid** (v4) | IDs générés hors-ligne, sans collision entre appareils |
| Préférences | Table locale **`app_meta`** (Drift) | Devise par défaut (étape 1.8), thème, date de dernière synchro ; propres à l'appareil, lues en direct |
| Connectivité | **connectivity_plus** | Déclencher la synchro au retour du réseau |
| Graphiques | **fl_chart** | Répartition des dépenses, évolution mensuelle |
| Lecture des SMS (Android) | **Plugin natif interne** (Kotlin, `MethodChannel` + `EventChannel`) dans `android/` | Les paquets SMS existants sont peu maintenus ; le besoin est petit (réception + lecture de la boîte) et doit rester sous contrôle pour la confidentialité |
| Permissions | **permission_handler** | Demande de `RECEIVE_SMS` / `READ_SMS` au moment de l'activation, avec explication préalable |

## Mobile Money par SMS (Android uniquement)

iOS ne permet pas aux applications de lire les SMS : la fonctionnalité est **masquée sur iOS**.

```
SMS reçu ─▶ BroadcastReceiver (Kotlin) ─▶ filtre expéditeur ─▶ file native (SMS en attente)
                                                                     │
App ouverte / reprise ─▶ EventChannel ─▶ Parseur Dart (par opérateur) ─▶ table `sms_imports` (« À valider »)
                                                                     │
Validation par l'utilisateur ─▶ création d'une `transaction` (source = `sms`) ─▶ synchro Drive normale
```

- **Côté natif (minimal)** : un `BroadcastReceiver` sur `SMS_RECEIVED` ne garde que les SMS des expéditeurs Mobile Money connus et les met en file (stockage privé de l'app) pour qu'ils soient traités même si l'app était fermée. Une méthode lit la boîte `content://sms/inbox` sur une période donnée pour l'import ponctuel. Aucune logique métier en Kotlin.
- **Côté Dart** : un parseur par opérateur (Orange Money, Moov Money, Wave, MTN MoMo), fonctions pures qui transforment le texte en `ParsedMobileMoneySms` (sens, montant, frais, solde, contrepartie, référence, date) ou `null` si le SMS n'est pas reconnu. Les formats de SMS varient selon le pays et changent dans le temps : les parseurs sont **versionnés et testés** sur un jeu de SMS réels anonymisés (`test/fixtures/sms/`).
- **Dédoublonnage** : par référence de transaction de l'opérateur quand elle existe, sinon par empreinte (`opérateur + montant + date + contrepartie`). Un même SMS reçu deux fois ou réimporté ne crée jamais deux propositions.
- **Frais** : les frais Mobile Money deviennent une dépense séparée dans une catégorie par défaut « Frais Mobile Money ».
- **Confidentialité** : le texte brut est conservé **uniquement en local**, le temps de la validation, puis effacé. La table `sms_imports` n'est **pas** incluse dans le snapshot Drive ; seules les transactions validées le sont.
- **Google Play** : `READ_SMS` / `RECEIVE_SMS` sont des permissions restreintes. L'app relève de l'exception « gestion de l'argent basée sur les SMS » et nécessite le **formulaire de déclaration des permissions** de la Play Console, avec une vidéo de démonstration et une mention dans la politique de confidentialité.

## Stockage Google Drive

- **Scope OAuth unique : `https://www.googleapis.com/auth/drive.appdata`.** L'application ne voit que son propre dossier caché `appDataFolder`, jamais les autres fichiers de l'utilisateur. Ce scope évite l'audit de sécurité imposé par Google aux scopes « restreints », ce qui simplifie la publication.
- Les données sont invisibles dans l'interface Drive, mais l'utilisateur peut les supprimer depuis *Drive → Paramètres → Gérer les applications*.
- Format distant : un fichier **`spendings-snapshot.json`** contenant toutes les entités, avec un champ `schemaVersion`.

## Stratégie de synchronisation

1. Chaque enregistrement porte : `id` (UUID), `updatedAt` (UTC), `deletedAt` (suppression logique, *tombstone*), `deviceId`.
2. Synchro = **télécharger** le snapshot distant → **fusionner** enregistrement par enregistrement (*last-writer-wins* sur `updatedAt` ; à égalité, le `deviceId` le plus grand, puis la ligne locale) → **écrire** en local → **téléverser** le snapshot fusionné.
3. Le téléversement utilise la révision du fichier (`headRevisionId` / `modifiedTime`) : si le fichier distant a changé entre-temps, on recommence la fusion (verrou optimiste).
4. Déclencheurs : ouverture de l'app, retour de connectivité, action manuelle « Synchroniser », et après modification (avec temporisation).
5. Les *tombstones* sont purgés après 90 jours, pendant une synchro réussie, sans casser de référence et en gardant ceux des catégories par défaut (étape 6.9).

Cette approche suffit pour un utilisateur sur quelques appareils ; un journal d'opérations pourra la remplacer plus tard si nécessaire.

## Modèle de données (première version)

| Table | Champs clés |
|---|---|
| `categories` | id, nom, type (`expense`/`income`), icône, couleur |
| `transactions` | id, type (`expense`/`income`), montant, devise, date, categoryId, note, source (`manual`/`sms`), externalRef (référence opérateur, optionnelle) |
| `sms_imports` (local, non synchronisée) | id, opérateur, sens, montant, frais, devise, date, contrepartie, référence, empreinte, texte brut, statut (`pending`/`accepted`/`ignored`), transactionId |
| `people` | id, nom, téléphone (optionnel) |
| `debts` | id, direction (`i_owe`/`owed_to_me`), personId, montant, devise, date, échéance, note |
| `repayments` | id, debtId, montant, date, note |

- **Montants : entiers en unités mineures** (`int`, ex. centimes ; 0 décimale pour XOF). Jamais de `double`.
- **Statut d'une dette : calculé, jamais stocké** — `reste = montant − Σ remboursements` → *soldé* si `reste ≤ 0`, *partiellement remboursé* si des remboursements existent, *en retard* si échéance dépassée et `reste > 0`, sinon *en cours*.
- Tous les champs de synchro (`updatedAt`, `deletedAt`, `deviceId`) sont présents sur chaque table synchronisée (`sms_imports` est purement locale).

## Architecture du code

Organisation par fonctionnalité, en couches :

```
lib/
  app/            # MaterialApp, router, thème
  core/           # money (Money, Currency), date utils, erreurs
  data/           # base Drift, DAOs, client Drive, moteur de synchro
  features/
    transactions/ # domain / data / presentation
    debts/
    people/
    dashboard/
    mobile_money/ # parseurs SMS, boîte « À valider », canal natif
    settings/
  l10n/           # fichiers ARB
```

## Qualité et outillage

- **Lint** : `flutter_lints` (ou `very_good_analysis`), `dart format`.
- **Tests** : tests unitaires (calcul des statuts, fusion de synchro, `Money`, parseurs SMS sur fixtures anonymisées, dédoublonnage), tests de widgets pour les écrans clés, tests Drift sur base en mémoire.
- **Génération de code** : `build_runner` (Drift, Riverpod, freezed).
- **CI** : GitHub Actions — `flutter analyze`, `flutter test`, build Android ; build iOS sur runner macOS.

## Plateformes et configuration

- **Android** : minSdk 23 ; client OAuth Android (empreinte SHA-1) dans Google Cloud Console ; permissions `RECEIVE_SMS` et `READ_SMS` déclarées dans le manifeste, demandées uniquement à l'activation de la fonctionnalité Mobile Money.
- **iOS** : iOS 13+ ; client OAuth iOS, `REVERSED_CLIENT_ID` dans `Info.plist`.
- **Google Cloud** : projet avec l'API Drive activée, écran de consentement OAuth publié avec le seul scope `drive.appdata`, politique de confidentialité publique (requise par les stores et Google).
