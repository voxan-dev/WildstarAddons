# NexSCT 1.6.2

**English** · [Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Scrolling combat text in the style of MikScrollingBattleText (MSBT), with a WildStar holo look.

![Preview (English)](docs/preview.en.png)

*The image is drawn from the addon's colors and layout with made-up sample values; in game the client's fonts and graphics are used.*

1. Extract the folder NexSCT to `%APPDATA%\NCSOFT\WildStar\Addons\`. The file `toc.xml` must sit directly in the folder NexSCT.
2. Open "Nex …" → "NexSCT" in the interface menu, or type `/nexsct` or `/sct` in chat. After an update, `/reloadui` loads the new version.
3. At the top you pick the area (Incoming, Outgoing, Alerts), below it the page (Area, Text, Crits, General). Drag the colored panels to where you want them.
4. Close the window with X or Escape. WildStar saves the settings for the account. Settings from 1.4 are carried over.

## Areas

- **Incoming:** damage and healing done to you (damage with a minus sign). Self-healing only shows here.
- **Outgoing:** what you and your companions deal.
- **Alerts:** combat on/off, killing blows, low health (below 35 %, again after rising above 50 %), your interrupts.

Every area has its own size, animation, direction, alignment, duration, font and colors.

## Comic font

On the **Text** page, the font choice **Comic** draws numbers, ability names, chips and alerts in a rounded comic style (Bangers). WildStar cannot load own fonts, so every character is an image in the folder `Glyphs`. Names with characters outside the Latin alphabet keep the client font. The font is licensed under the SIL Open Font License (`Glyphs/OFL.txt`).

## Animations

- **Straight:** rises vertically.
- **Arc:** the MSBT classic, the line swings out to the side and comes back. Incoming swings left, outgoing swings right.
- **Sideways:** every line gets its own row and moves horizontally.
- **Angled:** diagonal.
- **Static:** stays in place and fades out, new lines push the old ones along.

## Crits

Crits have their own color, a larger font (Normal, Big, Huge, Mega), a flash and rails on the left and right. The crit style decides where they appear:

- **Pow:** the crit appears fixed in the middle of the area, one size too big, then snaps to its size.
- **Jiggle:** fixed in the middle, the crit shakes until it fades out.
- **Scroll:** moves along with the other lines and shakes briefly.

## Hits

- The big number is the whole hit. Colored chips show the share of shield and absorption. If the shield or absorption swallowed the hit completely, the number takes that color.
- **MULTI** chip for multi-hits and multi-heals. Shield heals in the shield color, new absorption shields as "+800" in the absorption color.
- Deflect and Immune show up in the matching area.

## General

- **Merge hits:** hits of the same ability within 0.4 s (AoE, fast ticks) become one line with the sum and a "×3" chip.
- **Multi-Hits:** switch them off to hide the extra lines of multi-hits and multi-heals.
- **Short numbers:** 12345 becomes 12.3k, 2000000 becomes 2M.
- **Overhealing** as a pale chip "(80)" after the heal.
- **Minimum:** smaller hits are hidden, crits stay visible.
- **Damage types:** damage colored by type (physical steel white, tech teal, magic violet) instead of the area color.
- Every alert (combat, killing blows, low health, deflect/immune, interrupts) can be switched off individually.

NexSCT suppresses the damage and healing numbers of FloatText while the addon is loaded. To restore the default display, disable NexSCT and reload the UI.

## Language

NexSCT comes in English, German and French and follows the client language by default. To switch: use the **Language** row on the **General** page (Auto, Deutsch, English, Français), or type `/sct lang auto|de|en|fr` in chat; `/sct lang` without an argument shows the current language. The change takes effect immediately and is saved with the other account settings.

**Testing without the game:** `python3 tools/smoke_test.py` (needs `pip install lupa`) plays combat log events, all animations, the options window and the language switch against mocked Apollo windows.
