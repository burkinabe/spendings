# Étape 6.3 — Sauvegarde manuelle : exigences

Branche : `feat/manual-backup` · Roadmap : étape 6.3 · Date : 2026-12-03

## Contexte

6.1 a livré le client Drive (octets dans `appDataFolder`, autorisation à la
demande) et 6.2 l'export du snapshot (`Snapshot.toBytes()`,
`snapshotExporterProvider`). 6.3 les relie à **un geste de l'utilisateur** :
un bouton « Sauvegarder maintenant » qui téléverse le snapshot dans
`spendings-snapshot.json`. C'est la première fonction Drive visible, et la
première à demander le consentement `drive.appdata`.

La restauration (6.4), la fusion (6.5) et la synchro (6.6) n'existent pas
encore : une sauvegarde **remplace** le fichier distant. Il faut donc ne
jamais écraser sans le savoir le travail d'un autre appareil.

Règles reprises : sans compte connecté, les fonctions Drive sont inactives
et invisibles (5.3) ; aucune fenêtre d'autorisation sans geste explicite
(6.1) ; `driveClientProvider` n'est lu que dans `lib/features/account/` et
`lib/features/settings/`.

## Périmètre

### Inclus

1. **`BackupService`** (`lib/features/account/data/`) : exporte le snapshot,
   le téléverse (création ou mise à jour) et mémorise la dernière
   sauvegarde (D1, D2, D3).
2. **Consentement au geste** : si le scope n'est pas accordé, ouvrir le
   consentement puis réessayer une fois (D4).
3. **Tuile « Sauvegarde »** dans Réglages, sous la tuile du compte,
   visible seulement avec un compte connecté : bouton, état, dernière
   sauvegarde, erreurs, confirmation d'écrasement (D5).
4. **Textes FR et EN** (ARB).
5. **Essai réel** sur le Pixel (D7).

### Exclus

- Restauration, choix du fichier à restaurer → 6.4.
- Fusion, boucle de nouvelle tentative, sauvegarde automatique → 6.5–6.7.
- Indicateur d'état global de synchro → 6.8.
- Sauvegarde sans compte, autre destination que Drive.
- Historique de plusieurs sauvegardes : un seul fichier, remplacé.

## Décisions

- **D1. Un seul fichier.** `spendings-snapshot.json` dans `appDataFolder`,
  type `application/json`, créé s'il n'existe pas, sinon mis à jour.
- **D2. Écraser avec verrou.** La **révision** Drive (`headRevisionId`) du
  fichier est comparée à celle que **cet appareil** a mémorisée à sa
  dernière sauvegarde :
  - égales → mise à jour avec `expectedRevision` ;
  - différentes, ou jamais sauvegardé depuis cet appareil/ce compte alors
    qu'un fichier existe → **confirmation** « Une sauvegarde existe déjà,
    elle sera remplacée », puis mise à jour avec la version lue ;
  - `modifiedElsewhere` pendant l'envoi → retour à la confirmation.
  Aucune sauvegarde n'écrase silencieusement une autre.
  *Correction constatée à l'essai réel (2026-12-03) :* le champ `version`
  de Drive, retenu en 6.1 (D2), augmente aussi **tout seul** quelques
  secondes après un envoi (v1 à la création, v2 à la relecture) : il
  faisait demander une confirmation sans cause. `headRevisionId`,
  `md5Checksum` et `modifiedTime` restent stables et ne changent qu'avec le
  contenu ; on verrouille donc sur `headRevisionId` (le client Drive de
  6.1 est adapté : `DriveFileInfo.revision`, `expectedRevision`).
- **D3. Mémoire locale.** Dans `app_meta` (jamais dans le snapshot) :
  identifiant du compte Google, révision Drive et date (UTC) de la dernière
  sauvegarde réussie. Un autre compte connecté = « jamais sauvegardé ».
  Aucune table ni migration ; pas de jeton, pas d'e-mail.
- **D4. Autorisation.** Au tap seulement : jeton sans fenêtre ; si « non
  autorisé », `requestAccess()` (consentement), puis un seul nouvel
  essai ; refus ou fermeture = message « accès refusé », rien d'envoyé.
- **D5. Interface.** Tuile `ListTile` : titre « Sauvegarde », sous-titre
  « Dernière sauvegarde : <date> » ou « Jamais sauvegardé », bouton
  « Sauvegarder maintenant » (désactivé pendant l'envoi, avec
  indicateur). Messages (snackbar) : réussite, hors-ligne, quota, accès
  refusé, autre ; aucune donnée ni texte brut d'erreur affiché. Absente
  sans compte connecté ou hors Android/iOS.
- **D6. Confidentialité.** Le snapshot ne passe que par la mémoire, jamais
  journalisé ni affiché ; seul le chemin vers Drive le reçoit.
- **D7. Validation réelle.** Sur le Pixel : première sauvegarde (avec
  consentement), seconde (version croissante), hors-ligne, et le cas
  « modifié ailleurs » provoqué par le test d'intégration manuel (hors CI).
