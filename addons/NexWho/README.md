<img width="740" height="539" alt="image" src="https://github.com/user-attachments/assets/73daddd2-6d83-4f9a-bd41-ce235e8a7115" />


# NexWho – Who's online for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Filterable list of online players for the WildStar client **build 16042** on the Bezgelor
server emulator. Shows level, class, guild, status and current location.

![Preview of NexWho](docs/preview.en.png)

*Preview drawn from the addon's own window layout and colors with made-up entries. In game the client's fonts, sprites and item icons are used.*

## Features

- **Scan server**: queries all online players with several `/who` searches
- **My zone**: `/who` for your current zone · **Enter in the name field**: search the server for a name
- Filters: name, level range, class (several), guild name, "without known guild"
- Columns: name, level, class, guild, status (online/away/busy), location – click a header to sort
- **Whisper** and **Invite** per player
- Languages: English, German, French (`/nwho lang de|en|fr|auto`)

## Installation

1. Download `NexWho-<version>.zip` from [Releases](../../releases).
2. Unpack to `%APPDATA%\NCSOFT\WildStar\Addons\` → `...\Addons\NexWho\toc.xml`.
3. Start the client; tick "Load out of date addons" if needed.

## Usage

| Command | Effect |
|---|---|
| `/nwho` or `/nexwho` | Open/close the window (also in the interface menu) |
| `/nwho scan` | Open the window and scan the server |
| `/nwho lang de\|en\|fr\|auto` | Set the language |

## Where the data comes from

`/who` only returns name, level, class, race, path and zone – **no guild and no status**.
NexWho fills these columns from other sources:

| Column | Source |
|---|---|
| Level, class, location | `/who` (all online players) |
| Guild | players with NexWho (channel `NexWho`), your guild roster, players nearby |
| Status | players with NexWho, chat messages you received |

Players running NexWho are shown with a blue name. Without one of these sources guild and
status show "–" / "Online".

## Limits

- Bezgelor allows 10 `/who` per 60 s and returns at most 50 players per search. A scan uses
  6 searches (`/who a`, `e`, `i`, `o`, `u`, `y`); NexWho waits automatically when the limit is hit.
- The scan assumes that `/who <text>` searches names containing the text. Not yet verified in
  the client: if a scan only finds your zone, the client parses the text differently.
- Location = zone from `/who`, no subzone.
- German and French class names are best guesses (`Locale.lua`).

## License

[MIT](LICENSE). WildStar is a trademark of NCSOFT. This project is not affiliated with NCSOFT.
