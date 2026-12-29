# WildStarAddons

[English](README.md) · [Deutsch](README.de.md) · [Français](README.fr.md)

Collection sélectionnée d'addons WildStar classiques pour le
[NexusLauncher](https://github.com/voxan-dev/NexusLauncher) et le
serveur Bezgelor (build client 16042).

Les addons proviennent d'une archive de la section WildStar de CurseForge.
Seuls les addons dont la licence autorise la redistribution sont inclus.

## Contenu

| Addon | Auteur | Version | Licence | Testé (16042) | Description |
|---|---|---|---|---|---|
| NexGroupDots | voxan-dev | 1.3.1 | MIT | ☐ | Membres du groupe et du raid en points aux couleurs de classe sur la minicarte |
| NexAdmin | voxan-dev | 1.3.0 | MIT | ☐ | Boîte à outils MJ pour Bezgelor : mode dieu, dégâts sur la cible 1/10/40/100 %, téléports mémorisés, positions à copier, ajout d'objets |
| NexBags | voxan-dev | 0.1.1 | MIT | ☐ | Fenêtre de sacs épurée : recherche, cadres de qualité nets, destruction par combinaison de touches, vente du rebut |
| NexCoordinate | voxan-dev | 1.0.0 | MIT | ☐ | Fabrication à coordonnées en série : choisit les additifs pour la variante voulue |
| NexCatalog | Zhevron, voxan-dev | 1.3.1 | GPL-3.0 | ☐ | Journal d'instances : butin des aventures, donjons et raids, avec liste de souhaits |
| NexLFG | voxan-dev | 1.3.2 | MIT | ☐ | Recherche de groupe sur tout le serveur pour donjons, aventures et raids |
| NexMeter | voxan-dev | 1.1.0 | MIT | ☐ | Compteur de dégâts, de soins et de menace : barres plates aux couleurs de classe, course contre le boss, menace en corde |
| NexSuite | voxan-dev | 0.1.0 | MIT | ☐ | Plusieurs outils en un seul addon : modules activables dans une fenêtre d'options, une seule entrée dans le menu d'interface, regroupe les autres entrées |
| NexVendorSearch | voxan-dev | 1.1.0 | MIT | ☐ | Ajoute un champ de recherche à la fenêtre du marchand |
| NexWho | voxan-dev | 1.0.1 | MIT | ☐ | Liste filtrable des joueurs en ligne : niveau, classe, guilde, statut, lieu |
| EldanArchive | voxan-dev | 0.2.0 | MIT | ☐ | Objets, capacités, créatures, cartes et lore de Nexus ; les MJ obtiennent les objets d'un clic |
| Builder | YellowKiwi | 0.4.6 | Public Domain | ☐ | Enregistrer et changer vos LAS personnalisés |
| CandyUI | Neil Smith | 0.7 | GPL-3.0 | ☐ | Remplacement complet de l'interface : cadres d'unité, plaques de nom, minicarte, ressources et plus |
| CarbineUIFixes | Zod Bain@Jabbit | 0.7.2 | MIT | ☐ | Ensemble de correctifs pour les addons Carbine |
| CostumesExpanded | Aramunn | 15.0 | MIT | ☐ | Affiche tous les objets des emplacements de costume |
| DiscoTelegraphs | Narthorn | 11.0 | GPL-3.0 | ☐ | Fait clignoter les télégraphes en couleurs changeantes (/disco) |
| ForgeUI | WintyBadass | 0.5.13 | MIT | ☐ | Remplacement complet de l'interface : barres d'action, cadres d'unité, plaques de nom, inventaire et plus |
| ForgeUI_ActionSets | Veex | – | MIT | ☐ | Gestionnaire de capacités et d'ensembles d'actions pour ForgeUI |
| Killroy | Scriptorium | 1.8.4.2 | GPL-3.0 | ☐ | Améliorations du chat : communication inter-factions et meilleur filtre RP |
| PerspectivePlates | Blaaznar | 15.0.0 | LGPL-3.0 | ☐ | Réduit les plaques de nom selon la distance |
| QuestLogImproved | Aramunn | 15.1 | MIT | ☐ | Améliorations du journal de quêtes de Carbine |
| SteadyPlates | Jos_eu | 85 | GPL-3.0 | ☐ | Plaques de nom qui restent visibles malgré les bulles en combat, avec marqueurs de menace et d'armure d'interruption |
| TapThat | Zorglub | – | GPL-3.0 | ☐ | Réussit automatiquement les événements CSI comme Rapid Tap, Métronome et Mémoire |
| Threat | Zhevron | 2.1.1 | GPL-3.0 | ☐ | Indicateur de menace |
| UnitedDialogs | Jos_eu | 39 | GPL-3.0 | ☐ | Meilleures bulles de dialogue de quête : contrôle au clavier, réglages de police, regroupées |
| YetAnotherCombatMod | Neotms | 1.2.6 | BSD-3-Clause | ☐ | Options de vue à la souris dans un seul menu, plus réglages de ciblage |
| tLoot | Toez & Olivar Nax | 2.4 | MIT | ☐ | Remplacement de la fenêtre de jet de butin |

La liste complète, lisible par machine, se trouve dans `manifest.json`.
Les addons composés de plusieurs dossiers (CandyUI, ForgeUI) doivent être installés en entier.

## Installation

**NexusLauncher :** section « Addons » → Addons recommandés → Installer.

**Manuelle :** copier tous les dossiers d'un addon (voir `folders` dans `manifest.json`)
depuis `addons/` vers `%APPDATA%\NCSOFT\WildStar\Addons\`, puis redémarrer le client.

## Licences et droits d'auteur

Chaque addon reste la propriété de ses auteurs et est distribué sous la licence présente
dans son dossier ou indiquée sur sa page de projet CurseForge (`source` dans `manifest.json`).
Les addons sont reproduits sans modification. Seuls les fichiers de licence manquants ont
été ajoutés, d'après la licence indiquée sur CurseForge ou dans le dépôt du projet. Toute
modification du code est documentée dans un fichier `MODIFICATIONS.md` dans le dossier de l'addon.

Auteurs qui ne souhaitent pas voir leur addon ici : merci d'ouvrir une issue, l'addon sera retiré.

WildStar est une marque de NCSOFT. Ce projet n'est affilié ni à NCSOFT,
ni à Carbine Studios, ni à CurseForge.

## Contribuer

Proposez un nouvel addon en ouvrant une issue avec le lien CurseForge et sa licence.
Les addons sans licence libre sont uniquement référencés, pas reproduits.
