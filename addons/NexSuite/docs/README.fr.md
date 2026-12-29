# NexSuite

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Plusieurs outils en **un seul** addon. WildStar affiche chaque dossier d'addon (chaque `toc.xml`)
comme une entrée distincte dans la fenêtre des addons, et la plupart des addons ajoutent leur propre
entrée au menu d'interface. Une suite de petits addons remplit les deux listes. NexSuite regroupe
ses outils en modules d'un seul addon.

![Aperçu de la fenêtre d'options de NexSuite (français)](preview.fr.png)

*Aperçu dessiné à partir de la mise en page et des couleurs de l'addon (pas une capture d'écran) ; la fenêtre d'options avec la liste des modules et le bouton de langue ; version 0.2.0, qui avait encore le module Points de groupe.*

[Plan de migration (en allemand)](MIGRATION.de.md)

## Ce que vous obtenez

- **Une seule entrée** sous Échap → Addons et un bouton sous Échap → Configurer.
- Des **modules** que vous activez et désactivez dans une seule fenêtre d'options (`/ns`) ou avec
  `/ns on|off <module>`. Un module désactivé n'a ni événements, ni minuteurs, ni fenêtres.
- **Une seule entrée dans le menu d'interface**, « NexSuite », avec un petit menu pour ses modules
  et les options.
- **Regroupement dans le menu d'interface :** les entrées d'autres addons qui partagent un préfixe
  (par défaut : `Nex`, `ForgeUI`, `Candy`) forment une seule entrée avec un petit menu. La recherche
  dans le menu trouve toujours chaque entrée, et l'épinglage fonctionne comme avant. Les groupes
  peuvent être modifiés dans les options.

Modules de la version 0.3.0 :

| Module | Était | Commande |
|---|---|---|
| ItemAdd | NexItemAdd 1.0.0 | `/bia`, `/itemadd` |

Les points de la minicarte (module GroupDots en 0.2.0) sont de nouveau un addon séparé : [NexDots](../../NexDots/docs/README.fr.md).
NexDots reprend vos anciens réglages depuis NexSuite.

## Langue

NexSuite et tous ses modules (actuellement ItemAdd) existent en français, anglais et allemand. Par
défaut, ils suivent la langue du client du jeu. Il y a **un seul** réglage de langue pour toute la suite :

- le bouton **Langue** de la fenêtre d'options (`/ns`) fait défiler Auto → Deutsch → English → Français, ou
- `/ns lang auto|de|en|fr` dans le chat ; `/ns lang` sans argument affiche la langue actuelle.

Le changement est immédiat (les fenêtres sont réétiquetées, pas besoin de `/reloadui`) et enregistré
avec les réglages du compte.

## Ce que le client n'autorise pas

La fenêtre des addons appartient à l'addon protégé `ProtectedAddons/Options`. Aucun addon ne peut la
remplacer ni la modifier, et les fonctions qui la sous-tendent (`GetAddons`, `SetAddonLoadCondition`)
ne sont pas accessibles aux addons ordinaires. Il reste donc une entrée par `toc.xml`, c'est pourquoi
les modules vivent dans un seul addon.

Si un autre addon remplace le menu d'interface (ForgeUI, CandyUI), le regroupement est impossible ;
NexSuite conserve alors son entrée unique et l'indique dans les options.

## Commandes

`/ns` options · `/ns list` · `/ns on <module>` · `/ns off <module>` · `/ns lang [auto|de|en|fr]` · `/nexsuite` fonctionne aussi.

## Écrire un module

Copiez `docs/ModuleTemplate.lua` dans `Modules/` et ajoutez-le à `toc.xml` après `Options.lua`.
`Modules/ItemAdd.lua` est un véritable portage d'un addon autonome ; son en-tête énumère chaque modification.

## Test smoke sans le jeu

```
pip install lupa
python3 tools/smoke_test.py
```

Exécute l'addon en Lua 5.1 contre une API client simulée et un substitut du menu d'interface :
regroupement, popup, recherche, modules activés/désactivés, enregistrement et chargement, fenêtre
d'options, un ancien addon autonome encore installé, la passerelle qui reprend ses réglages, un menu
d'interface chargé tardivement et le modèle de module, ainsi que le scénario des langues
(égalité des clés des textes anglais, allemands et français, détection de la langue, `/ns lang`,
bouton des options, modules et passerelle).

Pas encore testé en jeu.
