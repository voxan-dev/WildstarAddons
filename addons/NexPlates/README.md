# NexPlates – nameplates for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Nameplates in the spirit of Plater for the WildStar client **build 16042** (API 16) on the Bezgelor
server. They stay on screen, even at full health and without a target. Replaces the Carbine addon
"Nameplates" (`<ReplaceAddon Name="Nameplates"/>`).

![Preview (English)](docs/preview.en.png)

*The image is drawn from the addon's own positions and colors, with made-up values and placeholder
icons. In game the client's fonts and icons are used.*

> **Not tested in game yet.** The logic runs in the smoke test against a mocked client.

## Features

- **Health bar** with percent, value or both, a pale trail that shows what the last hit cost, and
  thin edges for shield and absorb.
- **All debuffs** with stacks and time left. Yours come first with a bright border, dispellable ones
  have a violet border. What does not fit is counted as `+N`. Optional: only yours, or buffs too.
- **Interrupt armor band** under the bar: one segment per interrupt that is still needed. A solid
  grey band means immune.
- **Cast bar** with spell name and seconds. Orange = normal, red = interrupt it, blue = dodge it,
  grey = immune. While the enemy is vulnerable the bar turns violet and drains.
- **Threat** as bar or border color: blue = all good, yellow = getting close, orange = danger. As a
  tank the meaning is reversed.
- **Target** larger and in brackets, raid markers, quest icons, class colors, guild.
- **Per group of units**: full plate, name only or off (hostile, neutral, group, friendly players,
  NPCs, pets, yourself). Your current target always gets a full plate.
- **Options** (`/np`) with a live preview, five templates (clean, compact, tank, healer, loud) and
  profiles that all characters share. Each character remembers its own choice.

## What the client does not deliver

- **Threat in percent exists for your current target only.** The server sends the list for nothing
  else. Other enemies get the color from whom they are attacking, without a number.
- Threat is shown in groups. To see it alone, switch on "Also when playing alone".
- Units you cannot see (behind a wall, in the ground) have no plate, unless they are your target.
  "Hidden (behind walls, in the ground)" changes that.
- The automatic role uses your role in the group. If it is wrong, set the role by hand.

## Commands

| Command | Effect |
|---|---|
| `/np` or `/nexplates` | Options window |
| `/np profile <name>` | Switch profile |
| `/np info` | Lists what the client reports about nearby plates (for bug reports) |
| `/np reset` | Current profile back to the defaults |
| `/np lang [auto\|de\|en\|fr]` | Language |

Do not run it together with other nameplate addons (CandyUI_Nameplates, ForgeUI_Nameplates,
SteadyPlates): you would see two plates per unit.

## For developers

| File | Content |
|---|---|
| `Config.lua` | One line per setting. Options window, defaults and checks of saved profiles come from it |
| `Draw.lua` | Draws a plate from a plain table, for the world and for the preview |
| `NexPlates.lua` | Units, reading the game state, threat, profiles, commands |
| `Options.lua` | Options window and preview |
| `Locale.lua` | Texts in English, German and French |

```
pip install lupa
python3 tools/smoke_test.py
```
