# NexAlert – alerte dans la barre des tâches pour WildStar

[English](../README.md) · [Deutsch](README.de.md) · **Français**

Fait clignoter l'icône de WildStar dans la barre des tâches de Windows quand quelque chose requiert
votre attention alors que vous êtes dans une autre fenêtre : vous êtes attaqué, quelqu'un vous
chuchote, vous recevez une invitation de groupe, votre recherche de groupe a trouvé une place ou une
vérification de préparation commence. Une bannière colorée bien visible en jeu vous indique pourquoi.
Pour le client WildStar **build 16042** (API 16) sur le serveur Bezgelor.

![Aperçu de NexAlert](preview.en.png)

*Aperçu dessiné à partir des couleurs et de la mise en page de l'addon, pas une capture du jeu.*

> **Pas encore testé en jeu.** Le test de fumée (`tools/smoke_test.py`, 154 vérifications) fait
> tourner l'addon contre un client simulé. Que l'icône clignote, et combien de temps, dépend du client
> et de Windows (voir *Fonctionnement*).

## Fonctionnement

Le client offre pour cela une seule fonction : `Apollo.AlertAppWindow()`. D'après la documentation
de l'API, elle fait clignoter l'icône dans la barre des tâches quand le jeu n'a pas le focus.
Windows la fait alors clignoter et la laisse en surbrillance (orange) jusqu'à ce que vous cliquiez de
nouveau sur le jeu. Tant que le jeu est au premier plan, il ne se passe rien : les alarmes pendant
une partie normale ne vous dérangent donc pas.
Un addon ne peut pas choisir la couleur de l'icône, c'est la couleur de surbrillance de Windows.

## Alarmes

| Alarme | Quand | Barre des tâches | Bannière |
|---|---|---|---|
| Attaque | vous entrez en combat, ou quelqu'un d'autre vous inflige des dégâts (au plus toutes les 20 s) | oui | non |
| Chuchotement | chuchotement ou chuchotement de compte d'une autre personne | oui | oui |
| Invitation de groupe | quelqu'un vous invite dans un groupe | oui | oui |
| Recherche de groupe | place trouvée (donjon, aventure, JcJ) ou début d'une vérification des rôles | oui | oui |
| Vérification de préparation | votre groupe lance une vérification de préparation | oui | oui |

Chaque alarme peut être activée ou désactivée séparément pour la barre des tâches et la bannière.
La bannière pulse pendant 8 secondes dans la couleur de l'alarme ; un clic la ferme.

## Commandes

- `/nalert` – options (aussi Échap → Addons → NexAlert → Configurer)
- `/nalert test` – alarme de test après 5 secondes : cliquez dans une autre fenêtre et regardez la barre des tâches
- `/nalert on` / `/nalert off` – tout activer ou tout désactiver
- `/nalert lang [auto|de|en|fr]` – langue ; sans argument, affiche la langue actuelle

Les réglages sont enregistrés pour tout le compte.

## Langue

NexAlert parle allemand, anglais et français. Par défaut (`auto`), l'addon suit la langue du client.
Pour forcer une langue, cliquez sur le bouton **Langue** dans la fenêtre d'options (il fait défiler
auto → Deutsch → English → Français) ou tapez `/nalert lang fr`. Le changement est immédiat et
enregistré pour le compte.

## Limites

- Sous Linux (Wine/Proton), c'est le gestionnaire de fenêtres qui décide si l'indication « urgent » s'affiche.
- Les sons du jeu restent inchangés (le chuchotement et la recherche de groupe jouent déjà un son).

## Licence

MIT, voir [LICENSE](../LICENSE).
