# NexSuite

Several tools as **one** addon. WildStar lists every addon folder (every `toc.xml`) as its own
entry in the Addons window, and most addons add their own entry to the interface menu. A suite of
small addons fills both lists. NexSuite bundles its tools as modules of a single addon instead.

[Deutsch](docs/README.de.md) · [Migration plan (German)](docs/MIGRATION.de.md)

## What you get

- **One entry** in Esc → Addons and one button under Esc → Configure.
- **Modules** that you turn on and off in one options window (`/ns`) or with `/ns on|off <module>`.
  A module that is off has no events, timers or windows.
- **One interface menu entry** "NexSuite" with a small menu for its modules and the options.
- **Grouping in the interface menu:** entries of other addons that share a prefix
  (default: `Nex`, `ForgeUI`, `Candy`) become one entry with a small menu. Searching the menu still
  finds every entry, and pinning works as before. Groups can be edited in the options.

Modules in 0.1.0:

| Module | Was | Command |
|---|---|---|
| ItemAdd | NexItemAdd 1.0.0 | `/bia`, `/itemadd` |

## What the client does not allow

The Addons window belongs to the protected addon `ProtectedAddons/Options`. No addon can replace or
change it, and the functions behind it (`GetAddons`, `SetAddonLoadCondition`) are not available to
normal addons. So it stays one entry per `toc.xml`, which is why the modules live in one addon.

If another addon replaces the interface menu (ForgeUI, CandyUI), grouping is not possible; NexSuite
then keeps its single entry and says so in the options.

## Commands

`/ns` options · `/ns list` · `/ns on <module>` · `/ns off <module>` · `/nexsuite` works too.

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
module template.

Not tested in the game yet.
