# Configuration Google Cloud

Procédure pour configurer le projet Google Cloud utilisé par la connexion
Google (étape 5) et la synchronisation Drive (étape 6). À faire une seule
fois ; tout se passe dans la [console Google Cloud](https://console.cloud.google.com/).

Cadre (voir `specs/tech-stack.md`) : **un seul scope**,
`https://www.googleapis.com/auth/drive.appdata`, aucun backend, aucun
secret au dépôt. Spec : `specs/2026-12-02-google-cloud-project/`.

| Élément | Valeur |
|---|---|
| Package Android | `com.veemit.spendings` |
| Bundle iOS | `com.veemit.spendings` |
| Scope Drive | `https://www.googleapis.com/auth/drive.appdata` |

## Prérequis

- Un compte Google (celui du développeur) ; il sera propriétaire du projet.
- Le JDK / Android Studio installé (pour `keytool` et `gradlew`).
- Le dépôt cloné, avec `flutter pub get` déjà fait.

## 1. Créer le projet et activer l'API Drive

1. Console → sélecteur de projet → **Nouveau projet**. Nom : `spendings`.
   Noter l'**ID du projet** et le **numéro du projet** (tableau final).
2. **API et services → Bibliothèque** → chercher **Google Drive API** →
   **Activer**.

## 2. Écran de consentement OAuth

**API et services → Écran de consentement OAuth** (ou *Google Auth
Platform → Branding / Audience / Accès aux données* selon la version de la
console).

1. Type d'utilisateur : **Externe**.
2. Nom de l'application : `Spendings` ; e-mail d'assistance : le compte du
   développeur ; e-mail de contact développeur : idem.
3. **Accès aux données (Scopes)** → ajouter manuellement
   `https://www.googleapis.com/auth/drive.appdata`. Ne **rien** ajouter
   d'autre que les scopes de base `openid`, `email`, `profile`.
4. **Audience** : laisser l'état de publication sur **Test** (jusqu'à
   l'étape 8.3).
5. **Utilisateurs de test** → ajouter le compte de développement et le
   compte Google utilisé sur le Pixel (100 comptes au plus).

## 3. Récupérer les empreintes SHA-1 (Android)

Un client OAuth Android est lié au couple **package + SHA-1** de la clé de
signature. Il en faut un par clé utilisée.

**Debug** (clé générée par Android sur chaque machine de développement) :

```powershell
cd android; .\gradlew.bat signingReport; cd ..
```

Chercher la variante `debug` et copier la ligne `SHA1`. Autre méthode :

```powershell
keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

**Release** : la signature de release n'est pas encore configurée
(`build.gradle.kts` utilise la clé debug en attendant). Deux cas :

- clé d'envoi propre : `keytool -list -v -keystore <fichier.jks> -alias <alias>` ;
- **Play App Signing** (cas de la publication, étape 8.5) : le SHA-1 à
  déclarer est celui de la **clé de signature de l'application** affiché
  dans *Play Console → Intégrité de l'application → Signature de
  l'application*, en plus de celui de la clé d'envoi.

Tant que le release n'existe pas, créer seulement le client debug et
revenir ajouter le client release à l'étape 8.5.

## 4. Créer les clients OAuth

**API et services → Identifiants → Créer des identifiants → ID client
OAuth.** Quatre clients, tous dans le même projet :

| Client | Type | Paramètres |
|---|---|---|
| `spendings-android-debug` | Android | Package `com.veemit.spendings`, SHA-1 debug |
| `spendings-android-release` | Android | Package `com.veemit.spendings`, SHA-1 de la clé de signature Play (quand disponible) |
| `spendings-ios` | iOS | Bundle ID `com.veemit.spendings` |
| `spendings-web` | Application Web | Aucune origine ni redirection nécessaire |

- Le client **Web** sert d'identifiant serveur (`serverClientId`) : selon
  la version de `google_sign_in` retenue en 5.2, Android peut l'exiger.
  Ne jamais utiliser son **secret** dans l'app : il n'y en a pas besoin.
- Pour le client **iOS**, la console fournit un **ID client** et un
  **ID client inversé** (`REVERSED_CLIENT_ID`, de la forme
  `com.googleusercontent.apps.<numéro>-<suffixe>`). Les deux vont dans
  `ios/Runner/Info.plist` (section suivante).

## 5. Reporter la configuration dans le dépôt

Les identifiants client ne sont **pas** des secrets : ils peuvent être
commités et consignés ici. Le **secret client**, les clés de compte de
service et `google-services.json` / `GoogleService-Info.plist` ne le
sont pas (voir `.gitignore`).

Dans `ios/Runner/Info.plist`, ajouter (avec les valeurs du client iOS) :

```xml
<key>GIDClientID</key>
<string>CLIENT_ID_IOS</string>
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>REVERSED_CLIENT_ID</string>
    </array>
  </dict>
</array>
```

Android n'a pas de fichier de configuration : l'identification passe par
le package et le SHA-1 enregistrés dans la console.

## 6. Identifiants du projet

À remplir à la création (aucun secret ici).

| Élément | Valeur |
|---|---|
| ID du projet | _spendings-516512_ |
| Numéro du projet | _787632474275_ |
| Client Android debug | _787632474275-1ho6tjkj2hao0j38tb4rdufl4ac46qbq.apps.googleusercontent.com_ |
| Client Android release | _à renseigner (étape 8.5)_ |
| Client iOS (ID) | _787632474275-065gp87ejqkmlnfhk0eoo767hg9sj8uc.apps.googleusercontent.com_ |
| Client iOS (ID inversé) | _com.googleusercontent.apps.787632474275-065gp87ejqkmlnfhk0eoo767hg9sj8uc_ |
| Client Web (ID) | _787632474275-1jvaplpvme5npvjv05tdd0vhfifosi1g.apps.googleusercontent.com_ |
| SHA-1 debug (développeur) | _BF:E8:93:97:FC:9A:F1:A5:CD:26:A7:CA:D0:53:0E:E0:FE:C4:63:57_ |

## 7. Vérification

- [ ] **API Google Drive** : « Activée ».
- [ ] Écran de consentement : Externe, état **Test**, un seul scope
      sensible : `drive.appdata`.
- [ ] Les comptes du développeur et du Pixel figurent dans les
      utilisateurs de test.
- [ ] Le SHA-1 du client debug est identique à celui de
      `gradlew signingReport` sur la machine.
- [ ] Les clients Android debug, iOS et Web apparaissent dans
      *Identifiants*.
- [ ] `git grep -iE "client_secret|private_key"` ne renvoie rien.

## Utilisation dans l'app (étape 5.2)

- Code : `lib/features/account/` ; les identifiants publics sont dans
  `lib/core/google/google_config.dart` (client Web comme identifiant
  serveur, client iOS).
- Sur **Android**, `google_sign_in` 7 identifie l'app par le package et le
  SHA-1 enregistrés dans la console ; seul le client Web est passé au
  plugin (`serverClientId`). Il n'y a donc pas de `google-services.json`.
- Sur **iOS**, `GIDClientID` et le schéma d'URL d'`Info.plist` suffisent
  (non testé faute de Mac).
- L'app ne demande **aucun scope Drive** en 5.2 : `drive.appdata` sera
  demandé en 6.1. Rien n'est stocké (ni e-mail, ni nom, ni jeton).
- Essai : Réglages → « Compte Google » → « Se connecter », avec un compte
  listé dans les utilisateurs de test.

## Sans compte (étape 5.3) et règle pour l'étape 6

L'app est pleinement utilisable **sans compte Google** : les données
vivent dans la base locale de l'appareil. Ne pas être connecté est l'état
normal, pas une erreur ni un « mode » enregistré.

Règle pour toute fonctionnalité Drive (étape 6) :

- La sauvegarde, la restauration et la synchronisation ne s'activent
  qu'avec un compte connecté ; sans compte elles sont inactives, sans
  exception levée ni message d'erreur.
- Aucun écran hors Réglages ne lit `googleAccountProvider` ni le service de
  compte ; un test (`no_account_journeys_test.dart`) échoue sinon. Les
  fonctions Drive passent par un point d'entrée dans
  `lib/features/account/` qui expose « compte connecté ou non ».
- Une reconnexion silencieuse lente ou en échec ne doit jamais retarder
  l'affichage de l'app ni bloquer une saisie.
- Aucune invitation répétée à se connecter : la tuile des Réglages est le
  seul point d'entrée.

## Client Drive (étape 6.1)

- **Scope** : `https://www.googleapis.com/auth/drive.appdata`, demandé
  **à la demande** et jamais à la connexion. Aucun jeton n'est stocké ;
  `DriveAccess` le redemande au plugin à chaque usage, avec un seul nouvel
  essai sur un refus 401.
- **Consentement** : sans accès accordé, le client répond « non autorisé »
  sans rien afficher. Seul `requestAccess()`, appelé sur un geste explicite
  de l'utilisateur, ouvre l'écran de consentement. En mode Test, l'écran
  « application non vérifiée » apparaît : continuer avec « Paramètres
  avancés ».
- **Point d'entrée** : `driveClientProvider` (`lib/features/account/`),
  `null` sans compte. Il n'est lu que depuis `lib/features/account/` et
  `lib/features/settings/` (garde-fou dans `no_account_journeys_test.dart`).
- **Essai réel (manuel, hors CI)** :
  `flutter test integration_test/drive_client_real_test.dart -d <appareil>`.
  Deux gestes sur l'appareil : choisir le compte, accepter l'accès. Seul
  le fichier `spendings-drive-test.json` est touché, puis supprimé.

## Synchronisation manuelle (étapes 6.3 à 6.6)

- **Où** : Réglages → tuile « Synchronisation » → « Synchroniser », visible
  seulement avec un compte Google connecté. Elle remplace le bouton
  « Sauvegarder maintenant » de l'étape 6.3.
- **Consentement** : le premier tap ouvre l'écran d'accès au dossier caché
  de l'application (`drive.appdata`) ; jamais avant, jamais sans geste.
- **Fichier** : `spendings-snapshot.json` dans `appDataFolder`. Sans fichier,
  il est créé. Sinon l'appli le lit, le contrôle, le **fusionne** avec les
  données locales (la ligne la plus récente gagne, `deviceId` en cas
  d'égalité, suppressions comprises), l'envoie, puis écrit le résultat en
  local. Aucune confirmation d'écrasement.
- **Verrou optimiste** : l'envoi précise la révision (`headRevisionId`) lue ;
  si un autre appareil a modifié le fichier entre-temps, l'appli relit et
  refusionne, trois essais au plus, puis demande de réessayer. Une saisie
  faite pendant la synchro est conservée en local et partira à la suivante.
- **Échecs** : réseau, quota, accès refusé, fichier illisible ou d'une version
  plus récente : message dédié, données et état mémorisé inchangés.
- **Essai réel (manuel, hors CI)** :
  `flutter test integration_test/sync_real_test.dart -d <appareil>`.
  Deux gestes sur l'appareil (compte, consentement) ; simule deux appareils
  sur `spendings-sync-test.json` et le supprime à la fin.

## Synchronisation automatique (étape 6.7)

- **Activation** : après une première synchro manuelle réussie (le consentement
  Drive est alors déjà donné), l'interrupteur « Synchronisation automatique »
  apparaît dans la tuile, activé. Le couper mémorise `auto_sync_off` dans
  `app_meta` ; sans compte, il n'y a ni interrupteur ni synchro automatique.
- **Déclencheurs** (app ouverte uniquement, aucune tâche en arrière-plan) :
  5 s après le lancement ; au retour au premier plan si la dernière tentative
  date de 5 min ou plus ; au retour du réseau ; 30 s après la dernière
  modification des données, et seulement si leur contenu a vraiment changé
  (empreinte mémorisée dans `app_meta`, qui évite qu'une synchro en déclenche
  une autre).
- **Silencieuse** : jamais de fenêtre ni de message. Un accès non accordé ou un
  fichier distant illisible arrête la synchro automatique jusqu'à la prochaine
  synchro manuelle ou au prochain lancement. Hors-ligne, elle attend le retour
  du réseau. Autres échecs : nouvel essai après 1, 2, 4 … 30 minutes au plus.
- **Dépendance** : `connectivity_plus` (permission `ACCESS_NETWORK_STATE`,
  ajoutée automatiquement au manifeste).

### État de synchro (étape 6.8)

- **Où** : sous-titre de la tuile « Synchronisation », quand la synchro
  automatique est active (sinon : « Jamais synchronisé » ou la date de la
  dernière synchro, comme en 6.6).
- **États** : « Synchronisé à l'instant / il y a X min / il y a X h » (au-delà
  de 24 h, la date), « Synchronisation en cours… », « Hors-ligne — reprise au
  retour du réseau », « Problème temporaire — nouvel essai automatique »,
  « Accès à Google Drive à renouveler », « Fichier Drive illisible ou d'une
  version plus récente ». Le texte relatif se rafraîchit chaque minute.
- **Reprise** : pour les deux derniers états, le bouton devient
  « Réessayer » (synchro manuelle, seule à pouvoir rouvrir le consentement
  Drive). Une synchro réussie lève le problème. Une pastille apparaît alors
  sur l'onglet Réglages jusqu'à la reprise.
- **En mémoire** : l'état n'est pas conservé entre deux lancements (la
  synchro de démarrage le recalcule) ; aucune table ni migration.

## Purge des tombstones (étape 6.9)

- **Règle** : un enregistrement supprimé (*tombstone*) est retiré après
  **90 jours** (date de suppression strictement plus ancienne). Une ligne
  active n'est jamais retirée.
- **Quand** : pendant une synchro réussie seulement. Le fichier Drive et la
  base locale sont nettoyés ensemble ; un appareil qui ne synchronise jamais
  ne purge rien. Aucun écran, réglage ni message.
- **Références** : une ligne n'est retirée que si plus aucune ligne conservée
  ne la référence (remboursement → dette → personne ; transaction →
  catégorie). Le tombstone d'une catégorie par défaut supprimée est toujours
  conservé, sinon elle serait recréée au démarrage.
- **Limite connue** : un appareil resté plus de 90 jours sans synchroniser
  peut faire réapparaître des lignes supprimées entre-temps (leur suppression
  n'existe plus dans le fichier). Synchroniser au moins une fois tous les
  90 jours évite ce cas.
- **Essai réel (manuel, hors CI)** :
  `flutter test integration_test/purge_real_test.dart -d <appareil>`.
  Deux gestes sur l'appareil (compte, consentement) ; simule deux appareils
  sur `spendings-purge-test.json` avec une horloge avancée de 100 jours et
  supprime le fichier à la fin.

## Restauration (étape 6.4)

- **Où** : Réglages → ligne « Restaurer depuis Drive », sous « Synchronisation »,
  visible seulement avec un compte Google connecté.
- **Invitation** : sur un appareil sans donnée saisie, si une sauvegarde
  existe, la ligne l'annonce et son bouton devient le bouton principal. La
  détection est **silencieuse** : elle n'utilise qu'un accès Drive déjà
  accordé, n'ouvre jamais de fenêtre et ne montre jamais d'erreur. Sans
  accès accordé, le bouton reste disponible : le consentement s'ouvre au tap.
- **Effet** : les données synchronisées (catégories, personnes,
  transactions, dettes, remboursements) sont **remplacées** par celles de la
  sauvegarde, en une transaction ; l'historique des SMS et les réglages de
  l'appareil ne sont pas touchés. Un appareil qui contient déjà des données
  demande une confirmation. Le snapshot est contrôlé en entier avant la
  moindre écriture ; un fichier invalide ou d'une version plus récente est
  refusé sans rien changer.
- **Après** : la révision du fichier restauré est mémorisée ; la synchro
  suivante fusionne ensuite normalement. « Restaurer » reste utile pour
  repartir d'une copie propre.
- **Essai réel (manuel, hors CI)** :
  `flutter test integration_test/restore_real_test.dart -d <appareil>` ;
  travaille sur `spendings-restore-test.json` et le supprime à la fin.

## Pièges connus

- **Verrou optimiste : ne pas utiliser `version`.** Le champ `version` de
  Drive augmente aussi tout seul après un envoi. On compare
  `headRevisionId`, stable et propre au contenu (étape 6.3).
- **`DEVELOPER_ERROR` / code 10 sur Android** : package ou SHA-1 du client
  ne correspond pas à l'APK installé. Vérifier le package
  `com.veemit.spendings`, le SHA-1 (une autre machine ou une autre clé
  donne un autre SHA-1), puis patienter quelques minutes : la prise en
  compte d'un nouveau client n'est pas instantanée.
- **Connexion refusée, « accès bloqué »** : le compte n'est pas dans les
  utilisateurs de test.
- **Reconnexion demandée au bout de 7 jours** : normal tant que l'écran
  de consentement est en mode **Test** (les jetons de test expirent). Ce
  n'est pas un bug de l'app ; la validation en production (étape 8.3)
  supprime cette limite.
- **Changer de package ou de bundle ID** oblige à recréer les clients
  OAuth concernés.
- **Écran « application non vérifiée »** : attendu en mode Test pour un
  scope sensible ; continuer avec « Paramètres avancés ».
- **Message « Connexion Google mal configurée »** dans l'app : c'est le
  `DEVELOPER_ERROR` traduit ; voir la première entrée de cette liste
  (package, SHA-1, client Web).
- **Compte déjà connecté mais silencieux au démarrage** : en mode Test, la
  reconnexion silencieuse peut échouer après 7 jours ; se reconnecter
  depuis les Réglages.
