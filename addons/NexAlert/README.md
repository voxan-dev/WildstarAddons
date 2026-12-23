# NexAlert – taskbar alert for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Makes the WildStar icon in the Windows taskbar blink when something needs you while you are in
another window: you get attacked, someone whispers you, you get a group invite, your group
finder queue pops or a ready check starts. A bold colored banner in game tells you why.
For the WildStar client **build 16042** (API 16) on the Bezgelor server.

![Preview of NexAlert](docs/preview.en.png)

*Preview drawn from the addon's colors and layout, not a game screenshot.*

> **Not tested in game yet.** The smoke test (`tools/smoke_test.py`, 154 checks) runs the addon
> against a mocked client. Whether and how long the icon blinks is decided by the client and
> Windows (see *How it works*).

## How it works

The client offers one function for this: `Apollo.AlertAppWindow()`. The API docs say it
"flashes the client's icon on the Windows taskbar if the game does not have focus". Windows
then blinks the icon and leaves it highlighted (orange) until you click the game again.
While the game is in front nothing happens, so alarms during normal play do not bother you.
Addons cannot choose the color of the icon; that is Windows' highlight color.

## Alarms

| Alarm | When | Taskbar | Banner |
|---|---|---|---|
| Attacked | you enter combat, or someone else damages you (at most every 20 s) | on | off |
| Whisper | whisper or account whisper from someone else | on | on |
| Group invite | someone invites you to a group | on | on |
| Group finder | queue pops (dungeon, adventure, PvP) or a role check starts | on | on |
| Ready check | your group starts a ready check | on | on |

Every alarm can be switched on or off separately for the taskbar and the banner.
The banner pulses in the alarm's color for 8 seconds; a click closes it.

## Commands

- `/nalert` – options (also Esc → Addons → NexAlert → Configure)
- `/nalert test` – test alarm after 5 seconds: click into another window and watch the taskbar
- `/nalert on` / `/nalert off` – everything on or off
- `/nalert lang [auto|de|en|fr]` – language; without an argument it shows the current one

Settings are saved per account.

## Language

NexAlert speaks English, German and French. By default (`auto`) it follows the client language.
To force a language, click the **Language** button in the options window (cycles auto → Deutsch → English → Français)
or type `/nalert lang fr`. The change takes effect immediately and is saved per account.

## Limits

- Under Linux (Wine/Proton) it depends on the window manager whether the "urgent" hint shows.
- The client and the game's own sounds stay as they are (whisper and queue pop already play a sound).

## License

MIT, see [LICENSE](LICENSE).
