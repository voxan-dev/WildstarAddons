# NexMeter – Compteur de dégâts, de soins et de menace pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Compteur sobre et plat pour le client WildStar **build 16042** (API 16) sur le serveur
Bezgelor : barres aux couleurs des classes, pas de cadres lourds, taille et position libres.

![Aperçu](preview.fr.png) ![Vues graphiques](preview-grafik.fr.png)

*Aperçus générés par le test smoke (`tools/smoke_test.py`) à partir de la disposition des fenêtres
de l'addon, avec des noms et des chiffres inventés ; en jeu, les polices du client s'y ajoutent.*

## Fonctions

- **Jusqu'à huit fenêtres**, chacune peut afficher n'importe quel mode :
  **Dégâts, Soins, Dégâts subis, Menace**.
  Au départ il y en a deux : fenêtre 1 = compteur, fenêtre 2 = menace.
- **Menu** (trois traits dans l'en-tête) : ajouter une fenêtre pour n'importe quel mode, supprimer
  la fenêtre, graphique ou liste, menace seulement en combat, réafficher les fenêtres masquées,
  verrouiller cette fenêtre ou toutes, rapport dans le chat, effacer tous les combats.
- **Rapport** : envoie le top 5 de n'importe quelle fenêtre au groupe, à l'instance, à la guilde ou en
  « dire » – aussi les capacités d'un joueur ou la liste de menace, selon ce que montre la fenêtre.
- **Flèche** à gauche de l'en-tête : choisir le mode et le combat – combat actuel, **Total** ou l'un des
  10 derniers combats (nommés d'après l'ennemi qui a subi le plus de dégâts). Le titre et le sous-titre ne réagissent pas aux clics : on y déplace la fenêtre.
- Par ligne : total, par seconde et part du groupe. Votre propre ligne est encadrée.
- **Clic sur une ligne** : détail par capacité (part, taux de critiques ; infobulle avec coups,
  plus gros coup, surplus de soins). Clic droit : retour.
- **Vues graphiques** (bouton dans l'en-tête ; il nomme la vue affichée) :
  - **Course contre le boss** (dégâts) : la piste représente la vie de l'ennemi principal, chaque
    joueur court sur son couloir ; son point se trouve là où il aurait amené le boss à lui seul.
    La ligne blanche indique la vie déjà perdue. Sous *Total*, la piste montre à la place la part
    des dégâts du groupe.
  - **Corde de menace** (par défaut pour la menace) : le joueur qui a l'aggro est fixé à 100 %,
    tous les autres sont des points avec leurs initiales qui glissent vers lui ; la zone rouge
    commence à 90 %. Les points glissent vers leur nouvelle place au lieu de sauter. Votre propre
    point a un anneau blanc.
- **Menace** : le top 5 de la liste de menace de votre cible, avec les vraies valeurs du serveur
  (événement `TargetThreatListUpdated`). Pourcentage du joueur qui a l'aggro ; à partir de 90 %,
  votre valeur devient rouge. La fenêtre de menace apparaît en combat et disparaît ensuite.
- Le **vol de vie** compte comme soin, sur sa propre ligne dans le détail ; ce qui dépasse la
  vie maximale est du surplus de soins (calculé d’après votre vie à cet instant).
- Les familiers comptent pour leur propriétaire. Dégâts = vie + bouclier + absorbé (sans les
  dégâts excédentaires), exactement comme sur la page du journal de combat de datacube.nexus.
- Toutes les fenêtres (position, taille, mode, verrouillage) sont enregistrées par personnage. Langues : français,
  anglais, allemand – suit la langue du client, modifiable avec `/nm lang`.

## Installation

Copiez le dossier `NexMeter` dans `%APPDATA%\NCSOFT\WildStar\Addons\` de sorte que
`...\Addons\NexMeter\toc.xml` existe, ou installez-le via le NexusLauncher.

## Commandes

| Commande | Effet |
|---|---|
| `/nm` ou `/nexmeter` | Afficher/masquer toutes les fenêtres (aussi dans le menu d'interface) |
| `/nm reset` | Effacer tous les combats enregistrés |
| `/nm lock` | Verrouiller/déverrouiller toutes les fenêtres (le cadenas ne verrouille que sa fenêtre) |
| `/nm threat` | Afficher/masquer la fenêtre de menace (en crée une s'il n'y en a pas) |
| `/nm fenetre [mode]` | Ajouter une fenêtre (par défaut : dégâts) |
| `/nm report [n]` | Envoyer le top n (5 par défaut) de la fenêtre 1 dans le chat de groupe |
| `/nm mode damage\|heal\|taken\|threat` | Définir le mode de la fenêtre 1 (aussi `degats\|soins\|subis\|menace`) |
| `/nm view graphic\|list` | Vue graphique ou liste dans la fenêtre 1 (aussi `vue graphique\|liste`) |
| `/nm lang [auto\|de\|en\|fr]` | Afficher ou définir la langue (`auto` = langue du client, enregistrée par personnage) |

## Limites

- La menace n'est connue que pour votre **cible actuelle** et seulement pour le **top 5** – le
  serveur n'envoie pas davantage, et uniquement aux joueurs qui ciblent l'ennemi.
- Seuls vous et votre groupe sont comptés ; les autres joueurs à proximité sont ignorés.
- Un combat se termine quand plus personne du groupe n'est en combat et que rien ne s'est passé
  pendant 2 secondes.

## Test sans le jeu

```
pip install lupa
python3 tools/smoke_test.py . apercu.html
```

Joue un court combat de groupe (dégâts, familier, soins, dégâts subis, liste de menace) contre une
API client simulée, vérifie les chiffres et les clics, et écrit un aperçu HTML des fenêtres.
