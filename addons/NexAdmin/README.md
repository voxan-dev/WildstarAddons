# NexAdmin – GM toolbox for WildStar on Bezgelor

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

One window for the commands a GM types all day on the Bezgelor server (client **build 16042**,
API 16): god mode, damage to your target in four steps, quick buttons, saved teleport targets,
saved positions (locs) to copy and paste, and items by ID or pasted Datacube commands.

![Preview of NexAdmin](docs/preview.en.png)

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
| **Items** | Item ID + amount + **Get!** (shows the item's name and icon while you type), or paste Datacube commands, **Read**, then get one or all (NexItemAdd built in) | `/c item add <id> [amount]` |
| **Commands** | Paste any list of commands, one per line (`#` comments a line out); **Read**, then click through them one at a time with **Next ▶**; **Back** steps to the previous one again (for a retry), **Skip** moves on without sending, **Clear** empties it. Shows how many are done, the next command and the one after it | whatever each line says |

Teleports, locs, the loc format, the command route and the language are saved per account.

## Minibar

So the big window does not have to stay open: click **Minibar** in the window header or type
`/nza bar`. A slim bar with **Menu** (big window), **GOD**, **1 % / 10 % / 40 % / 100 %**,
**Revive**, **Interrupt**, **Loot!** (kill target with loot), **+ Loc** and **▶** (next line of the
command list, with a done/total counter). Drag it by **NEX**; position and visibility are saved per
account. The answer to a click shows below the bar for a few seconds.

## Commands

- `/nexadmin` or `/nza` – open or close the window (also in the interface menu)
- `/nza bar` – show or hide the minibar
- `/nza loc` – save a loc without opening the window
- `/nza god` – toggle god mode
- `/nza bang` – switch the command route (see below)
- `/nza lang [auto|de|en|fr]` – set the language (without an argument: show the current one)

## Language

The window comes in **German, English and French**. By default (`auto`) it follows the language
of the game client (console variable `locale.languageId`: 1 English, 2 German, 3 French; any other
language falls back to English). To override it, click the **Language** button in the window header
(cycles auto → de → en → fr) or type `/nza lang de`, `/nza lang en`, `/nza lang fr` or
`/nza lang auto`. The window is relabelled at once; the choice is saved per account (saves from
older versions simply stay on `auto`). Only labels and explanations are translated: the GM commands
themselves (`/c death revive`, …), the instance names and the Datacube item names stay as they are.

## Command route

Like NexItemAdd, commands go out with `ChatSystemLib.Command("/c …")`, as if typed in chat. If that
does not reach the server on your client, the **Route** button at the bottom (or `/nza bang`)
switches to `!…` in the say channel, which Bezgelor also accepts.

God mode is shown as on after you switch it on here; the server ends it when you log out, so the
button can be wrong after a relog. **Status** asks the server.

## Smoke test without the game

```
pip install lupa
python3 tools/smoke_test.py
```

Loads the addon against a mocked client, clicks through all six pages and checks every command it
sends, the loc formats, the clipboard text, saving/restoring and that each XML event has a handler.
It also covers the languages: client detection, identical keys and placeholders in en/de/fr, the
`/nza lang` command and building the window in every language.

## Licence

[MIT](LICENSE) © voxan-dev
