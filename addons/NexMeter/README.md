# NexMeter – damage, healing and threat meter for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Clean, flat meter for the WildStar client **build 16042** (API 16) on the Bezgelor server:
class-colored bars, no heavy frames, resizable and movable.

![Preview](docs/preview.en.png) ![Graphic views](docs/preview-grafik.en.png)

*Previews drawn by the smoke test (`tools/smoke_test.py`) from the addon's own window
layout, with made-up names and numbers; in game the client fonts are used.*

## Features

- **Up to eight windows**, each can show any mode:
  **Damage, Healing, Damage taken, Threat**.
  You start with two: window 1 is the meter, window 2 shows threat.
- **Menu** (three lines in the header): add a window for any mode, remove the window, graphic
  or list, show a threat window only in combat, bring back hidden windows, lock this window or all,
  report to chat, delete all fights.
- **Report**: posts the top 5 of any window to group, instance, guild or say – also the abilities of one
  player or the threat list, whatever the window shows.
- **Arrow** at the left of the header: choose the mode and the fight – current fight, **Overall** or the
  last 10 fights (named after the enemy that took the most damage). Title and subtitle take no clicks, so you can drag the window there.
- Per row: total, per second and share of the group. Your own row is outlined.
- **Click a row**: breakdown by ability (share, crit rate; tooltip with hits, max hit,
  overheal). Right-click: back.
- **Graphic views** (header button; it names the view you are looking at):
  - **Race against the boss** (damage): the track is the health of the main enemy, every
    player runs on a lane; a dot stands where that player alone has brought the boss.
    The white line is how far the boss is down. In *Overall* the track shows the share of the
    group's damage instead.
  - **Threat rope** (default for threat): the player with aggro is pinned at 100 %, everyone
    else is a dot with initials sliding towards it; the red zone starts at 90 %. Dots glide
    to their new place instead of jumping. Your own dot has a white ring.
- **Threat**: the top 5 of your target's threat list with real values from the server
  (event `TargetThreatListUpdated`). Percent of the player holding aggro; at 90 % your
  value turns red. The threat window shows itself in combat and hides afterwards.
- **Lifesteal** counts as healing, as its own line in the ability breakdown; the part beyond
  full health is overheal (worked out from your health at that moment).
- Pets count for their owner. Damage = health + shield + absorbed (overkill not counted),
  the same as the combat log page on datacube.nexus.
- All windows with position, size, mode and lock are saved per character. Languages: English, German, French – follows the client language, switchable with `/nm lang`.

## Installation

Copy the folder `NexMeter` to `%APPDATA%\NCSOFT\WildStar\Addons\` so that
`...\Addons\NexMeter\toc.xml` exists, or install it from the NexusLauncher.

## Commands

| Command | Effect |
|---|---|
| `/nm` or `/nexmeter` | Show/hide all windows (also in the interface menu) |
| `/nm reset` | Delete all recorded fights |
| `/nm lock` | Lock/unlock all windows (the lock icon only locks its own window) |
| `/nm threat` | Show/hide the threat window (creates one if there is none) |
| `/nm window [mode]` | Add a window (default: damage) |
| `/nm report [n]` | Post the top n (default 5) of window 1 to the group chat |
| `/nm mode damage\|heal\|taken\|threat` | Set the mode of window 1 |
| `/nm view graphic\|list` | Graphic or list view in window 1 |
| `/nm lang [auto\|de\|en\|fr]` | Show or set the language (`auto` = client language, saved per character) |

## Limits

- Threat is only known for your **current target** and only for the **top 5** – the server
  sends no more than that, and only to players targeting the enemy.
- Only you and your group are counted; other players nearby are ignored.
- A fight ends when nobody in the group is in combat and nothing happened for 2 seconds.

## Testing without the game

```
pip install lupa
python3 tools/smoke_test.py . preview.html
```

Plays a short group fight (damage, pet, heals, damage taken, threat list) against a mocked
client API, checks the numbers and the clicks, and writes an HTML preview of the windows.
