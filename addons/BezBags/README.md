# BezBags – flat bag window for WildStar

**English** · [Deutsch](docs/README.de.md)

Replacement for the Carbine bag window for the WildStar client **build 16042** (API 16) on the
Bezgelor server: one flat window, the client's own item grid, clearer quality frames, a search
like BezVendorSearch, destroy by key combo and one-click junk selling.

![Preview](docs/preview.png)

*Preview drawn by the smoke test (`tools/smoke_test.py`) from the addon's own window layout with
made-up items: normal, searching for "junk", and Ctrl+Alt+right-click on an item at a vendor.
In game the item icons and client fonts are used.*

> **Not tested in game yet.** Everything below runs in the smoke test against a mocked client.
> Please check first that the quality frames sit exactly on the slots (see *Limits*).

## Features

- **The client's own grid** (`BagWindow`): drag, right-click (use/equip/sell), Shift-click
  (split), tooltips and the "new item" glow work exactly as before. Bag slots below the grid.
- **Clear quality frames**: a frame in the quality color on every item, 1–3 px, default 3 (Options), drawn above the item icons.
- **Search** like BezVendorSearch: name, category or type; several words must all match;
  Esc or × clears. Matches move to the front, everything else is dimmed.
- **Sort** (display only): bag order, name, quality, category, value. Click = next, right-click = previous.
- **Destroy by key combo**: hold **Ctrl+Alt** (or Ctrl+Shift / Alt+Shift / off, see Options)
  and right-click an item. The **Destroy** button opens right under the mouse – click again on
  the same spot to destroy. Dragging an item into the world asks as well, like Carbine.
- **Footer**: free slots (red when 3 or fewer), money, junk count and value (tooltip lists the
  junk), **Sell junk** – active only while a vendor window is open.
- Opens with **B**, from the interface menu, at vendors and at the bank. Window position, size and
  options are saved per character. Languages: English, German.

## Installation

Copy the folder `BezBags` to `%APPDATA%\NCSOFT\WildStar\Addons\` so that
`...\Addons\BezBags\toc.xml` exists, or install it from the NexusLauncher.
BezBags **replaces** the Carbine addon "Inventory" (`<ReplaceAddon Name="Inventory"/>`). To get the
old bags back, disable BezBags in the addon list.

## Commands

| Command | Effect |
|---|---|
| `/bb` or `/bezbags` | Show/hide (same as B) |
| `/bb options` | Open the options |
| `/bb reset` | Put the window back to its default position |

## Limits

- **Real sorting is not possible.** `BagWindow:SwapBagItems` has no implementation in the client
  docs, so sorting only changes the display (like Carbine's own sort option).
- **Destroying always needs a second click.** Lua cannot delete items; only the client's protected
  confirm button (`ActionConfirmButton`, type `DeleteItem`) can, after a real mouse click.
- **The frame layer is calculated.** BezBags sets slot size and slots per row on the grid and
  puts its own frames into the grid window as a child layer, so they are drawn above the icons and scroll with them. The client spreads the slots evenly over the full
  grid width (measured in game), so BezBags uses width ÷ slots per row as the spacing. The same layer
  catches the destroy click, but only while the key combo is held.
- Replacing "Inventory" also removes Carbine's "Salvage all" window and item preview, which are
  part of that addon.

## Testing without the game

```
pip install lupa
python3 tools/smoke_test.py . preview.html
```

Loads BezBags against a mocked client API with made-up items, clicks through search, sorting,
frames, options, selling, destroying and splitting (70 checks), and writes an HTML preview.
