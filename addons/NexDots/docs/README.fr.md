# NexDots

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Affiche les autres joueurs sur la **minicarte** dans la couleur de leur classe au lieu d'icônes. Pour le
client WildStar final (API 16), p. ex. sur Bezgelor. Anciennement `NexGroupDots`, puis module de
NexSuite ; de nouveau un addon séparé depuis la version 3.0.0.

![Aperçu](preview.en.png)

*Illustration dessinée à partir des couleurs et formes de l'addon, pas une capture d'écran.*

| Qui | Symbole |
|---|---|
| Groupe et raid, y compris votre équipe en champ de bataille et en arène | point |
| Amis et amis de compte hors du groupe | point |
| Joueurs ennemis (JcJ) | losange |

Seuls les joueurs déjà marqués par la minicarte changent de couleur. NexDots n'ajoute personne : un joueur
sans marqueur du client reste invisible sur la carte.

| Classe | Couleur | Hex |
|---|---|---|
| Guerrier | Rose | FF4FA3 |
| Ingénieur | Orange | FF8A00 |
| Esper | Bleu | 2F7BFF |
| Toubib | Turquoise | 2EE6D6 |
| Rôdeur | Violet | A64DFF |
| Arcanero | Blanc | FFFFFF |

Le rouge, le jaune et le vert sont exclus volontairement, car la minicarte les utilise pour les PNJ
hostiles, neutres et amicaux. Vous réglez vos propres couleurs dans la fenêtre `/nexdots` avec un
sélecteur de couleur libre (ou avec `/nexdots color <classe> <RRGGBB>`) ; elles sont enregistrées.

## Installation

Copiez le dossier `NexDots` dans `%APPDATA%\NCSOFT\WildStar\Addons\`.

**Depuis NexGroupDots ou NexSuite 0.2.0 :** supprimez le dossier `NexGroupDots` et mettez NexSuite à jour vers
0.3.0 ou plus (ou retirez-le). Tant que NexSuite est installé, NexDots reprend votre taille et vos couleurs à
la première connexion.

## Commandes

- `/nexdots` ou l'entrée « NexDots » du menu d'interface ouvre la fenêtre de réglages : activer/désactiver, amis, ennemis, taille, langue, cliquer sur une classe puis choisir sa couleur dans le sélecteur ou en valeur hexadécimale, « Couleur par défaut » la réinitialise
- `/nexdots status` affiche l'état et l'aide
- `/nexdots on` / `/nexdots off` bascule entre les points et les icônes normales
- `/nexdots friends` / `/nexdots enemies` active ou désactive les points des amis / les losanges des ennemis
- `/nexdots small` / `medium` / `normal` change la taille des points (par défaut : `small` ; `normal` suit le zoom et devient très grand)
- `/nexdots refresh` redessine tous les joueurs
- `/nexdots colors` affiche les couleurs actuelles
- `/nexdots color <classe> <RRGGBB>` définit une couleur personnalisée, `/nexdots color <classe> reset` rétablit celle par défaut. Classes : `warrior`, `engineer`, `esper`, `medic`, `stalker`, `spellslinger` (ou les noms allemands `krieger`, `techniker`, `sanitaeter`, `meuchler`, `arkanschuetze`, ou les noms français `guerrier`, `ingenieur`, `toubib`, `rodeur`, `arcanero`)
- `/nexdots lang auto|de|en|fr` règle la langue
- `/nexdots target` affiche ce que le client indique sur le joueur ciblé (ami, groupe, marqueurs) ; utile quand quelqu'un a la mauvaise icône
- `/nexdots minimap <NomAddon>` s'accroche à un addon de minicarte au nom inconnu

## Fonctionnement

L'addon ne remplace pas la minicarte. Il s'accroche à deux fonctions de l'addon de minicarte (`DrawGroupMember` et `HandleUnitCreated`) et remplace les icônes des marqueurs `GroupMember`, `Friend` et `Hostile` uniquement le temps du dessin. Les infobulles, noms, filtres et flèches de bord restent d'origine. Les PNJ hostiles gardent leur point rouge, les rivaux leur icône. Fonctionne avec la minicarte de Carbine, ForgeUI, CandyUI (n'affiche les membres du groupe qu'à portée) et GuardMiniMap.

**GuardMiniMap :** détecté automatiquement. Si son option pour les joueurs ennemis est activée, les joueurs attaquables deviennent des losanges dans la couleur de leur classe ; les joueurs neutres gardent l'icône jaune. GuardMiniMap dessine deux fois les membres du groupe à portée ; avec NexDots, il n'y a qu'un point par joueur.

`python3 tools/smoke_test.py` teste l'addon sans le jeu avec le code de dessin de ForgeUI et CandyUI. GuardMiniMap ne fait pas partie de ce dépôt ; ajoutez le chemin de son `GuardMiniMap.lua` pour le tester aussi.

## Langue

Français, anglais et allemand. Par défaut la langue du client ; changez-la avec le bouton de la fenêtre ou `/nexdots lang`.
