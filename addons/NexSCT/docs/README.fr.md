# NexSCT 1.6.2

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Texte de combat défilant dans l'esprit de MikScrollingBattleText (MSBT), avec un look holo WildStar.

![Aperçu (français)](preview.fr.png)

*L'image est dessinée à partir des couleurs et de la mise en page de l'addon, avec des valeurs d'exemple inventées ; en jeu, ce sont les polices et les graphiques du client qui sont utilisés.*

1. Extrayez le dossier NexSCT dans `%APPDATA%\NCSOFT\WildStar\Addons\`. Le fichier `toc.xml` doit se trouver directement dans le dossier NexSCT.
2. Ouvrez « Nex … » → « NexSCT » dans le menu d'interface, ou tapez `/nexsct` ou `/sct` dans le chat. Après une mise à jour, `/reloadui` charge la nouvelle version.
3. En haut, vous choisissez la zone (Reçus, Infligés, Alertes), en dessous la page (Zone, Texte, Critiques, Général). Faites glisser les panneaux colorés à l'endroit souhaité.
4. Fermez la fenêtre avec X ou Échap. WildStar enregistre les réglages pour le compte. Les réglages de la version 1.4 sont repris.

## Zones

- **Reçus :** dégâts et soins que vous subissez (dégâts avec un signe moins). Vos auto-soins n'apparaissent qu'ici.
- **Infligés :** ce que vous et vos compagnons infligez.
- **Alertes :** combat on/off, coups de grâce, vie basse (sous 35 %, de nouveau après être repassé au-dessus de 50 %), vos interruptions.

Chaque zone a sa propre taille, animation, sens, alignement, durée, police et couleurs.

## Police BD

Sur la page **Texte**, la police **Comic** dessine les nombres, les noms de sorts, les pastilles et les alertes dans un style bande dessinée (Bangers). WildStar ne charge pas de polices personnelles, chaque caractère est donc une image dans le dossier `Glyphs`. Les noms avec des caractères hors alphabet latin gardent la police du jeu. La police est sous SIL Open Font License (`Glyphs/OFL.txt`).

## Animations

- **Droit :** monte à la verticale.
- **Arc :** le classique de MSBT, la ligne part sur le côté et revient. Les dégâts reçus partent à gauche, les dégâts infligés à droite.
- **Latéral :** chaque ligne a sa propre rangée et se déplace à l'horizontale.
- **Oblique :** en diagonale.
- **Fixe :** reste en place et s'estompe, les nouvelles lignes repoussent les anciennes.

## Critiques

Les critiques ont leur propre couleur, une police plus grande (Normal, Grand, Énorme, Méga), un éclair et des rails à gauche et à droite. Le style de critique détermine où ils apparaissent :

- **Pow :** le critique apparaît fixe au centre de la zone, une taille trop grand, puis se cale à sa taille.
- **Secousse :** fixe au centre, le critique tremble jusqu'à s'estomper.
- **Défiler :** défile avec les autres lignes et tremble brièvement.

## Coups

- Le grand nombre est le coup entier. Des pastilles colorées indiquent la part du bouclier et de l'absorption. Si le bouclier ou l'absorption a entièrement absorbé le coup, le nombre prend cette couleur.
- Pastille **MULTI** pour les coups multiples et les soins multiples. Les soins de bouclier dans la couleur du bouclier, les nouveaux boucliers d'absorption sous la forme « +800 » dans la couleur de l'absorption.
- Dévié et Immunisé apparaissent dans la zone correspondante.

## Général

- **Regrouper :** les coups d'un même sort en 0,4 s (zone, cadence rapide) forment une seule ligne avec la somme et une pastille « ×3 ».
- **Multi-Hits :** désactivés, les lignes supplémentaires des multi-coups et multi-soins disparaissent.
- **Nombres courts :** 12345 devient 12,3k, 2000000 devient 2M.
- **Soins en excès** sous forme de pastille pâle « (80) » après le soin.
- **Minimum :** les coups plus faibles sont masqués, les critiques restent visibles.
- **Types de dégâts :** dégâts colorés selon leur type (physique blanc acier, tech turquoise, magie violet) au lieu de la couleur de la zone.
- Chaque alerte (combat, coups de grâce, vie basse, dévié/immunisé, interruptions) peut être désactivée individuellement.

NexSCT supprime les nombres de dégâts et de soins de FloatText tant que l'addon est chargé. Pour restaurer l'affichage par défaut, désactivez NexSCT et rechargez l'interface.

## Langue

NexSCT existe en français, anglais et allemand et suit par défaut la langue du client. Pour changer : utilisez la ligne **Langue** de la page **Général** (Auto, Deutsch, English, Français), ou tapez `/sct lang auto|de|en|fr` dans le chat ; `/sct lang` sans argument affiche la langue actuelle. Le changement est immédiat et enregistré avec les autres réglages du compte.

**Test sans le jeu :** `python3 tools/smoke_test.py` (nécessite `pip install lupa`) rejoue des événements du journal de combat, toutes les animations, la fenêtre d'options et le changement de langue contre de fausses fenêtres Apollo.
