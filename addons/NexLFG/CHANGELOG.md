# Changelog

## 1.3.2 – 2026-12-23
- While you are queued yourself, the game darkens the Content Finder. That layer still blocks clicks
  but is lighter now, so the numbers stay readable; the description behind its message is hidden.

## 1.3.1 – 2026-12-23
- The numbers in the Content Finder did not show: its window is now found by what it reports when it
  opens, not by addon name, which three of the game's scripts share. `/lfg finder` prints the state.

## 1.3.0 – 2026-12-23
- Queue numbers in the game's own Content Finder: a number on each dungeon, adventure and
  expedition somebody waits for, green once all roles are covered; the tooltip shows roles, what
  is needed and the longest wait. `/lfg finder on|off`. The game's files stay unchanged.

## 1.2.1 – 2026-12-23
- "In queue": a player who offers several roles is shown as one player ("1 Healer/DPS") instead of
  once per role, and "Needed" lets each player fill one place only
- Roles no longer run together ("Tank 0Healer 1"), in both tabs

## 1.2.0 – 2026-12-23
- New tab "In queue": how many players wait in the game's own Group Finder, per dungeon,
  adventure or expedition, with roles offered, roles still needed and the longest wait.
  Counts everyone, with or without the addon; numbers only, no names. Needs a server that
  offers the ICComm channel `BezgelorLFG`.
- Test without the game: `tools/smoke_test.py`

## 1.1.1 – 2026-12-06
- Interface menu entry is now called "NexLFG" in every language

## 1.1.0 – 2026-12-05
- Languages: English, German, French (`Locale.lua`, `/lfg lang`)
- Channel join: working call `JoinChannel(name, pw)` tried first

## 1.0.1 – 2026-12-05
- Channel join with several call variants (fix for "name is invalid")

## 1.0.0 – 2026-12-05
- First version
