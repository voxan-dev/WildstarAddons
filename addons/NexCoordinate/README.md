# NexCoordinate

[Deutsch](docs/README.de.md) · [Français](docs/README.fr.md)

Coordinate crafting (cooking, technologist, architect) in series, for API 16.
Pick a recipe or a known variant, a count and optionally a catalyst, queue it
and press Start at a crafting station. The addon picks the additives itself and
plans again after every additive from where the cursor really landed.

- A "NexCoordinate" button sits in the game's tradeskill and crafting grid windows.
- In the recipe view of the tradeskill window: pick the variant and count, "Add to queue".
- The queue shows hit chance and how often you can craft; "Materials" and "Results" open their own windows.
- `/nco` window, `/nco start`, `/nco stop`, `/nco lang [auto|de|en|fr]`
- "Count only hits" repeats missed attempts until the number of hits is reached.
  Every attempt uses materials, and additives cost money.
- Closing the window stops the run. A started craft stays open; Start picks it up.
- Only variants you already know can be chosen; it does not search for undiscovered ones.

Not yet tested in the game client.

The idea comes from "Virag's Auto Coordinate" (ZaFrost, All Rights Reserved).
NexCoordinate is a new implementation under the MIT license and contains no code,
layout or art from that addon.
