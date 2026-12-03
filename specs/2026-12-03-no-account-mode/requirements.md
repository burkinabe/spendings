# Étape 5.3 — Mode sans compte : exigences

Branche : `feat/no-account-mode` · Roadmap : étape 5.3 · Date : 2026-12-03

## Contexte

5.2 a livré la connexion Google (tuile « Compte Google » des Réglages,
reconnexion silencieuse). L'app ne demande aucun compte pour fonctionner :
dépenses, revenus, dettes, tableau de bord et lecture des SMS marchent
déjà en local. La mission l'exige (« hors-ligne d'abord », « les données
appartiennent à l'utilisateur ») et le tech-stack fait de SQLite la source
de vérité.

Ce qui manque n'est donc pas une fonctionnalité mais une **garantie** et
une **explication** : prouver par des tests que rien n'exige un compte,
même quand la connexion échoue ou n'aboutit pas, et dire clairement à
l'utilisateur où vivent ses données tant qu'il n'est pas connecté.

## Périmètre

### Inclus

1. **Tests de parcours sans compte** : tous les parcours cœur (dépense,
   revenu, dette, remboursement, filtres, tableau de bord, boîte
   « À valider » avec SMS collé) fonctionnent dans trois situations : plateforme sans
   connexion Google, connecté nulle part, et connexion qui échoue (D1, D4).
2. **Démarrage non bloquant** : une reconnexion silencieuse qui ne se
   termine jamais ou échoue ne retarde ni n'empêche l'affichage de
   l'app (D4).
3. **Libellé explicatif** dans la tuile « Compte Google » quand l'utilisateur
   n'est pas connecté : ses données restent sur l'appareil ; la
   sauvegarde Drive viendra avec la connexion (D2).
4. **Contrat pour l'étape 6** : la sauvegarde et la synchronisation ne
   s'activent qu'avec un compte connecté ; l'absence de compte n'est pas
   une erreur (D3).
5. Textes FR/EN, affichage à 360 dp.

### Exclus

- Nouvel écran, assistant d'accueil, carte d'invitation à se connecter
  ou tout message répété (D5).
- Réglage « mode sans compte » stocké dans `app_meta` (D1).
- Avertissement de perte de données en cas de changement de téléphone
  (à reconsidérer en 6.4, quand la restauration existera).
- Sauvegarde, restauration, synchronisation → étape 6.

## Décisions

- **D1. Rien de plus stocké.** « Sans compte » n'est pas un mode choisi :
  c'est l'état par défaut, déduit de l'absence de connexion
  (`googleAccountProvider` à `null`). Aucun réglage, aucune table.
- **D2. Libellé.** Sous-titre non connecté : « Non connecté — vos données
  restent sur cet appareil » (FR) / « Not signed in — your data stays on
  this device » (EN). Remplace « l'app fonctionne sans compte », qui
  disait ce que l'app *fait* sans dire où sont les données. Le texte tient
  à 360 dp sans débordement, en l'enveloppant sur deux lignes si besoin.
- **D3. Contrat pour 6.x.** Toute fonctionnalité Drive vérifie d'abord le
  compte connecté et se désactive proprement sans lui (aucune exception,
  aucun message d'erreur). À noter dans `docs/google-cloud-setup.md`.
- **D4. Aucune dépendance au réseau ni à Google au démarrage.** Les
  écrans cœur ne lisent jamais `googleAccountProvider` ; seule la tuile
  des Réglages l'observe. Une reconnexion silencieuse lente ou en échec
  est invisible ailleurs.
- **D5. Pas d'invitation.** L'utilisateur qui n'a pas de besoin de
  sauvegarde n'est jamais sollicité. La tuile reste le seul point d'entrée.

## Contexte technique

- `lib/features/account/` : service, providers et tuile de 5.2.
- Faux : `test/features/account/fake_google_account_service.dart`
  (`supported`, `silentAccount`, `signInFailure`).
- `pumpApp` accepte `googleAccount` (par défaut un faux non pris en charge).
- Les parcours existent déjà dans les tests des fonctionnalités ; les
  tests de 5.3 les rejouent sous les trois situations plutôt que de les
  réécrire.

## Risques

- Un futur écran qui lirait `googleAccountProvider` rendrait un compte
  obligatoire sans que personne le décide : les tests de parcours servent
  de garde-fou.
- Un sous-titre plus long peut déborder à 360 dp en français : test dédié.
- Une reconnexion silencieuse qui ne rend jamais la main ne doit pas
  garder l'app en chargement.
