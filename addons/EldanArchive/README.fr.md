# Eldan Archive

[Deutsch](README.md) · [English](README.en.md) · **Français**

Addon WildStar (client 16042, API 16) qui réunit dans une seule fenêtre tout ce qu'il faut savoir sur Nexus : objets, compétences, créatures, cartes de zone et lore.

L'addon utilise uniquement les graphismes et icônes d'origine du client WildStar et est disponible en allemand, anglais et français (détection automatique).

![Aperçu de la base d'objets d'Eldan Archive (français)](docs/preview.fr.png)

*Aperçu dessiné à partir de la mise en page et des couleurs de l'addon (pas une capture d'écran) ; la base d'objets avec des lignes d'exemple ; l'aperçu 3D est un emplacement fictif.*

## Fonctions

| Section | Contenu |
|---|---|
| **Base d'objets** | Tous les objets du client, par catégorie, avec recherche (nom ou ID), couleurs de qualité, infobulle au survol et aperçu 3D sur votre personnage. Maj+clic publie un lien dans le chat. Les MJ sur Bezgelor choisissent une quantité et obtiennent l’objet avec le bouton « Obtenir » (/c item add). |
| **Visionneuse de créatures** | Modèles 3D des unités proches, des créatures des Archives galactiques ou de n'importe quel ID ; afficher la cible, faire pivoter, historique. |
| **Cartographe du Nexus** | Toutes les cartes de zone, centrées et ajustées ; aller à la zone actuelle. |
| **Base de compétences** | Toutes les compétences par classe, avec recherche, détails (incantation, recharge, portée, coût, description) et infobulle du jeu. |
| **Lore du Nexus** | Datacubes, journaux et récits par zone, avec progression, textes et lecture audio. |

Remarque : le client n'affiche que le contenu de lore et d'archives que votre personnage a débloqué.

## Installation

1. Télécharger la dernière version dans [Releases](../../releases).
2. Décompresser dans `%APPDATA%\NCSOFT\WildStar\Addons\` – le dossier doit s'appeler `EldanArchive`.
3. Lancer le jeu ou taper `/reloadui`.

## Utilisation

- Ouvrir via le menu de l'interface ou avec `/eldan` ou `/ea`.
- Choisir une section sur la page d'accueil ; **<** pour revenir.
- Maintenir le bouton gauche de la souris pour faire pivoter le datacube sur la page d'accueil.
- **Langue :** par défaut, la langue du client (allemand, anglais, français). Changement via le bouton de langue en haut de la fenêtre (Auto → DE → EN → FR) ou avec `/eldan lang auto|de|en|fr`. Le choix est enregistré ; il s'applique partout après `/reloadui`.

## Licence

[MIT](LICENSE) © voxan-dev

Inspiré de l'ancien addon « Galaxy Library » ; Eldan Archive est une réécriture indépendante qui n'en contient aucun code.
