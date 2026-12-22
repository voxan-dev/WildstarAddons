# AdminHelper – GM toolbox for WildStar on Bezgelor

**English** · [Deutsch](docs/README.de.md)

One window for the commands a GM types all day on the Bezgelor server (client **build 16042**,
API 16): god mode, damage to your target in four steps, quick buttons, saved teleport targets,
saved positions (locs) to copy and paste, items by ID or pasted Datacube commands, and teleports
to the main capitals/areas plus every expedition, dungeon, adventure and raid.

The interface follows your client's language: German, English or French.

![Preview](docs/preview.png)

*Preview drawn from the addon's own window layout with made-up entries. In game the client's
fonts, sprites and item icons are used.*

> **Not tested in game yet.** Everything below runs in the smoke test against a mocked client.

The server checks every command against your account's permissions; without GM rights the server
refuses them and nothing happens.

## Pages

| Page | What it does | Server command |
|---|---|---|
| **Control** | God mode on/off and its status | `/c death god on\|off`, `/c death status` |
| | Your target loses 1 %, 10 %, 40 % or 100 % of its maximum health (dealt by you: health phases and kill credit work) | `/c script damage <percent>` |
| | Quick buttons: revive, interrupt target, kill target with loot, where am I, level 50, +1 platinum, dismount, leave instance, death rules | `death revive`, `script interrupt`, `loot pinata kill`, `script where`, `character level 50`, `currency character add credits 1000000`, `mount dismount`, `instance leave`, `death status` |
| | Any other command (without `/c`, Enter sends it) | – |
| **Teleports** | Save where you stand (name optional), or paste a line (`/c teleport coordinates x y z [world]`, the `Teleport here:` line of `/c script where`, or plain numbers). Rename in place, move up, delete, **Go!** jumps there | `/c teleport coordinates x y z [world]` |
| **Locs** | Save your position; four formats (`x y z`, `x, y, z`, `{x, y, z}`, `/c tp` line); **Copy** puts a line on the clipboard, **Copy all** every line; **→ TP** turns a loc into a teleport target. Keeps the last 50 | – |
| **Items** | Item ID + amount + **Get!** (shows the item's name and icon while you type), or paste Datacube commands, **Read**, then get one or all (BezItemAdd built in) | `/c item add <id> [amount]` |
| **Areas** | Jump to a named Transmat terminal (any capital or area hub), with quick buttons for Thayd/Illium/Gallow/Skywatch; list every terminal in your current world; enter any of the 25 expeditions, dungeons, adventures and raids at its proper entrance, normal or veteran | `/c teleport transmat <name>`, `/c instance enter <worldId> [veteran]` |

Teleports, locs, the loc format and the command route are saved per account.

## Commands

- `/adminhelper` or `/ah` – open or close the window (also in the interface menu)
- `/ah loc` – save a loc without opening the window
- `/ah god` – toggle god mode
- `/ah bang` – switch the command route (see below)

## Command route

Like BezItemAdd, commands go out with `ChatSystemLib.Command("/c …")`, as if typed in chat. If that
does not reach the server on your client, the **Route** button at the bottom (or `/ah bang`)
switches to `!…` in the say channel, which Bezgelor also accepts.

God mode is shown as on after you switch it on here; the server ends it when you log out, so the
button can be wrong after a relog. **Status** asks the server.

## Smoke test without the game

```
pip install lupa
python3 tools/smoke_test.py
```

Loads the addon against a mocked client, clicks through all five pages and checks every command it
sends, the loc formats, the clipboard text, saving/restoring and that each XML event has a handler.

## Licence

[MIT](LICENSE) © voxan-dev
