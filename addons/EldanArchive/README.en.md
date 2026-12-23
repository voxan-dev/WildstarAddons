# Eldan Archive

[Deutsch](README.md) · **English** · [Français](README.fr.md)

WildStar addon (client 16042, API 16) that brings everything worth knowing about Nexus into one window: items, abilities, creatures, zone maps and lore.

The addon uses only the original WildStar client art and icons and is available in German, English and French (detected automatically).

![Preview of the Eldan Archive item database (English)](docs/preview.en.png)

*Preview drawn from the addon's own window layout and colours (not a screenshot); the item database with example rows; the 3D preview is a placeholder.*

## Features

| Section | Contents |
|---|---|
| **Item Database** | Every item in the client, by category, with search (name or ID), quality colours, tooltip on hover and a 3D preview on your own character. Shift-click posts a link to chat. GMs on Bezgelor pick an amount and get the item with the “Get item” button (/c item add). |
| **Creature Viewer** | 3D models of nearby units, creatures from the Galactic Archive or any creature ID; show current target, rotate, history. |
| **Nexus Cartographer** | Every zone map, centred and fitted; jump to the current zone. |
| **Ability Database** | All abilities by class, with search, details (cast time, cooldown, range, cost, description) and the game tooltip. |
| **Nexus Lore** | Datacubes, journals and tales per zone, with progress, texts and voice playback. |

Note: the client only shows lore and archive content your character has unlocked.

## Installation

1. Download the latest release from [Releases](../../releases).
2. Unzip into `%APPDATA%\NCSOFT\WildStar\Addons\` – the folder must be named `EldanArchive`.
3. Start the game or type `/reloadui`.

## Usage

- Open it from the interface menu or with `/eldan` or `/ea`.
- Pick a section on the start page; **<** takes you back.
- Hold the left mouse button to rotate the datacube on the start page.
- **Language:** defaults to the client language (German, English, French). Switch with the language button at the top of the window (Auto → DE → EN → FR) or with `/eldan lang auto|de|en|fr`. The choice is saved; it applies everywhere after `/reloadui`.

## License

[MIT](LICENSE) © voxan-dev

Inspired by the former addon "Galaxy Library"; Eldan Archive is an independent rewrite that contains none of its code.
