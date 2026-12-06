# Changelog

## 1.1.0 – 2026-12-05
- "List" button removed: the separate list now only opens automatically when the vendor list is not recognised (`/bvs list on` still forces it); wider search field

## 1.0.3 – 2026-12-05
- Fix: clearing the search did not show hidden rows again (window objects compared with ==)

## 1.0.2 – 2026-12-05
- Vendor window: picks the window with the most recognised rows (ignores empty overlays)
- Docking: above, else right or left of the top edge, bottom only as last resort; min. width 700 px
- `/bvs debug` lists candidate windows

## 1.0.1 – 2026-12-05
- Search bar: opaque holo frame, title, attached to the vendor frame, coloured match count, highlighted field while filtering

## 1.0.0 – 2026-12-05
- First version: search field above the vendor window, filters the vendor list in place, optional result list with Buy buttons, "usable only" filter; EN/DE/FR
