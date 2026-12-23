# NexLFG – Recherche de groupe pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Addon de recherche de groupe à l'échelle du serveur pour le client WildStar **build 16042**,
conçu pour l'émulateur de serveur Bezgelor. Inscrivez-vous pour un donjon, une aventure ou un
raid avec votre ou vos rôles ; tous les joueurs ayant l'addon voient votre annonce et peuvent
vous chuchoter ou vous inviter.

![Aperçu de NexLFG](preview.en.png)

*Aperçu dessiné à partir de la mise en page et des couleurs de l'addon, avec des entrées inventées. En jeu, ce sont les polices, sprites et icônes d'objets du client qui sont utilisés.*

## Fonctionnalités

- Choix du contenu : donjons, aventures, raids, « peu importe » ou « autre »
- Rôles : Tank, Soigneur, DPS (plusieurs possibles), mode vétéran, note (60 caractères max.)
- Liste en direct de toutes les annonces du serveur : nom, niveau, classe, rôles, contenu, note, ancienneté
- Boutons **Chuchoter** et **Inviter** pour chaque annonce
- Filtre « contenu choisi uniquement », actualisation manuelle
- Avis dans le chat quand quelqu'un s'inscrit pour le même contenu (`/lfg son on|off`)
- Langues : français, anglais, allemand – suit la langue du client

## Installation

1. Téléchargez `NexLFG-<version>.zip` dans les [Releases](../../../releases) (pas l'archive « Source code »).
2. Décompressez-la dans `%APPDATA%\NCSOFT\WildStar\Addons\` pour obtenir le chemin
   `...\Addons\NexLFG\toc.xml`.
3. Lancez le client. Si l'addon est indiqué comme obsolète, cochez « Charger les addons obsolètes ».

## Utilisation

| Commande | Effet |
|---|---|
| `/lfg` ou `/nexlfg` | Ouvrir/fermer la fenêtre (aussi dans le menu d'interface) |
| `/lfg quitter` | Retirer votre annonce |
| `/lfg son on` / `off` | Avis dans le chat activés/désactivés |
| `/lfg lang de\|en\|fr\|auto` | Choisir la langue (enregistrée par compte) |

Votre annonce est répétée toutes les 2 minutes et expire automatiquement après 1 heure. Les
annonces des autres disparaissent 5,5 minutes après leur dernière mise à jour (p. ex. après une déconnexion).

## Fonctionnement

Le transport passe par le canal de discussion personnalisé `NexLFG` ; ses lignes sont masquées
dans la fenêtre de chat. Chaque client n'envoie que **sa propre** annonce (protocole `#LFG1#`,
codes indépendants de la langue). Les nouveaux clients envoient une demande de synchronisation ;
les joueurs inscrits répondent avec un délai aléatoire de 1 à 8 s. Au plus un message toutes les
2 s par joueur (limite du serveur : 15 lignes de chat par 5 s).

Pourquoi pas ICComm : Bezgelor n'ouvre que le canal ICComm `BezgelorFieldKit` et ne relaie pas
ICComm entre les joueurs.

## Limites

- Seuls les joueurs ayant l'addon voient les annonces.
- N'importe qui peut faire `/join NexLFG` et écrire dans le canal.
- La liste n'existe que dans les clients : si aucun joueur inscrit n'est en ligne, elle est vide.
- Les noms français et allemands des contenus et des classes sont des suppositions, pas encore
  vérifiées dans le client. Les corrections dans `Locale.lua` sont bienvenues.

## Traductions / contribuer

Tous les textes se trouvent dans `Locale.lua` (`en`, `de`, `fr`). Issues et pull requests bienvenues.

## Licence

[MIT](../LICENSE). WildStar est une marque de NCSOFT. Ce projet n'est pas affilié à NCSOFT.
