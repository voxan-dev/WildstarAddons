# NexUnitFrames – cadres d'unités pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Cadres du joueur, de la cible et de la cible de la cible pour le client WildStar **build 16042**
(API 16) sur le serveur Bezgelor. Remplace l'addon Carbine « TargetFrame »
(`<ReplaceAddon Name="TargetFrame"/>`).

![Aperçu (français)](preview.fr.png)

*L'image est dessinée à partir des couleurs et de la mise en page de l'addon, avec des valeurs d'exemple inventées ; en jeu, ce sont les polices et les graphiques du client qui sont utilisés.*

> **Pas encore testé en jeu.** Tout ce qui suit est vérifié par le smoke test face à un client simulé.

## Fonctionnalités

- **Tous les buffs et debuffs** du joueur et de la cible, sur quatre rangées (buffs du joueur,
  debuffs du joueur, buffs de la cible, debuffs de la cible). Les rangées utilisent le conteneur de
  buffs du client : icônes, nombre de cumuls, temps restant, bordure des effets dissipables et
  infobulles fonctionnent comme dans les cadres d'origine. Un clic droit sur l'un de vos buffs
  l'annule, là où le jeu le permet.
- **Barres d'incantation avec le nom du sort** pour vous et votre cible, avec les secondes restantes
  à droite. Le nom reste affiché une demi-seconde sur une barre verte après la fin de
  l'incantation, pour que même les sorts brefs restent lisibles.
- La barre d'incantation de la cible est colorée selon ce que le sort signifie pour vous : orange =
  sort normal, rouge = télégraphe d'interruption, bleu = télégraphe d'esquive, gris = ne peut pas
  être interrompu. Un badge indique l'**armure d'interruption** (`AI 2`, `BRISÉE` quand elle a
  disparu, `VERROUILLÉE` pour une armure infinie). Quand la cible est **vulnérable**, la barre
  devient magenta et se vide.
- Santé et bouclier, cible de la cible (désormais à côté du cadre de la cible), barre de ressource
  de classe.
- Chaque cadre et chaque rangée d'effets peut être déplacé : `/nexuf unlock`, glisser,
  `/nexuf lock`. Tant que les cadres sont déverrouillés, les rangées d'effets affichent un fond
  coloré et leur nom, et les barres d'incantation ainsi que les cadres de la cible et de la cible de
  la cible montrent un exemple, ce qui permet de les placer même quand rien n'est lancé ni ciblé.
- **Échelle** de 50 % à 200 % pour tous les cadres, barres d'incantation et rangées d'effets
  ensemble : curseur dans la fenêtre d'options ou `/nexuf scale 120`. **Cadres individuels** : maintenez
  Ctrl et tournez la molette de la souris au-dessus d'un cadre (5 % par cran, en plus de l'échelle
  globale). Chaque cadre grandit à partir de son coin supérieur gauche ; il faudra peut-être les
  replacer ensuite (`/nexuf unlock`).
- **Polices** : choisissez n'importe quelle police du client pour les noms (noms d'unités et de
  sorts) et pour les nombres (santé, bouclier, temps d'incantation, ressource). Le sélecteur liste
  toutes les polices de `Apollo.GetGameFonts()`, chaque ligne dans sa propre police, avec un champ
  de recherche. « Par défaut » rétablit les polices d'origine. Les addons ne peuvent pas charger
  leurs propres fichiers de police, seules les polices du client sont donc possibles.
- Fenêtre d'options (`/nexuf` ou le menu de l'interface) : activer ou désactiver chaque cadre,
  chaque barre d'incantation et chaque rangée d'effets.
- **Langues** : allemand, anglais et français (voir plus bas).

## Commandes

| Commande | Effet |
|---|---|
| `/nexuf` | Fenêtre d'options |
| `/nexuf unlock` / `/nexuf lock` | Déplacer les cadres / les fixer |
| `/nexuf reset` | Positions et tailles par défaut |
| `/nexuf scale reset` | Tailles des cadres individuels remises à 100 % |
| `/nexuf scale 120` | Échelle en pourcentage (50–200) |
| `/nexuf fonts` / `/nexuf fonts numbers` | Sélecteur de police pour les noms / les nombres |
| `/nexuf fonts reset` | Polices d'origine |
| `/nexuf lang [auto\|de\|en\|fr]` | Langue (sans argument : affiche la langue actuelle) |

La mise à jour depuis la 1.1.0 déplace une seule fois les barres d'incantation et le cadre de la
cible de la cible vers leurs nouveaux emplacements par défaut (leur taille et leur position ont
changé) ; les cadres du joueur, de la cible et de la ressource gardent les leurs.

## Langue

Les textes existent en **allemand, anglais et français** : la fenêtre d'options, les cadres
d'exemple affichés quand les cadres sont déverrouillés, les libellés des rangées d'effets, les textes
des barres d'incantation (vulnérable, badge d'armure d'interruption) et les noms des ressources de
classe. Par défaut (`auto`), l'addon suit la langue du client de jeu (variable de console
`locale.languageId` : 1 anglais, 2 allemand, 3 français ; toute autre langue retombe sur l'anglais).
Pour la forcer, cliquez sur le bouton **Langue** dans la fenêtre d'options (il fait défiler
auto → de → en → fr) ou tapez `/nexuf lang de`, `/nexuf lang en`, `/nexuf lang fr` ou
`/nexuf lang auto`. Le changement s'applique aussitôt et est enregistré avec les autres réglages
(les sauvegardes des anciennes versions restent simplement sur `auto`). Les commandes slash ainsi
que les noms de sorts et d'unités ne sont pas traduits ; les noms de sorts et d'unités viennent du
jeu, dans la langue du client.

## Smoke test

```
pip install lupa
python3 tools/smoke_test.py
```

Outre les barres d'incantation, les rangées d'effets, les options et l'enregistrement, il vérifie les
langues : détection du client, mêmes clés et mêmes paramètres en en/de/fr, `/nexuf lang` et
construction de tout dans chaque langue.
