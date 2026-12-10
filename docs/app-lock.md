# Verrouillage de l'app (étape 7.5)

Réglages → « Verrouiller l'app » demande l'écran de verrouillage d'Android
(empreinte, visage, PIN, schéma ou mot de passe de l'appareil) à l'ouverture
de Spendings. Désactivé par défaut. L'app ne stocke aucun code : elle délègue
tout à Android via `local_auth`.

## Comportement

- **Activer ou désactiver** : une authentification réussie est d'abord
  demandée. Annulée, l'interrupteur ne change pas.
- **Au lancement** : écran de verrou plein écran, l'invite système s'ouvre
  seule ; si elle est annulée, le bouton « Déverrouiller » la relance. Tant
  que l'app est verrouillée, son contenu n'est pas construit.
- **Retour d'arrière-plan** : l'app se reverrouille si elle est restée plus
  de 60 s en arrière-plan (constante `appLockDelay`). L'invite système ne
  compte pas comme une sortie.
- **Aperçu masqué** : quand le verrouillage est actif, la fenêtre porte
  `FLAG_SECURE` : contenu caché dans les applications récentes, captures
  d'écran bloquées.
- **Bouton retour** quand l'app est verrouillée : quitte l'app.
- **Appareil sans écran de verrouillage** : l'activation est refusée avec un
  message. Si l'appareil perd son écran de verrouillage alors que le
  verrouillage est actif, la désactivation est permise sans authentification
  (pas de blocage définitif).

## Données

Le réglage est la clé `app_lock_enabled` de `app_meta` (`true`/`false`) : local
à l'appareil, absent du snapshot de sauvegarde et jamais synchronisé. Aucun
résultat d'authentification n'est stocké ni envoyé. Seule permission ajoutée :
`USE_BIOMETRIC`.

## Limites

- La restauration d'une sauvegarde sur un autre appareil ne réactive pas le
  verrouillage.
- Le texte de l'invite système (boutons, titre) est celui d'Android.
- Les notifications de rappel (7.2) affichent leur texte habituel sur
  l'écran verrouillé d'Android.

## Essai sur appareil

1. Réglages → activer « Verrouiller l'app » : l'invite s'ouvre.
2. Quitter l'app, revenir avant 1 minute : aucun verrou ; après 1 minute :
   écran de verrou et invite.
3. Fermer complètement puis rouvrir : verrou à l'ouverture, aucun flash du
   contenu.
4. Annuler l'invite : l'écran reste ; « Déverrouiller » la relance.
5. Applications récentes : aperçu masqué ; capture d'écran impossible.
6. Désactiver l'interrupteur (avec authentification) : plus de verrou ni de
   masquage.
