# NexBags – fenêtre de sacs à plat pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Remplacement de la fenêtre des sacs de Carbine pour le client WildStar **build 16042** (API 16) sur le
serveur Bezgelor : une fenêtre à plat, la grille d'objets propre au client, des cadres de qualité plus
lisibles, une recherche comme NexVendorSearch, la destruction par combinaison de touches et la vente
de la camelote en un clic.

![Aperçu](preview.en.png)

*Capture d'écran du client de jeu.*

> **Pas encore testé en jeu.** Tout ce qui suit tourne dans le test de fumée contre un client simulé.
> Veuillez d'abord vérifier que les cadres de qualité se superposent exactement aux cases (voir *Limites*).

## Fonctionnalités

- **La grille propre au client** (`BagWindow`) : glisser-déposer, clic droit (utiliser/équiper/vendre),
  Maj+clic (diviser), infobulles et surbrillance des nouveaux objets fonctionnent comme d'habitude.
  Les emplacements de sac se trouvent sous la grille.
- **Cadres de qualité lisibles** : un cadre à la couleur de la qualité autour de chaque objet, 1 à 3 px,
  3 par défaut (Options), dessiné au-dessus des icônes.
- **Recherche** comme NexVendorSearch : nom, catégorie ou type ; plusieurs mots doivent tous
  correspondre ; Échap ou × efface. Les résultats passent devant, le reste est estompé.
- **Tri** (affichage uniquement) : ordre des sacs, nom, qualité, catégorie, valeur. Clic = suivant, clic droit = précédent.
- **Destruction par combinaison de touches** : maintenez **Ctrl+Alt** (ou Ctrl+Maj / Alt+Maj / non, voir
  Options) et faites un clic droit sur un objet. Le bouton **Détruire** s'ouvre juste sous la souris –
  cliquez de nouveau au même endroit pour détruire. Faire glisser un objet dans le monde demande
  aussi confirmation, comme chez Carbine.
- **Pied de fenêtre** : emplacements libres (en rouge à partir de 3 ou moins), argent, camelote avec
  nombre et valeur (l'infobulle liste les pièces), **Recycler**, **Vendre la camelote** – actif uniquement quand la
  fenêtre d'un marchand est ouverte.
- **Recycler** : le bouton du pied de fenêtre ouvre la liste de tout ce qui peut être recyclé dans vos sacs,
  la plus basse qualité d'abord, avec icône, nom à la couleur de la qualité et nombre. **Un clic sur une
  ligne recycle l'objet aussitôt**, sans confirmation. Si le recyclage consomme une clé, NexBags demande
  d'abord et affiche le nombre de clés. Les sacs et boîtes qu'un clic droit ouvre n'y figurent pas.
  Remplace la fenêtre « Tout recycler » de Carbine et s'ouvre aussi quand un autre addon la demande
  (`RequestSalvageAll`).
- S'ouvre avec **B**, depuis le menu d'interface, chez les marchands et à la banque. La position, la taille
  et les options sont enregistrées par personnage. Langues : anglais, allemand, français (suit la langue
  du client, modifiable dans les options).

## Installation

Copiez le dossier `NexBags` dans `%APPDATA%\NCSOFT\WildStar\Addons\` de sorte que
`...\Addons\NexBags\toc.xml` existe, ou installez-le depuis le NexusLauncher.
NexBags **remplace** l'addon Carbine « Inventory » (`<ReplaceAddon Name="Inventory"/>`). Pour retrouver
les anciens sacs, désactivez NexBags dans la liste des addons.

## Commandes

| Commande | Effet |
|---|---|
| `/nb` ou `/nexbags` | Afficher/masquer (comme B) |
| `/nb options` | Ouvrir les options |
| `/nb recycler` | Ouvrir la liste de recyclage (aussi `/nb salvage`) |
| `/nb reset` | Remettre la fenêtre à sa position par défaut |
| `/nb lang [auto\|de\|en\|fr]` | Règle la langue (sans argument : affiche la langue actuelle) |

La langue suit le client (`auto`). Pour la changer, cliquez sur la ligne **Langue** dans les options (clic : suivante,
clic droit : précédente) ou utilisez `/nb lang`. La fenêtre est réétiquetée immédiatement ; le nom dans le menu
d'interface change après `/reloadui`. Enregistré par personnage.

## Limites

- **Un vrai tri n'est pas possible.** `BagWindow:SwapBagItems` n'a pas d'implémentation dans la
  documentation du client, le tri ne change donc que l'affichage (comme l'option de tri de Carbine).
- **La destruction demande toujours un second clic.** Lua ne peut rien supprimer ; seul le bouton de
  confirmation protégé du client (`ActionConfirmButton`, type `DeleteItem`) le peut, après un vrai
  clic de souris.
- **La couche des cadres est calculée.** NexBags règle la taille des cases et le nombre de cases par ligne
  sur la grille et place ses propres cadres dans la fenêtre de la grille comme couche enfant, afin qu'ils
  soient dessinés au-dessus des icônes et défilent avec elles. Le client répartit les cases régulièrement
  sur toute la largeur de la grille (mesuré en jeu) ; NexBags utilise donc largeur ÷ cases par ligne comme
  espacement. La même couche intercepte le clic de destruction, mais seulement tant que la combinaison de
  touches est maintenue.
- **Le recyclage se fait objet par objet, un clic chacun**, pour la même raison (`ActionConfirmButton`,
  type `SalvageItem`).
- En remplaçant « Inventory », l'aperçu d'objet de Carbine disparaît aussi, car il fait partie de cet addon.

## Test sans le jeu

```
pip install lupa
python3 tools/smoke_test.py . apercu.html
```

Charge NexBags contre une API client simulée avec des objets inventés, parcourt la recherche, le tri, les
cadres, les options, la vente, la destruction, le recyclage, la division et le changement de langue (509 vérifications),
et écrit un aperçu HTML.
