# NexGroupDots

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

> **Part of [NexSuite](../NexSuite/README.md) since 2.0.0** (module "Group dots", `/nexdots` as before).
> This version no longer draws anything: it only hands your saved settings over to NexSuite.
> Install NexSuite, log in once, then delete the `NexGroupDots` folder.
> The description below applies to the module.

Shows group and raid members on the **minimap** as dots in their class color instead of smiley
icons. For the final WildStar client (API 16), e.g. on Bezgelor.

![Preview (English)](docs/preview.en.png)

*The image is drawn from the addon's colors and layout: the minimap and dots are an illustration, the notice below it is the addon's own text.*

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

Through NexSuite (folder `NexSuite` to `%APPDATA%\NCSOFT\WildStar\Addons\`). Keep this bridge version only until you have logged in once.

## Commands

- `/nexdots` or the "NexGroupDots" entry in the interface menu opens the settings window: on/off, size, click a class and pick its color in the color picker or as a hex value, "Default color" resets it
- `/nexdots status` shows the status and help
- `/nexdots on` / `/nexdots off` switches between dots and the normal icons
- `/nexdots small` / `medium` / `normal` changes the dot size (default: `small`; `normal` scales with the zoom and gets very big)
- `/nexdots refresh` redraws the group
- `/nexdots colors` shows the current colors
- `/nexdots color <class> <RRGGBB>` sets a custom color, `/nexdots color <class> reset` restores the default. Classes: `warrior`, `engineer`, `esper`, `medic`, `stalker`, `spellslinger` (or the German names `krieger`, `techniker`, `sanitaeter`, `meuchler`, `arkanschuetze`, or the French names `guerrier`, `ingenieur`, `toubib`, `rodeur`, `arcanero`)

## How it works

The addon does not replace the minimap. It hooks two functions of Carbine's `MiniMap` addon (`DrawGroupMember` and `HandleUnitCreated`) and swaps the group member icon for a tinted dot only for the moment of drawing. Tooltips, names, filters and edge arrows stay original; the edge arrow gets the class color as well. The dots are drawn above quest areas and other overlays. If another addon replaces the minimap, NexGroupDots has no effect there.

## Language

The module comes in English, German and French and uses the **language setting of NexSuite** (default: the client language). Switch it with `/ns lang auto|de|en|fr` or the Language button in the NexSuite options window (`/ns`). The notices of this bridge version appear in that language too.
