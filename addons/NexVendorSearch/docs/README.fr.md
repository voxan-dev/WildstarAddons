# NexVendorSearch – Recherche chez les marchands pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Ajoute un champ de recherche à la fenêtre de marchand standard du client WildStar
**build 16042** (Bezgelor). L'addon Vendor d'origine reste inchangé.

![Aperçu de NexVendorSearch](preview.fr.png)

*Aperçu dessiné à partir de la mise en page et des couleurs de l'addon, avec des entrées inventées. En jeu, ce sont les polices, sprites et icônes d'objets du client qui sont utilisés.*

## Fonctionnalités

- Champ de recherche au-dessus de la fenêtre du marchand, affiché automatiquement quand vous parlez à un marchand
- Filtre la liste du marchand **directement** pendant la saisie : nom, type d'objet ou catégorie
  (p. ex. `potion`, `épée`, `arme`) ; plusieurs mots doivent tous correspondre
- « Utilisables » : masque les objets dont vous ne remplissez pas les conditions
- Si la liste du marchand n'est pas reconnue, les résultats s'affichent dans une liste à part à côté
  de la fenêtre, avec icône, couleur de qualité, prix, taille de pile, stock, infobulle et bouton
  **Acheter** (Maj : acheter 5 fois)
- Échap dans le champ ou le bouton ✕ efface la recherche
- Langues : français, anglais, allemand

## Installation

1. Téléchargez `NexVendorSearch-<version>.zip` dans les [Releases](../../../releases).
2. Décompressez dans `%APPDATA%\NCSOFT\WildStar\Addons\` → `...\Addons\NexVendorSearch\toc.xml`.
3. Lancez le client ; cochez « Charger les addons obsolètes » si nécessaire.

## Commandes

| Commande | Effet |
|---|---|
| `/nvs list on` / `off` | Toujours afficher la liste à part / seulement en secours |
| `/nvs lang de\|en\|fr\|auto` | Choisir la langue |
| `/nvs debug` | Lister les fenêtres de marchand trouvées (pour signaler un bug) |

## Fonctionnement

Les noms de champs dans le `Vendor.lua` d'origine ne sont pas documentés ; NexVendorSearch
s'appuie donc sur leurs propriétés : la fenêtre du marchand est la plus grande fenêtre principale
visible de l'addon Vendor ; les lignes de la liste sont les fenêtres dont les données sont une
offre (table avec `idUnique`) ou un objet. Les lignes qui ne correspondent pas sont masquées et la
liste est réorganisée ; seules les lignes masquées par NexVendorSearch sont réaffichées. Si
aucune ligne n'est reconnue, la liste à part s'ouvre automatiquement dès la saisie.

## Limites

- Pas encore testé dans le client. Si le filtre direct ne fonctionne pas, la barre affiche
  « Liste du marchand non reconnue » et la liste à part prend le relais.
- Les onglets Vente/Rachat ne sont filtrés que si leurs lignes portent un objet comme données.
- Si le marchand regroupe les objets sous des en-têtes, des espaces peuvent rester dans un groupe.

## Licence

[MIT](../LICENSE). WildStar est une marque de NCSOFT. Ce projet n'est pas affilié à NCSOFT.
