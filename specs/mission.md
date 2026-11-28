# Mission

## Énoncé

Aider chacun à savoir, à tout moment, **où va son argent, d'où il vient, et qui doit quoi à qui** — y compris pour l'argent qui circule en Mobile Money, suivi automatiquement à partir des SMS — avec des données qui restent la propriété de l'utilisateur, stockées dans son propre Google Drive.

## Public cible

Application **grand public**, publiée sur le Google Play Store et l'App Store :

- particuliers qui veulent suivre leurs dépenses et leurs rentrées d'argent au quotidien ;
- personnes qui prêtent ou empruntent régulièrement de l'argent (famille, amis, collègues, tontines informelles) et perdent le fil des remboursements ;
- utilisateurs de Mobile Money (Orange Money, Moov Money, Wave, MTN MoMo) dont une grande partie des dépenses et rentrées passent par leur portefeuille mobile ;
- utilisateurs attentifs à la confidentialité, qui ne veulent pas confier leurs finances à un serveur tiers.

## Problèmes résolus

1. **« Je ne sais pas où passe mon argent. »** → saisie rapide des dépenses et revenus, catégories, soldes et résumés par période.
2. **« J'ai oublié à qui j'ai prêté / combien je dois encore. »** → registre des dettes (ce que je dois) et des créances (ce qu'on me doit), par personne.
3. **« On m'a remboursé une partie, mais combien reste-t-il ? »** → suivi des remboursements partiels et du statut de chaque dette.
4. **« Je ne veux pas perdre mes données en changeant de téléphone. »** → sauvegarde et synchronisation via le Google Drive de l'utilisateur.
5. **« Je paie tout en Mobile Money et je n'ai pas le temps de tout saisir. »** → lecture automatique des SMS de confirmation Mobile Money (Android), transactions proposées à valider en un geste.

## Fonctionnalités cœur

| Domaine | Ce que l'utilisateur peut faire |
|---|---|
| Dépenses | Enregistrer montant, date, catégorie, note ; modifier, supprimer, filtrer |
| Revenus | Idem pour les rentrées d'argent (salaire, ventes, cadeaux…) |
| Dettes (je dois) | Enregistrer un montant dû à une personne, une échéance optionnelle |
| Créances (on me doit) | Enregistrer un montant prêté à une personne, une échéance optionnelle |
| Remboursements | Ajouter des remboursements partiels ou totaux à une dette/créance |
| Statut | Voir automatiquement : **en cours**, **partiellement remboursé**, **soldé**, **en retard** |
| Personnes | Voir, par contact, le solde net (« Ali me doit 15 000 au total ») |
| Mobile Money (Android) | Détection des SMS de confirmation (envoi, réception, retrait, paiement, frais) d'Orange Money, Moov Money, Wave et MTN MoMo ; boîte « À valider » ; import ponctuel des anciens SMS sur une période choisie |
| Tableau de bord | Solde du mois, dépenses par catégorie, total dû / total à recevoir |
| Données | Connexion Google, sauvegarde et synchronisation entre appareils via Drive |

## Principes directeurs

- **Les données appartiennent à l'utilisateur.** Aucun serveur backend propre : les données vivent sur l'appareil et dans le Google Drive de l'utilisateur. Nous n'avons accès à rien.
- **Les SMS ne quittent jamais le téléphone.** La lecture des SMS est optionnelle et désactivée par défaut ; seuls les SMS des expéditeurs Mobile Money reconnus sont analysés, sur l'appareil. Le texte brut des SMS n'est ni envoyé ni synchronisé vers Drive : seules les transactions validées par l'utilisateur le sont.
- **L'utilisateur garde la main.** Une transaction détectée dans un SMS n'est jamais enregistrée sans validation explicite.
- **Hors-ligne d'abord.** L'application est pleinement utilisable sans connexion ; la synchronisation se fait quand le réseau est disponible.
- **Saisie en quelques secondes.** Ajouter une dépense ne doit pas prendre plus de 3 interactions.
- **Exactitude des montants.** Pas d'arrondis flottants : montants stockés en unités mineures entières, devise explicite.
- **Multi-devises et internationalisable.** Devise par défaut configurable (XOF, EUR, USD…), interface en français d'abord, prête pour d'autres langues.
- **Simple avant d'être complet.** Chaque fonctionnalité livrée est utilisable de bout en bout avant d'en ajouter une autre.

## Hors périmètre (pour l'instant)

- Connexion aux comptes bancaires ou aux API des opérateurs Mobile Money (seule la lecture des SMS sur l'appareil est prévue).
- Lecture des SMS sur iOS (interdite par le système) : sur iPhone, la saisie reste manuelle.
- Paiement ou transfert d'argent depuis l'application.
- Partage de données entre plusieurs utilisateurs (comptes familiaux).
- Version web ou desktop.
- Conseils financiers ou d'investissement.

## Indicateurs de réussite

- Un nouvel utilisateur enregistre sa première dépense en moins d'une minute après l'installation.
- Aucune perte de données lors d'un changement de téléphone (restauration depuis Drive).
- Le statut de chaque dette/créance est toujours cohérent avec la somme de ses remboursements.
- Sur Android, une transaction Mobile Money apparaît dans « À valider » quelques secondes après la réception du SMS, sans doublon, avec le bon montant, sens et frais.
