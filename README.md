# Limit Remover

A mod for **DataCenter Tycoon** that removes build limits and raises the game's caps.

> **Status: early test version.** Checked in the game (single player): the mod loads, all 27 code patches apply and the
> caps take their new values. Most removed limits have not been tried in play yet. Back up your saves before you try it.

## What it does

| Limit in the game | With the mod | Setting |
|---|---|---|
| "Outside of the build area" | Build anywhere | `build_zone` (on) |
| "Too far away" when building | Reach of up to 500 m | `reach_m` (30 m) |
| "Needs solid ground", "Ground is too steep" | Off | `ground` (on) |
| "Space is blocked" from the build system | Off: things can be placed inside each other | `overlap` (**on**) |
| "It needs a wall behind it" | Wall-hung things and wall shelves stand anywhere | `wall_rules` (**off**) |
| Projects at once, racks per project size ("{0} projects use at most {1} racks"), racks per training run and Project AGI run, contracts, blades, blueprint slots of blades, points and length of a cable, junctions in a row, items per order, machines per bot | Set to 2,147,483,647 (cable length 10,000 km), or multiplied | `caps` (on), `cap_max` (on), `cap_factor` (10, used when `cap_max` is off) |
| Product slots (5 + 1 per level, at most 16), live products per project manager (2-9 by staff level), racks per cloud contract (3-6), spare blades kept (8) | Set to 2,147,483,647, or multiplied | `caps`, `cap_max`, `cap_factor` |
| Product slots at level 1 (5), job candidates per role (2), token storage without drives (200,000), bank credit lines (up to $47M), how many of a supply item you carry (1-6), restock crates (10), racks with a coin (512), bot range (25 m) | Multiplied by `cap_factor`, also with `cap_max` (the game makes or lists this many things) | `caps`, `cap_factor` (10) |
| "{0} unlocks at level {1}" for buildables, project sizes, model generations and staff roles | Everything from level 1 | `unlock_all` (**off**) |

**Hard-coded limits** (code patches, see below):

| Limit in the game | With the mod |
|---|---|
| "Too many racks picked": at most 64 racks for a project or run (the Frontier size alone allows 96) | No cap |
| "That area is too big (at most 60 m a side)" when selling or copying an area | No cap |
| "Too far away from that area": selling or copying an area needs you within half its size + 35 m (`area_reach.json`) | No distance limit |
| "Too much for one blueprint": at most 160 things when recording | No cap |
| "This blueprint can't be read" when pasting more than 160 things or 640 cables (`blueprint_paste.json`) | Up to 2,147,483,647 of each |
| "Too far away from that spot": pasting needs you within the blueprint's radius + 30 m (`blueprint_paste.json`) | No distance limit |
| "The blueprint list is full": at most 200 blueprints | No cap |
| Room for the service kit, the sockets, a free cell behind, room in front of the parcel station | Off |
| "Can't stack here": at most 6 things in one stack (`stacking.json`) | No cap (the ceiling still stops a stack) |
| Selecting an area (blueprint, copy, sell) takes at most 8 levels of a stack, so a taller stack gives "Nothing here can be sold right now" (`stack_select.json`) | Whole stacks: they sell and copy |
| "Keep {0} clear around the {1}", "Too close to another reactor", "Keep the freight dock clear", "Keep the parcel station clear", "Keep {0} clear" (`keep_clear.json`) | Off |
| "Keep the walkway to {0} free", "No walkway to the seat" for workstations (`walkway.json`) | Off: staff may not reach a seat you block |
| "{0} needs a tier {1} rack" (`part_tier.json`) | Any part fits any rack (a rack still only takes the kinds of part it has slots for) |
| "Space is blocked" from the game's own checks (`space_blocked.json`) | Off: things can be placed inside each other |

## Requirements

- DataCenter Tycoon (Steam, Windows)
- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0 or newer
- [DCT ModKit](https://github.com/MajinBarx/DCTModKit) 0.8.4 or newer

## Install

**With the DCT Launcher:** drop the ZIP into the launcher's window.

**By hand:** extract the ZIP into `DataCenter Tycoon\DCTMods`, so that `DCTMods\LimitRemover\mod.json` exists.
Start the game. `ue4ss\UE4SS.log` shows `loaded LimitRemover`.

**Hard-coded limits (optional):** the mod changes them with code patches in memory (never in the game's files). The
ModKit only applies them if you add a line `LimitRemover` to `DCTMods\code_patches.txt`. Without that line, everything
else still works. Each limit is its own patch file in `patches\`: delete a file to keep that limit.

## Settings

Change them in the launcher's settings window, or in `DCTMods\LimitRemover\config.json`, then restart the game.

## Known limits

- Some values are read by the game only when a save loads: load your save again after changing a setting.
- `overlap` and `space_blocked.json` let things clip into each other: turn `overlap` off and delete the file to keep the rule. `wall_rules` can give floating objects, so it is off by default.
- `cap_max` sets values the game was never built for. If something behaves oddly (a counter, a menu, a slow game), turn `cap_max` off: the caps are then multiplied by `cap_factor` instead.
- Code patches can stop matching after a game update. The ModKit then skips them and writes the reason to the log.

## Co-op

Untested. Build rules are checked by the host, so the host needs the mod with the same settings; everybody should use
the same version.

## License

MIT, see [LICENSE](LICENSE).
