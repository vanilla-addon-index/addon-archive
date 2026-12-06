# Outfitter

[![ClassicAPI](https://img.shields.io/badge/ClassicAPI-Optional-yellow.svg)](https://github.com/brues-code/ClassicAPI)
[![SuperWoW](https://img.shields.io/badge/SuperWoW-Optional-yellow.svg)](https://github.com/balakethelock/SuperWoW)

Outfitter saves and swaps equipment sets on OctoWoW / TurtleWoW 1.18.1. It targets the WoW 1.12.1 addon API (Interface 11200) and uses optional client features when available.

[Fork changelog](CHANGELOG.md)

## Install and use

1. Put the `Outfitter` folder in `Interface/AddOns/` so `Outfitter.toc` is directly inside it.
2. Open Outfitter from its minimap button or from the character equipment window. Use **New Outfit** to save your gear and the slot checkboxes to choose which slots the outfit manages.
3. Select an outfit from the minimap menu or assign it one of Outfitter's key bindings. Enable **Show Current Outfit** in Options for a movable display with a right-click outfit menu.

Complete outfits set up a base set of gear. Partial and accessory outfits can layer changes on top. Special Occasion outfits can respond to mounting, swimming, zone changes, and targets. The target layers include Boss, Lvl63, Trash, BeastTrash, UndeadTrash, DemonTrash, and Critter. Creature-specific trash outfits and Critter layer over Trash. Enable and configure the target outfits you want to use.

## Optional client features

Type `/outfitter mods` to see which client mods Outfitter detected.

| Feature | Stock 1.12.1 | Optional enhancement |
|---|---|---|
| Riding | Buff tooltip heuristic | SuperWoW or ClassicAPI can read the mounted flag directly. |
| Swimming | Breath timer while submerged | SuperWoW or ClassicAPI can detect swimming at the surface. |
| Buff identification | Tooltip text | SuperWoW or ClassicAPI can cache tooltip results by spell ID. Recent ClassicAPI builds can read aura metadata without a Lua table per buff. |
| Boss and Trash outfits | Target name and level | SuperWoW or ClassicAPI can track individual targets by GUID. |
| Login inventory verification | Equipment links, textures, and item cache | ClassicAPI can identify an occupied slot while its item link and texture are unavailable. |

The diagnostic also reports Nampower and UnitXP SP3 if present.

## Documentation

- [Legacy user manual](Documentation/UsersManual.html)
- [Earlier revision history](Documentation/RevisionHistory.txt)

## Credits

- John Stephen (mundocani) created [Outfitter](https://www.wowinterface.com/downloads/info5467-5.20.1.html).
- Lexie maintained [Outfitter for TurtleWoW](https://github.com/Lexiebean/Outfitter).
- Pepo added the current-outfit display, Boss and Trash outfits, and creature-specific trash outfits. MarcelineVQ added the Critter outfit. Sica contributed pfUI support and profession outfits. [Upstream contributor history](https://github.com/Sheed90/Outfitter-octo/commits/master/)
- Sheed90 adapted Outfitter for OctoWoW, including fixes to bag updates, outfit completeness, bind-on-equip checks, and minimap dragging. [Fixes for OctoWoW](https://github.com/Sheed90/Outfitter-octo/commit/0ac1d519f3dd919f742246200d2c6c1ba495a34c)