# NexAmps – AMP finder for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

A search panel that docks to the right of the AMP page of the Abilities window, for the WildStar
client **build 16042** (API 16) on the Bezgelor server. Type a word and every AMP whose **name or
tooltip text** contains it lights up, in the list and in the AMP wheel.

![Preview (English)](docs/preview.en.png)

*Preview drawn by the smoke test (`tools/smoke_test.py`) from the addon's own window layout with
made-up AMPs and a mocked AMP wheel, searching for "kritisch". In game the client's fonts and the
real wheel are used.*

> **Not tested in game yet.** Everything below runs in the smoke test against a mocked client.

## Features

- **Search names and tooltip text.** Several words must all match, `-word` excludes, upper/lower
  case and umlauts do not matter. Category names and tiers count too (`assault`, `t2`, `tier 3`).
  Enter jumps to the first hit, Esc clears (a second Esc closes).
- **Hits highlighted**: the search word glows in the name, and a one-line excerpt of the tooltip
  around the hit is shown under it.
- **Filter chips**: the six AMP categories in the wheel's colors (click = only this one,
  right-click = add/remove) and state: all, active, pickable, locked, starred.
- **The wheel follows the list**: AMPs that do not match are faded out (can be switched off),
  clicking a hit scrolls the wheel to it and puts a pulsing target marker around it.
- **Pick** on pickable AMPs calls the original wheel's own click handler, so all rules and
  messages stay Carbine's. As in the original, picks are only kept after **Save** in the
  Abilities window; until then they show as "picked".
- **Stars** (button `+` on each row), saved per character; starred AMPs are always listed first.
- Sort by category, name, cost, tier or state. Points bar with free and total AMP points.
- Docks to the Abilities window and moves with it. Drag it to place it freely, **Dock** snaps it
  back. Languages: English, German, French (follows the client language, switchable).

## Installation

Copy the folder `NexAmps` to `%APPDATA%\NCSOFT\WildStar\Addons\` so that
`...\Addons\NexAmps\toc.xml` exists, or install it from the NexusLauncher. NexAmps does **not**
replace any Carbine addon; it opens by itself when you switch to the AMP tab.

## Commands

| Command | Effect |
|---|---|
| `/amp` (also `/amps`, `/nexamps`) | Open the Abilities window on the AMP tab with the finder; again: close the finder |
| `/amp <words>` | Open and search right away, e.g. `/amp crit -pvp` |
| `/amp dock` | Dock to the Abilities window again |
| `/amp auto` | Switch off (or on again) opening by itself with the AMP tab |
| `/amp reset` | Dock and clear all filters |
| `/amp lang [auto\|de\|en\|fr]` | Set the language (without an argument: show the current one) |
| `/amp help` | Short help in the chat |

The language follows the client (`auto`). To change it, click the language button (**AUTO / DE / EN / FR**) in the
finder's title bar (left click: next, right click: previous) or use `/amp lang`. The window is rebuilt at once;
the setting is saved per account.

## How it works

- AMP data comes from `AbilityBook.GetEldanAugmentationData(AbilityBook.GetCurrentSpec())`, the
  same call the Carbine addon `AbilityAMPs` uses.
- The wheel's windows are read from `Apollo.GetAddon("AbilityAMPs")`; NexAmps wraps its
  `RedrawAll` so dimming and marker are set again after every rebuild of the wheel. The marker
  lives in the wheel's top layer, never in the container Carbine walks through.
- If `AbilityAMPs` is replaced by another addon, NexAmps still works as a searchable list, just
  without wheel highlighting and without **Pick**.

## Smoke test

```
pip install lupa
python3 tools/smoke_test.py                      # 469 checks with made-up AMPs
python3 tools/smoke_test.py . preview.html las.json 7   # optional: real AMPs from Datacube's las.json
```

## License

MIT, see [LICENSE](LICENSE).
