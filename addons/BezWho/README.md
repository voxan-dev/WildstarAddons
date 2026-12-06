<img width="740" height="539" alt="image" src="https://github.com/user-attachments/assets/73daddd2-6d83-4f9a-bd41-ce235e8a7115" />


# BezWho – Who's online for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Filterable list of online players for the WildStar client **build 16042** on the Bezgelor
server emulator. Shows level, class, guild, status and current location.

## Features

- **Scan server**: queries all online players with several `/who` searches
- **My zone**: `/who` for your current zone · **Enter in the name field**: search the server for a name
- Filters: name, level range, class (several), guild name, "without known guild"
- Columns: name, level, class, guild, status (online/away/busy), location – click a header to sort
- **Whisper** and **Invite** per player
- Languages: English, German, French (`/bwho lang de|en|fr|auto`)

## Installation

1. Download `BezWho-<version>.zip` from [Releases](../../releases).
2. Unpack to `%APPDATA%\NCSOFT\WildStar\Addons\` → `...\Addons\BezWho\toc.xml`.
3. Start the client; tick "Load out of date addons" if needed.

## Usage

| Command | Effect |
|---|---|
| `/bwho` or `/bezwho` | Open/close the window (also in the interface menu) |
| `/bwho scan` | Open the window and scan the server |
| `/bwho lang de\|en\|fr\|auto` | Set the language |

## Where the data comes from

`/who` only returns name, level, class, race, path and zone – **no guild and no status**.
BezWho fills these columns from other sources:

| Column | Source |
|---|---|
| Level, class, location | `/who` (all online players) |
| Guild | players with BezWho (channel `BezWho`), your guild roster, players nearby |
| Status | players with BezWho, chat messages you received |

Players running BezWho are shown with a blue name. Without one of these sources guild and
status show "–" / "Online".

## Limits

- Bezgelor allows 10 `/who` per 60 s and returns at most 50 players per search. A scan uses
  6 searches (`/who a`, `e`, `i`, `o`, `u`, `y`); BezWho waits automatically when the limit is hit.
- The scan assumes that `/who <text>` searches names containing the text. Not yet verified in
  the client: if a scan only finds your zone, the client parses the text differently.
- Location = zone from `/who`, no subzone.
- German and French class names are best guesses (`Locale.lua`).

## License

[MIT](LICENSE). WildStar is a trademark of NCSOFT. This project is not affiliated with NCSOFT.
