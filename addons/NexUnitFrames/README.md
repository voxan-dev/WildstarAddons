# NexUnitFrames – unit frames for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Player, target and target-of-target frames for the WildStar client **build 16042** (API 16) on
the Bezgelor server. Replaces the Carbine addon "TargetFrame" (`<ReplaceAddon Name="TargetFrame"/>`).

![Preview (English)](docs/preview.en.png)

*The image is drawn from the addon's colors and layout with made-up sample values; in game the client's fonts and graphics are used.*

> **Not tested in game yet.** Everything below runs in the smoke test against a mocked client.

## Features

- **Every buff and debuff** on the player and on the target, in four rows (player buffs,
  player debuffs, target buffs, target debuffs). The rows use the client's own buff container,
  so icons, stack counts, time left, the dispellable border and the tooltips work like in the
  original frames. Right-click one of your own buffs to cancel it, where the game allows it.
- **Cast bars with the spell name** for you and your target, with the seconds left on the right.
  The name stays on a green bar for half a second after the cast ends, so short casts can be read.
- The target cast bar is coloured by what the cast means: orange = normal cast, red = interrupt
  telegraph, blue = evade telegraph, grey = cannot be interrupted. A badge shows the
  **interrupt armor** (`IA 2`, `BREAK` when it is gone, `LOCKED` for infinite armor). When the
  target is **vulnerable** the bar turns magenta and drains.
- Health and shield, target of target (now next to the target frame), class resource bar.
- Every frame and every aura row can be moved: `/nexuf unlock`, drag, `/nexuf lock`. While
  unlocked the aura rows show a coloured backdrop and their name, and the cast bars, target and
  target-of-target frames show a sample, so you can place them while nothing is cast or targeted.
- **Scale** from 50 % to 200 % for all frames, cast bars and aura rows together: slider in the
  options window or `/nexuf scale 120`. **Single frames**: hold Ctrl and turn the mouse wheel over
  a frame (5 % per step, on top of the overall scale). Each frame grows from its top-left corner, so you may
  want to move them afterwards (`/nexuf unlock`).
- **Fonts**: pick any font of the client for names (unit names, spell names) and for numbers
  (health, shield, cast time, resource). The picker lists every font from `Apollo.GetGameFonts()`,
  each row drawn in its own font, with a search field. "Default" goes back to the original fonts.
  Addons cannot load their own font files, so only client fonts are possible.
- Options window (`/nexuf` or the interface menu): switch each frame, cast bar and aura row on or off.
- **Languages**: German, English and French (see below).

## Commands

| Command | Effect |
|---|---|
| `/nexuf` | Options window |
| `/nexuf unlock` / `/nexuf lock` | Move frames / fix them |
| `/nexuf reset` | Default positions and sizes |
| `/nexuf scale reset` | Sizes of single frames back to 100 % |
| `/nexuf scale 120` | Scale in percent (50–200) |
| `/nexuf fonts` / `/nexuf fonts numbers` | Font picker for names / numbers |
| `/nexuf fonts reset` | Original fonts |
| `/nexuf lang [auto\|de\|en\|fr]` | Language (without an argument: show the current one) |

Updating from 1.1.0 moves the cast bars and the target-of-target frame to their new default
places once (they changed size and position); the player, target and resource frames keep theirs.

## Language

The texts come in **German, English and French**: the options window, the placeholders shown while
the frames are unlocked, the aura row labels, the cast bar texts (vulnerable, interrupt armor badge)
and the class resource names. By default (`auto`) the addon follows the language of the game client
(console variable `locale.languageId`: 1 English, 2 German, 3 French; any other language falls back
to English). To override it, click the **Language** button in the options window (cycles
auto → de → en → fr) or type `/nexuf lang de`, `/nexuf lang en`, `/nexuf lang fr` or
`/nexuf lang auto`. The change applies at once and is saved with the other settings (saves from older
versions simply stay on `auto`). Slash commands, spell names and unit names are not translated; spell
and unit names come from the game in the client's own language.

## Smoke test

```
pip install lupa
python3 tools/smoke_test.py
```

Besides the cast bars, aura rows, options and saving it checks the languages: client detection,
identical keys and placeholders in en/de/fr, `/nexuf lang`, and building everything in every language.
