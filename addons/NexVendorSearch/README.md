<img width="1381" height="824" alt="image" src="https://github.com/user-attachments/assets/39b57500-936a-4df4-9b1e-e0ad62c1847d" />

# NexVendorSearch – Vendor search for WildStar

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Adds a search field to the standard vendor window of the WildStar client **build 16042**
(Bezgelor). The stock Vendor addon stays untouched.

![Preview of NexVendorSearch](docs/preview.en.png)

*Preview drawn from the addon's own window layout and colors with made-up entries. In game the client's fonts, sprites and item icons are used.*

## Features

- Search field docked above the vendor window, appears automatically when you talk to a vendor
- Filters the vendor list **in place** while you type: name, item type or category
  (e.g. `potion`, `sword`, `weapon`); several words must all match
- "Usable only": hides items whose requirements you don't meet
- If the vendor list is not recognised, matches appear in a separate list next to the vendor
  window with icon, quality colour, price, stack size, stock, item tooltip and **Buy** button
  (Shift: buy 5 times)
- Esc in the search field or the ✕ button clears the search
- Languages: English, German, French

## Installation

1. Download `NexVendorSearch-<version>.zip` from [Releases](../../releases).
2. Unpack to `%APPDATA%\NCSOFT\WildStar\Addons\` → `...\Addons\NexVendorSearch\toc.xml`.
3. Start the client; tick "Load out of date addons" if needed.

## Commands

| Command | Effect |
|---|---|
| `/nvs list on` / `off` | Always show the separate list / only as fallback |
| `/nvs lang de\|en\|fr\|auto` | Set the language |
| `/nvs debug` | List the vendor windows found (for bug reports) |

## How it works

The field names inside the stock `Vendor.lua` are not documented, so NexVendorSearch finds
things by their properties: the vendor window is the largest visible top-level window of the
Vendor addon; list rows are windows whose data is a vendor offer (table with `idUnique`) or an
item. Non-matching rows are hidden and the list is re-arranged; only rows hidden by
NexVendorSearch are shown again. If no rows are recognised, the separate list opens
automatically as soon as you type.

## Limits

- If the in-place filter does not work, the bar shows
  "Vendor list not recognised" and the separate list takes over.
- Sell/buyback tabs are filtered only if their rows carry an item as data.
- If the vendor groups items under headers, hidden rows may leave gaps inside a group.

## License

[MIT](LICENSE). WildStar is a trademark of NCSOFT. This project is not affiliated with NCSOFT.
