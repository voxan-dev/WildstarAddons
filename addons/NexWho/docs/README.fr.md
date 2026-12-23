# NexWho – Qui est en ligne, pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Liste filtrable des joueurs en ligne pour le client WildStar **build 16042** sur l'émulateur
de serveur Bezgelor. Affiche niveau, classe, guilde, statut et lieu actuel.

![Aperçu de NexWho](preview.fr.png)

*Aperçu dessiné à partir de la mise en page et des couleurs de l'addon, avec des entrées inventées. En jeu, ce sont les polices, sprites et icônes d'objets du client qui sont utilisés.*

## Fonctionnalités

- **Scanner le serveur** : interroge tous les joueurs en ligne via plusieurs recherches `/who`
- **Ma zone** : `/who` pour votre zone actuelle · **Entrée dans le champ Nom** : chercher un nom sur le serveur
- Filtres : nom, plage de niveaux, classe (plusieurs), nom de guilde, « sans guilde connue »
- Colonnes : nom, niveau, classe, guilde, statut (en ligne/absent/occupé), lieu – cliquer sur un en-tête pour trier
- **Chuchoter** et **Inviter** pour chaque joueur
- Langues : français, anglais, allemand (`/nwho lang de|en|fr|auto`)

## Installation

1. Téléchargez `NexWho-<version>.zip` dans les [Releases](../../../releases).
2. Décompressez dans `%APPDATA%\NCSOFT\WildStar\Addons\` → `...\Addons\NexWho\toc.xml`.
3. Lancez le client ; cochez « Charger les addons obsolètes » si nécessaire.

## Utilisation

| Commande | Effet |
|---|---|
| `/nwho` ou `/nexwho` | Ouvrir/fermer la fenêtre (aussi dans le menu d'interface) |
| `/nwho scan` | Ouvrir la fenêtre et scanner le serveur |
| `/nwho lang de\|en\|fr\|auto` | Choisir la langue |

## Origine des données

`/who` ne renvoie que nom, niveau, classe, race, voie et zone – **ni guilde ni statut**.
NexWho complète ces colonnes à partir d'autres sources :

| Colonne | Source |
|---|---|
| Niveau, classe, lieu | `/who` (tous les joueurs en ligne) |
| Guilde | joueurs ayant NexWho (canal `NexWho`), votre liste de guilde, joueurs à proximité |
| Statut | joueurs ayant NexWho, messages de chat reçus |

Les joueurs utilisant NexWho apparaissent avec un nom bleu. Sans l'une de ces sources, guilde
et statut affichent « – » / « En ligne ».

## Limites

- Bezgelor autorise 10 `/who` par 60 s et renvoie au plus 50 joueurs par recherche. Un scan
  utilise 6 recherches (`/who a`, `e`, `i`, `o`, `u`, `y`) ; NexWho attend automatiquement à la limite.
- Le scan suppose que `/who <texte>` cherche les noms contenant le texte. Pas encore vérifié dans
  le client : si un scan ne trouve que votre zone, le client interprète le texte autrement.
- Lieu = zone renvoyée par `/who`, sans sous-zone.
- Les noms de classes français et allemands sont des suppositions (`Locale.lua`).

## Licence

[MIT](../LICENSE). WildStar est une marque de NCSOFT. Ce projet n'est pas affilié à NCSOFT.
