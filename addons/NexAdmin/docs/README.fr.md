# NexAdmin – Boîte à outils MJ pour WildStar sur Bezgelor

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Une seule fenêtre pour les commandes qu'un MJ tape toute la journée sur le serveur Bezgelor
(client **build 16042**, API 16) : mode dieu, dégâts sur votre cible en quatre paliers, boutons
rapides, destinations de téléportation mémorisées, positions enregistrées (« locs ») à copier-coller
et objets par ID ou par commandes Datacube collées.

![Aperçu de NexAdmin](preview.fr.png)

*Aperçu dessiné à partir de la mise en page de la fenêtre de l'addon, avec des entrées inventées.
En jeu, ce sont les polices, les graphismes et les icônes d'objets du client qui sont utilisés.*

> **Pas encore testé en jeu.** Tout ce qui suit est vérifié par le smoke test face à un client simulé.

Le serveur contrôle chaque commande d'après les droits de votre compte ; sans droits de MJ, il la
refuse et il ne se passe rien.

## Pages

| Page | Ce qu'elle fait | Commande serveur |
|---|---|---|
| **Contrôle** | Mode dieu activé/désactivé et son statut | `/c death god on\|off`, `/c death status` |
| | Votre cible perd 1 %, 10 %, 40 % ou 100 % de ses PV max. (infligés par vous : les phases de PV et le crédit du kill fonctionnent) | `/c script damage <pourcentage>` |
| | Boutons rapides : ressusciter, interrompre la cible, tuer la cible avec butin, où suis-je, niveau 50, +1 platine, descendre de monture, quitter l'instance, règles de mort | `death revive`, `script interrupt`, `loot pinata kill`, `script where`, `character level 50`, `currency character add credits 1000000`, `mount dismount`, `instance leave`, `death status` |
| | N'importe quelle autre commande (sans `/c`, Entrée l'envoie) | – |
| **Téléports** | Mémoriser l'endroit où vous vous trouvez (nom facultatif) ou coller une ligne (`/c teleport coordinates x y z [monde]`, la ligne `Teleport here:` de `/c script where`, ou simplement des nombres). Renommer sur place, monter, supprimer ; **Y aller !** vous y téléporte | `/c teleport coordinates x y z [monde]` |
| **Positions** | Enregistrer votre position ; quatre notations (`x y z`, `x, y, z`, `{x, y, z}`, ligne `/c tp`) ; **Copier** place une ligne dans le presse-papiers, **Tout copier** toutes les lignes ; **→ TP** en fait une destination de téléportation. Conserve les 50 dernières | – |
| **Objets** | ID d'objet + quantité + **Obtenir !** (affiche le nom et l'icône pendant la saisie), ou coller des commandes Datacube, **Lire**, puis obtenir un objet ou tous (NexItemAdd intégré) | `/c item add <ID> [quantité]` |
| **Commandes** | Coller une liste de commandes quelconque, une par ligne (`#` met une ligne en commentaire) ; **Lire**, puis les parcourir une à une avec **Suivante ▶** ; **Retour** revient d'une étape (pour réessayer), **Passer** avance sans envoyer, **Vider** efface la liste. Affiche le compteur, la commande suivante et celle d'après | ce que dit chaque ligne |

Les téléportations, les positions, la notation des positions, la voie d'envoi des commandes et la
langue sont enregistrées par compte.

## Minibarre

Pour ne pas garder la grande fenêtre ouverte : cliquez sur **Minibarre** dans l'en-tête ou tapez
`/nza bar`. Une barre fine avec **MENU** (grande fenêtre), **GOD**, **1 % / 10 % / 40 % / 100 %**,
**Relever**, **Couper** (interrompre la cible), **Butin !** (tuer la cible avec butin), **+ Pos.** et
**▶** (ligne suivante de la liste de commandes, avec compteur). Déplacez-la par **NEX** ; position et
visibilité sont enregistrées par compte. La réponse à un clic s'affiche un instant sous la barre.

## Commandes

- `/nexadmin` ou `/nza` – ouvrir ou fermer la fenêtre (aussi dans le menu de l'interface)
- `/nza bar` – afficher ou masquer la minibarre
- `/nza loc` – enregistrer une position sans ouvrir la fenêtre
- `/nza god` – activer ou désactiver le mode dieu
- `/nza bang` – changer la voie d'envoi des commandes (voir plus bas)
- `/nza lang [auto|de|en|fr]` – régler la langue (sans argument : affiche la langue actuelle)

## Langue

La fenêtre existe en **allemand, anglais et français**. Par défaut (`auto`), elle suit la langue du
client de jeu (variable de console `locale.languageId` : 1 anglais, 2 allemand, 3 français ; toute
autre langue retombe sur l'anglais). Pour la forcer, cliquez sur le bouton **Langue** dans
l'en-tête de la fenêtre (il fait défiler auto → de → en → fr) ou tapez `/nza lang de`,
`/nza lang en`, `/nza lang fr` ou `/nza lang auto`. La fenêtre est réécrite aussitôt ; le choix est
enregistré par compte (les sauvegardes des anciennes versions restent simplement sur `auto`).
Seuls les libellés et les explications sont traduits : les commandes MJ elles-mêmes
(`/c death revive`, …), les noms d'instances et les noms d'objets de Datacube restent inchangés.

## Voie d'envoi des commandes

Comme NexItemAdd, les commandes partent via `ChatSystemLib.Command("/c …")`, comme si vous les
aviez tapées dans le chat. Si cela n'atteint pas le serveur sur votre client, le bouton **Voie** en
bas (ou `/nza bang`) bascule sur `!…` dans le canal Dire, que Bezgelor accepte aussi.

Le mode dieu s'affiche comme activé après que vous l'avez activé ici ; le serveur y met fin à la
déconnexion, l'affichage peut donc être faux après une reconnexion. **Statut** interroge le serveur.

## Smoke test sans le jeu

```
pip install lupa
python3 tools/smoke_test.py
```

Charge l'addon face à un client simulé, parcourt les six pages et vérifie chaque commande envoyée,
les notations des positions, le texte du presse-papiers, l'enregistrement/le chargement, que chaque
événement XML a une fonction, ainsi que les langues (détection du client, mêmes clés et mêmes
paramètres en en/de/fr, commande `/nza lang`, construction de la fenêtre dans chaque langue).

## Licence

[MIT](../LICENSE) © voxan-dev
