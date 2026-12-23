# NexAmps – recherche d'AMP pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Un panneau de recherche qui s'ancre à droite de la page des AMP de la fenêtre des Capacités, pour le
client WildStar **build 16042** (API 16) sur le serveur Bezgelor. Tapez un mot et chaque AMP dont le
**nom ou le texte de l'infobulle** le contient s'illumine, dans la liste comme dans la roue des AMP.

![Aperçu (français)](preview.fr.png)

*Aperçu produit par le test de fumée (`tools/smoke_test.py`), dessiné à partir de la mise en page de
l'addon avec des AMP inventés et une roue d'AMP simulée, recherche de « kritisch ». En jeu, ce sont
les polices du client et la vraie roue qui sont utilisées.*

> **Pas encore testé en jeu.** Tout ce qui suit tourne dans le test de fumée contre un client simulé.

## Fonctionnalités

- **Recherche dans les noms et les textes d'infobulle.** Plusieurs mots : tous doivent correspondre,
  `-mot` exclut, la casse et les accents n'ont pas d'importance. La catégorie et le palier comptent
  aussi (`assaut`, `p2`, `palier 3`). Entrée saute au premier résultat, Échap efface (un second Échap ferme).
- **Résultats mis en évidence** : le mot recherché brille dans le nom, et une ligne de l'infobulle
  autour de l'occurrence s'affiche dessous.
- **Puces de filtre** : les six catégories d'AMP aux couleurs de la roue (clic = uniquement celle-ci,
  clic droit = ajouter/retirer) et l'état : tous, actifs, choisissables, verrouillés, favoris.
- **La roue suit la liste** : les AMP qui ne correspondent pas sont estompés (désactivable), un clic
  sur un résultat fait défiler la roue jusque-là et place un repère pulsant autour de l'AMP.
- **Choisir** sur les AMP choisissables appelle le gestionnaire de clic de la roue d'origine : toutes
  les règles et tous les messages restent ceux de Carbine. Comme dans l'original, le choix ne compte
  qu'après **Enregistrer** dans la fenêtre des Capacités ; d'ici là, « CHOISI » s'affiche.
- **Favoris** (bouton `+` sur chaque ligne), enregistrés par personnage ; les favoris sont toujours en tête.
- Tri par catégorie, nom, coût, palier ou état. Barre de points avec les points d'AMP libres et le total.
- S'ancre à la fenêtre des Capacités et la suit. Faites-la glisser pour la placer librement, **Ancrer**
  la ramène. Langues : anglais, allemand, français (suit la langue du client, modifiable).

## Installation

Copiez le dossier `NexAmps` dans `%APPDATA%\NCSOFT\WildStar\Addons\` de sorte que
`...\Addons\NexAmps\toc.xml` existe, ou installez-le depuis le NexusLauncher. NexAmps ne remplace
**aucun** addon de Carbine ; il s'ouvre tout seul quand vous passez à l'onglet AMP.

## Commandes

| Commande | Effet |
|---|---|
| `/amp` (aussi `/amps`, `/nexamps`) | Ouvre la fenêtre des Capacités sur l'onglet AMP avec la recherche ; de nouveau : ferme la recherche |
| `/amp <mots>` | Ouvre et cherche tout de suite, p. ex. `/amp crit -pvp` |
| `/amp dock` | S'ancre de nouveau à la fenêtre des Capacités |
| `/amp auto` | Désactive (ou réactive) l'ouverture automatique avec l'onglet AMP |
| `/amp reset` | Ancre et réinitialise tous les filtres |
| `/amp lang [auto\|de\|en\|fr]` | Règle la langue (sans argument : affiche la langue actuelle) |
| `/amp aide` | Courte aide dans le chat |

La langue suit le client (`auto`). Pour la changer, cliquez sur le bouton de langue (**AUTO / DE / EN / FR**) dans la
barre de titre de la recherche (clic gauche : suivante, clic droit : précédente) ou utilisez `/amp lang`. La fenêtre est
reconstruite immédiatement ; le réglage est enregistré pour le compte.

## Fonctionnement

- Les données des AMP viennent de `AbilityBook.GetEldanAugmentationData(AbilityBook.GetCurrentSpec())`,
  le même appel que celui de l'addon Carbine `AbilityAMPs`.
- Les fenêtres de la roue sont lues via `Apollo.GetAddon("AbilityAMPs")` ; NexAmps s'accroche derrière
  son `RedrawAll` pour que l'atténuation et le repère soient de nouveau corrects après chaque
  reconstruction. Le repère se trouve dans la couche supérieure de la roue, jamais dans le conteneur
  que Carbine parcourt.
- Si un autre addon remplace `AbilityAMPs`, NexAmps reste utilisable comme liste de recherche, mais
  sans repère dans la roue et sans **Choisir**.

## Test de fumée

```
pip install lupa
python3 tools/smoke_test.py                      # 469 vérifications avec des AMP inventés
python3 tools/smoke_test.py . apercu.html las.json 7   # facultatif : vrais AMP issus du las.json de Datacube
```

## Licence

MIT, voir [LICENSE](../LICENSE).
