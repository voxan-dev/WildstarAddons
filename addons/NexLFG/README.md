<img width="493" height="571" alt="image" src="https://github.com/user-attachments/assets/0a1bd6c4-e135-4508-aed9-33ab9cebe218" />


# NexLFG – Group Finder for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Server-wide group finder addon for the WildStar client **build 16042**, made for the
Bezgelor server emulator. Sign up for a dungeon, adventure or raid with
your role(s); every player running the addon sees your entry and can whisper or invite you.

![Queue numbers in the game's Content Finder](docs/preview-finder.png)

*In game: how many players wait for a dungeon, right in the Content Finder, with roles and wait in the tooltip.*

![Preview of NexLFG](docs/preview.en.png)

*Preview drawn from the addon's own window layout and colors with made-up entries. In game the client's fonts, sprites and item icons are used.*

![The In queue tab](docs/preview-queue.en.png)

## Features

- Choose content: dungeons, adventures, raids, "anything" or "other"
- Roles: Tank, Healer, DPS (several allowed), Veteran flag, note (max. 60 characters)
- **In queue** tab: how many players wait in the game's own Group Finder, per content, with the roles
  offered, the roles still needed and the longest wait. Counts everyone, with or without the addon;
  numbers only, no names
- The same numbers in the game's own Content Finder, next to each dungeon; details in the tooltip
- Live list of all entries on the server: name, level, class, roles, content, note, age
- **Whisper** and **Invite** buttons per entry
- Filter "selected content only", manual refresh
- Chat notice when someone signs up for the same content (`/lfg notify on|off`)
- Languages: English, German, French – follows the client language

## Installation

1. Download `NexLFG-<version>.zip` from [Releases](../../releases) (not the "Source code" zip).
2. Unpack it to `%APPDATA%\NCSOFT\WildStar\Addons\` so that the path is
   `...\Addons\NexLFG\toc.xml`.
3. Start the client. If the addon is listed as out of date, tick "Load out of date addons".

## Usage

| Command | Effect |
|---|---|
| `/lfg` or `/nexlfg` | Open/close the window (also in the interface menu) |
| `/lfg off` | Remove your entry |
| `/lfg notify on` / `off` | Chat notices on/off |
| `/lfg finder on` / `off` | Queue numbers in the Content Finder on/off |
| `/lfg lang de\|en\|fr\|auto` | Set the language (saved per account) |

Your entry is repeated every 2 minutes and ends automatically after 1 hour. Entries of other
players disappear 5.5 minutes after their last update (e.g. after logging out).

## How it works

The addon uses the custom chat channel `NexLFG` as transport; lines in that channel are hidden
from the chat window. Each client only sends its **own** entry (protocol `#LFG1#`, language-neutral
codes). New clients send a sync request; signed-up players answer with a random 1–8 s delay.
At most one message every 2 s per player (server limit: 15 chat lines per 5 s).

The entries do not use ICComm because Bezgelor does not relay it server-wide between players.

The **In queue** numbers come from the server over the ICComm channel `BezgelorLFG`, a private line
between this client and the server. The addon asks every 10 seconds while its window or the Content Finder is open, and
never otherwise. A player who queued for several dungeons counts in each row, once in the total.
"1 Healer/DPS" is one player who would play either; "Needed" gives each player one place only.

## Limitations

- The **In queue** tab needs a server that offers the channel; on others it says so.
- Expeditions and battlegrounds show their English name in every language.
- Only players with the addon see entries.
- Anyone can `/join NexLFG` and post into the channel.
- The list exists only in the clients: if nobody signed up is online, it is empty.
- German and French content and class names are best guesses and not yet verified against the
  client. Corrections in `Locale.lua` are welcome.

## Translations / contributing

All texts are in `Locale.lua` (`en`, `de`, `fr`). Issues and pull requests welcome.

## License

[MIT](LICENSE). WildStar is a trademark of NCSOFT. This project is not affiliated with NCSOFT.
