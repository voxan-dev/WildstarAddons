# NexSuite

Several tools as **one** addon. WildStar lists every addon folder (every `toc.xml`) as its own
entry in the Addons window, and most addons add their own entry to the interface menu. A suite of
small addons fills both lists. NexSuite bundles its tools as modules of a single addon instead.

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md) · [Migration plan (German)](docs/MIGRATION.de.md)

![Preview of the NexSuite options window (English)](docs/preview.en.png)

*Preview drawn from the addon's own window layout and colours (not a screenshot); the options window with the module list and the language button; version 0.2.0, which still had the module Group dots.*

## What you get

- **One entry** in Esc → Addons and one button under Esc → Configure.
- **Modules** that you turn on and off in one options window (`/ns`) or with `/ns on|off <module>`.
  A module that is off has no events, timers or windows.
- **One interface menu entry** "NexSuite" with a small menu for its modules and the options.
- **Grouping in the interface menu:** entries of other addons that share a prefix
  (default: `Nex`, `ForgeUI`, `Candy`) become one entry with a small menu. Searching the menu still
  finds every entry, and pinning works as before. Groups can be edited in the options.

Modules in 0.3.0:

| Module | Was | Command |
|---|---|---|
| ItemAdd | NexItemAdd 1.0.0 | `/bia`, `/itemadd` |

The minimap dots (module GroupDots in 0.2.0) are a standalone addon again: [NexDots](../NexDots/README.md).
NexDots takes your old settings over from NexSuite.

## Language

NexSuite and all its modules (currently ItemAdd) come in English, German and French. By default
they follow the game client's language. There is **one** language setting for the whole suite:

- the **Language** button in the options window (`/ns`) cycles Auto → Deutsch → English → Français, or
- `/ns lang auto|de|en|fr` in chat; `/ns lang` without an argument shows the current language.

The change takes effect immediately (windows are relabeled, no `/reloadui` needed) and is saved
with the account settings.

## What the client does not allow

The Addons window belongs to the protected addon `ProtectedAddons/Options`. No addon can replace or
change it, and the functions behind it (`GetAddons`, `SetAddonLoadCondition`) are not available to
normal addons. So it stays one entry per `toc.xml`, which is why the modules live in one addon.

If another addon replaces the interface menu (ForgeUI, CandyUI), grouping is not possible; NexSuite
then keeps its single entry and says so in the options.

## Commands

`/ns` options · `/ns list` · `/ns on <module>` · `/ns off <module>` · `/ns lang [auto|de|en|fr]` · `/nexsuite` works too.

## Writing a module

Copy `docs/ModuleTemplate.lua` to `Modules/`, add it to `toc.xml` after `Options.lua`.
`Modules/ItemAdd.lua` is a real port of a standalone addon; its header lists every change.

## Smoke test without the game

```
pip install lupa
python3 tools/smoke_test.py
```

Runs the addon in Lua 5.1 against a mocked client API and a stand-in for the interface menu:
grouping, popup, search, modules on/off, saving and loading, options window, an old standalone addon
still installed, the bridge that takes over its settings, a late-loading interface menu and the
module template, plus the language scenario (key equality of the English, German and French
texts, language detection, `/ns lang`, the options button, modules and the bridge).

Not tested in the game yet.
