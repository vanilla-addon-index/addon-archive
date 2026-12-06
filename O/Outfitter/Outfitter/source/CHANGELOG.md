# Outfitter changelog

## 1.6.1 (2026-11-11)

- Fix the QuickSlots Lua error when Bagshui clicks a bag slot through the shared paper-doll button template. QuickSlots now recognizes the character's actual equipment buttons.
- Use ClassicAPI's positional buff accessor when available to avoid per-buff table allocations. Keep the older ClassicAPI accessor and native tooltip fallbacks.
- Use ClassicAPI inventory IDs to recognize occupied equipment slots with temporarily unavailable links or textures. Require stable, readable inventory before resuming swaps after a timeout and skip recording changes from that timeout snapshot.
- Cancel pending inventory, aura, and target checks when leaving the world. Recheck Riding and target outfits on entry.
- Apply target layers in one equipment update and clear stale Boss, Trash, and creature-type layers when the target changes or is cleared.
- Defer outfit equipment changes while the player holds an item or is targeting a spell with the cursor.
- Accept signed item-link suffixes and refresh the unused-item list after outfit edits.
- Reuse item metadata during bag scans, limit tooltip scans to populated lines, and remove unused QuickSlots scripts.

## 1.6.0 (2026-10-30)

- Added optional SuperWoW and ClassicAPI integration for mounted and swimming flags, spell-ID tooltip caching, and target GUIDs. Added `/outfitter mods`.
- Added a Swimming outfit with an underwater breath-timer fallback.
- Added login inventory verification and recovery for the temporary outfit that could strip equipped gear after a client crash.
- Fixed the Sunnyglade Valley outfit and expanded the **Disable in instances** option to cover dungeons and raids.
- Recognized world-boss classification and localized creature types for German and French target outfits.
- Scoped two accidental globals and added the addon title to the TOC.

## Sheed90's upstream OctoWoW fixes (2026-08-25)

- Restored immediate bag invalidation and set the equipment change debounce to 0.5 seconds.
- Included both trinket slots when checking whether an outfit is complete.
- Restored direct bind-on-equip tooltip checks and guarded minimap dragging against missing starting cursor coordinates. [Upstream commit](https://github.com/Sheed90/Outfitter-octo/commit/0ac1d519f3dd919f742246200d2c6c1ba495a34c)

## Earlier upstream outfit features (2024)

- 2024-03-25 — Pepo added Boss and Trash outfits.
- 2024-05-04 — Pepo added the current-outfit display.
- 2024-08-07 — MarcelineVQ added the Critter outfit.
- 2024-10-06 — Pepo added BeastTrash, UndeadTrash, and DemonTrash outfits.

See the [legacy revision history](Documentation/RevisionHistory.txt) for earlier Outfitter releases.
