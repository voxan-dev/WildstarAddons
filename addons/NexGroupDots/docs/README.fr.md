# NexGroupDots

[English](../README.md) · [Deutsch](README.de.md) · **Français**

> **Fait partie de [NexSuite](../../NexSuite/docs/README.fr.md) depuis la version 2.0.0** (module « Points de groupe », `/nexdots` comme avant).
> Cette version ne dessine plus rien : elle transmet seulement vos réglages enregistrés à NexSuite.
> Installez NexSuite, connectez-vous une fois, puis supprimez le dossier `NexGroupDots`.
> La description ci-dessous concerne le module.

Affiche les membres du groupe et du raid sur la **minicarte** sous forme de points à la couleur de
leur classe au lieu des icônes souriantes. Pour le client WildStar final (API 16), p. ex. sur Bezgelor.

![Aperçu (français)](preview.fr.png)

*L'image est dessinée à partir des couleurs et de la mise en page de l'addon : la minicarte et les points sont une illustration, l'avis en dessous est le texte propre de l'addon.*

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

Via NexSuite (dossier `NexSuite` dans `%APPDATA%\NCSOFT\WildStar\Addons\`). Ne gardez cette version passerelle que jusqu'à votre première connexion.

## Commandes

- `/nexdots` ou l'entrée « NexGroupDots » du menu d'interface ouvre la fenêtre de réglages : activer/désactiver, taille, cliquer sur une classe puis choisir sa couleur dans le sélecteur ou en valeur hexadécimale, « Couleur par défaut » la réinitialise
- `/nexdots status` affiche l'état et l'aide
- `/nexdots on` / `/nexdots off` bascule entre les points et les icônes normales
- `/nexdots small` / `medium` / `normal` change la taille des points (par défaut : `small` ; `normal` suit le zoom et devient très grand)
- `/nexdots refresh` redessine le groupe
- `/nexdots colors` affiche les couleurs actuelles
- `/nexdots color <classe> <RRGGBB>` définit une couleur personnalisée, `/nexdots color <classe> reset` rétablit celle par défaut. Classes : `warrior`, `engineer`, `esper`, `medic`, `stalker`, `spellslinger` (ou les noms allemands `krieger`, `techniker`, `sanitaeter`, `meuchler`, `arkanschuetze`, ou les noms français `guerrier`, `ingenieur`, `toubib`, `rodeur`, `arcanero`)

## Fonctionnement

L'addon ne remplace pas la minicarte. Il s'accroche à deux fonctions de l'addon `MiniMap` de Carbine (`DrawGroupMember` et `HandleUnitCreated`) et remplace l'icône du membre du groupe par un point coloré uniquement le temps du dessin. Les infobulles, noms, filtres et flèches de bord restent d'origine ; la flèche de bord prend elle aussi la couleur de la classe. Les points sont dessinés au-dessus des zones de quête et d'autres superpositions. Si un autre addon remplace la minicarte, NexGroupDots n'a aucun effet.

## Langue

Le module existe en français, anglais et allemand et utilise le **réglage de langue de NexSuite** (par défaut : la langue du client). Changez-la avec `/ns lang auto|de|en|fr` ou le bouton Langue de la fenêtre d'options de NexSuite (`/ns`). Les messages de cette version passerelle apparaissent aussi dans cette langue.
