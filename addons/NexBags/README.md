# NexBags – flat bag window for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Replacement for the Carbine bag window for the WildStar client **build 16042** (API 16) on the
Bezgelor server: one flat window, the client's own item grid, clearer quality frames, a search
like NexVendorSearch, destroy by key combo and one-click junk selling.

![Preview](docs/preview.en.png)

*Screenshot from the game client.*

> **Not tested in game yet.** Everything below runs in the smoke test against a mocked client.
> Please check first that the quality frames sit exactly on the slots (see *Limits*).

## Features

- **The client's own grid** (`BagWindow`): drag, right-click (use/equip/sell), Shift-click
  (split), tooltips and the "new item" glow work exactly as before. Bag slots below the grid.
- **Clear quality frames**: a frame in the quality color on every item, 1–3 px, default 3 (Options), drawn above the item icons.
- **Search** like NexVendorSearch: name, category or type; several words must all match;
  Esc or × clears. Matches move to the front, everything else is dimmed.
- **Sort** (display only): bag order, name, quality, category, value. Click = next, right-click = previous.
- **Destroy by key combo**: hold **Ctrl+Alt** (or Ctrl+Shift / Alt+Shift / off, see Options)
  and right-click an item. The **Destroy** button opens right under the mouse – click again on
  the same spot to destroy. Dragging an item into the world asks as well, like Carbine.
- **Footer**: free slots (red when 3 or fewer), money, junk count and value (tooltip lists the
  junk), **Salvage**, **Sell junk** – active only while a vendor window is open.
- **Salvage**: the footer button opens a list of everything in your bags that can be salvaged, worst
  quality first, with icon, name in the quality color and count. **One click on a row salvages that item
  at once**, without asking again. If salvaging uses a key, NexBags asks first and shows your key count.
  Bags and boxes that a right-click opens are not listed. Replaces Carbine's "Salvage all" window and
  also opens when another addon asks for it (`RequestSalvageAll`).
- Opens with **B**, from the interface menu, at vendors and at the bank. Window position, size and
  options are saved per character. Languages: English, German, French (follows the client language, switchable in the options).

## Installation

Copy the folder `NexBags` to `%APPDATA%\NCSOFT\WildStar\Addons\` so that
`...\Addons\NexBags\toc.xml` exists, or install it from the NexusLauncher.
NexBags **replaces** the Carbine addon "Inventory" (`<ReplaceAddon Name="Inventory"/>`). To get the
old bags back, disable NexBags in the addon list.

## Commands

| Command | Effect |
|---|---|
| `/nb` or `/nexbags` | Show/hide (same as B) |
| `/nb options` | Open the options |
| `/nb salvage` | Open the salvage list |
| `/nb reset` | Put the window back to its default position |
| `/nb lang [auto\|de\|en\|fr]` | Set the language (without an argument: show the current one) |

The language follows the client (`auto`). To change it, click the **Language** row in the options (click: next, right-click: previous) or use
`/nb lang`. The window is relabelled at once; the name in the interface menu changes after `/reloadui`. Saved per character.

## Limits

- **Real sorting is not possible.** `BagWindow:SwapBagItems` has no implementation in the client
  docs, so sorting only changes the display (like Carbine's own sort option).
- **Destroying always needs a second click.** Lua cannot delete items; only the client's protected
  confirm button (`ActionConfirmButton`, type `DeleteItem`) can, after a real mouse click.
- **The frame layer is calculated.** NexBags sets slot size and slots per row on the grid and
  puts its own frames into the grid window as a child layer, so they are drawn above the icons and scroll with them. The client spreads the slots evenly over the full
  grid width (measured in game), so NexBags uses width ÷ slots per row as the spacing. The same layer
  catches the destroy click, but only while the key combo is held.
- **Salvaging is one click per item**, for the same reason (`ActionConfirmButton`, type `SalvageItem`).
- Replacing "Inventory" also removes Carbine's item preview, which is part of that addon.

## Testing without the game

```
pip install lupa
python3 tools/smoke_test.py . preview.html
```

Loads NexBags against a mocked client API with made-up items, clicks through search, sorting,
frames, options, selling, destroying, salvaging, splitting and language switching (509 checks), and writes an HTML preview.
