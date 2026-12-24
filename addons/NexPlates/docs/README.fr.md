# NexPlates – barres de nom pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Barres de nom dans l'esprit de Plater pour le client WildStar **build 16042** (API 16) sur le serveur
Bezgelor. Elles restent affichées, même à pleine vie et sans cible. Remplace l'addon Carbine
« Nameplates » (`<ReplaceAddon Name="Nameplates"/>`).

![Aperçu (français)](preview.fr.png)

*L'image est dessinée à partir des positions et couleurs de l'addon, avec des valeurs inventées et des
icônes provisoires. En jeu, ce sont les polices et icônes du client.*

> **Pas encore testé en jeu.** La logique passe le test automatique avec un client simulé. Les termes
> français n'ont pas été comparés à ceux du client.

## Fonctions

- **Barre de vie** avec pourcentage, valeur ou les deux, une traînée pâle qui montre l'effet du dernier
  coup, et de fins bords pour le bouclier et l'absorption.
- **Tous les debuffs** avec cumuls et temps restant. Les vôtres viennent en premier avec un bord clair,
  ceux qui peuvent être dissipés ont un bord violet. Le reste est compté en `+N`. Au choix : seulement
  les vôtres, ou aussi les buffs.
- **Bande d'armure d'interruption** sous la barre : un segment par interruption encore nécessaire. Une
  bande grise continue signifie immunisé.
- **Barre d'incantation** avec nom et secondes. Orange = normal, rouge = à interrompre, bleu = à
  esquiver, gris = immunisé. Quand l'ennemi est vulnérable, la barre devient violette et se vide.
- **Menace** par la couleur de la barre ou du bord : bleu = tout va bien, jaune = limite, orange =
  danger. En tank, le sens est inversé.
- **Cible** plus grande et entre crochets, marqueurs de raid, icônes de quête, couleurs de classe,
  guilde.
- **Par groupe d'unités** : plaque complète, nom seulement ou désactivé. Votre cible actuelle a
  toujours une plaque complète.
- **Options** (`/np`) avec aperçu en direct, cinq modèles et des profils partagés par tous les
  personnages. Chaque personnage garde son propre choix.

## Ce que le client ne fournit pas

- **La menace en pourcentage n'existe que pour votre cible.** Le serveur n'envoie pas de liste pour les
  autres ennemis. Ils ont une couleur selon qui ils attaquent, sans nombre.
- La menace s'affiche en groupe. Pour la voir seul, activez « Aussi en solo ».
- Une unité cachée (derrière un mur, dans le sol) n'a pas de plaque, sauf si c'est votre cible. L'option
  « Cachés (derrière un mur, dans le sol) » change cela.
- Le rôle automatique vient du groupe. S'il est faux, choisissez-le à la main.

## Commandes

| Commande | Effet |
|---|---|
| `/np` ou `/nexplates` | Fenêtre d'options |
| `/np profile <nom>` | Changer de profil |
| `/np info` | Affiche ce que le client signale sur les plaques proches (pour les rapports de bug) |
| `/np reset` | Profil actuel aux valeurs par défaut |
| `/np lang [auto\|de\|en\|fr]` | Langue |

Ne l'utilisez pas avec d'autres addons de barres de nom (CandyUI_Nameplates, ForgeUI_Nameplates,
SteadyPlates) : deux plaques apparaîtraient par unité.

## Test

```
pip install lupa
python3 tools/smoke_test.py
```
