# NexDots

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Shows other players on the **minimap** in their class color instead of icons. For the final WildStar
client (API 16), e.g. on Bezgelor. Formerly `NexGroupDots`, then a module of NexSuite; a standalone
addon again since 3.0.0.

![Preview](docs/preview.en.png)

*Illustration drawn from the addon's colors and shapes, not a screenshot.*

| Who | Symbol |
|---|---|
| Group and raid members, including your team in battlegrounds and arenas | dot |
| Friends and account friends outside the group | dot |
| Enemy players (PvP) | diamond |

Only players the minimap already marks are recolored. NexDots adds nobody: a player the client gives
no marker for stays invisible on the map.

| Class | Color | Hex |
|---|---|---|
| Warrior | Pink | FF4FA3 |
| Engineer | Orange | FF8A00 |
| Esper | Blue | 2F7BFF |
| Medic | Turquoise | 2EE6D6 |
| Stalker | Purple | A64DFF |
| Spellslinger | White | FFFFFF |

Red, yellow and green are left out on purpose, because the minimap uses them for hostile, neutral
and friendly NPCs. You set your own colors in the `/nexdots` window with a free color picker (or with
`/nexdots color <class> <RRGGBB>`); they are saved.

## Installation

Copy the folder `NexDots` to `%APPDATA%\NCSOFT\WildStar\Addons\`.

**Coming from NexGroupDots or NexSuite 0.2.0:** delete the folder `NexGroupDots` and update NexSuite to
0.3.0 or later (or remove it). While NexSuite is installed, NexDots takes over your old size and colors
at the first login.

## Commands

- `/nexdots` or the "NexDots" entry in the interface menu opens the settings window: on/off, friends, enemies, size, language, click a class and pick its color in the color picker or as a hex value, "Default color" resets it
- `/nexdots status` shows the status and help
- `/nexdots on` / `/nexdots off` switches between dots and the normal icons
- `/nexdots friends` / `/nexdots enemies` turns dots for friends / diamonds for enemy players on and off
- `/nexdots small` / `medium` / `normal` changes the dot size (default: `small`; `normal` scales with the zoom and gets very big)
- `/nexdots refresh` redraws all players
- `/nexdots colors` shows the current colors
- `/nexdots color <class> <RRGGBB>` sets a custom color, `/nexdots color <class> reset` restores the default. Classes: `warrior`, `engineer`, `esper`, `medic`, `stalker`, `spellslinger` (or the German names `krieger`, `techniker`, `sanitaeter`, `meuchler`, `arkanschuetze`, or the French names `guerrier`, `ingenieur`, `toubib`, `rodeur`, `arcanero`)
- `/nexdots lang auto|de|en|fr` sets the language
- `/nexdots target` shows what the client reports about the targeted player (friend, group, markers); useful when someone has the wrong icon
- `/nexdots minimap <AddonName>` hooks a minimap addon with an unknown name

## How it works

The addon does not replace the minimap. It hooks two functions of the minimap addon (`DrawGroupMember` and `HandleUnitCreated`) and swaps the icons of the markers `GroupMember`, `Friend` and `Hostile` only for the moment of drawing. Tooltips, names, filters and edge arrows stay original. Hostile NPCs keep their red dots, rivals their icon. Works with Carbine's minimap, ForgeUI, CandyUI (shows group members only while they are in range) and GuardMiniMap.

**GuardMiniMap:** found automatically. With its option for enemy players switched on, attackable players become diamonds in their class color; neutral players keep its yellow icon. GuardMiniMap draws group members in range twice; with NexDots there is one dot per player.

`python3 tools/smoke_test.py` runs the addon without the game against the drawing code of ForgeUI and CandyUI. GuardMiniMap is not part of this repository; add the path to its `GuardMiniMap.lua` to test against it too.

## Language

English, German and French. Default is the client's language; change it with the button in the window or `/nexdots lang`.
