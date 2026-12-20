# Changelog

## 1.7.2 — 2026-12-18

- Show spell failure alerts (RESIST, MISS, IMMUNE, EVADE, REFLECT) centered above the GCD bar instead of on the enemy row. Only the latest failure is shown.
- Center the GCD bar in the Cursive frame.
- Make the DoesItDie predicted-damage shade visible. It used to draw under the health bar fill. It now sits above the fill and below the text, in a stronger purple, with a bright edge where health will end once the DoTs finish.
- Add DoesItDie options to hide the shade, and separately the lethal skull and damage numbers, in raids or in parties.
- Tidy code: remove unused locals and a duplicate Cause Insanity entry, and share one group-visibility check.

## 1.7.1 — 2026-12-17

- Organize settings by category and keep Test Mode below Font on the General page.
- Detect DoesItDie and shade predicted damage on health bars. Show optional damage numbers and lethal skulls with Test Mode previews.
- Add separate opt-in settings to hide ghost icons or skip lethal enemies in Multicurse. Unknown health keeps enemies eligible.
- Fix CC and immunity icons leaking to other enemies in a pack and blinking. Raw aura reads are now copied per enemy, because Nampower reuses one table for every `GetUnitField` aura read.

## 1.7.0 — 2026-12-14

- Keep the active CC icon stable across slot changes and brief gaps in aura data. Update countdown text without reapplying the icon texture.

- Share health updates across rows, refresh metadata on target and raid events and skip unchanged widget writes.
- Reuse per-row aura ordering, anchor ghost icons once and wake quiet rows on aura updates. Stop idle flash, GCD and shield glow work.
- Add `/cvperf` for on-demand CPU, memory and aura activity comparisons.

- Show the latest tracked spell failure on the affected enemy for 1.5 seconds by default. Add label, flash, sound and duration settings plus Test Mode samples.
- Track projectiles by spell and enemy, preserve existing timers on failed refreshes and use the actual missed target for resist sounds.
- Process ClassicAPI aura instance changes when available. Fall back to full scans on missing data. Use caster GUIDs to distinguish personal effects when available.
- Hide ghost suggestions during CC and immunity and add an optional early refresh reminder.

- Restore Shadow Vulnerability icon matching for alternate spell IDs and the indexed target lookup when the slot scan misses the proc.

- Cache harmful auras per GUID, batch repeated aura events and periodically recheck visible units.
- Use caster information for personal DoT suggestions and keep Shadow Vulnerability timing with the enemy when rows move. Use the client expiration when available and a nine-second estimate otherwise.
- Reuse sorting buffers and avoid rewriting unchanged DoT countdowns.
- Add `/cvauras` for target aura diagnostics and session counters.

## 1.6.2 — 2026-12-13

- Add CC and immunity icons, a gold pulse when your Banish expires, and Test Mode previews.
- Show remaining seconds on timed CC icons and move Start/Stop Test Mode directly below Font.
- Shorten the options title to Cursive followed by its version.

- Discover untargeted, attackable NPCs through Nampower's UNIT_FLAGS_GUID when the client reports them in combat. The event reports the unit's combat state without identifying its opponent.
- Keep existing row filters, target priorities and discovery events. Older builds that lack the event use the existing discovery paths.
- Covered by mocked Lua 5.0 tests. Event timing on OctoWoW still needs an in-game check.

## 1.6.1 — 2026-12-04

- Fix startup on newer Nampower builds that removed the spell event CVars. Older builds still enable the legacy spell event toggles when present. Cursive uses dedicated GUID events without forcing raw GUID unit events globally.
- Add Aura Horizontal Offset to adjust the distance between the health/name bar and the aura group, retaining the existing elite-dragon clearance by default. Positive values move auras farther away in normal and inverted layouts.
- Add Aura Icon Spacing for the gap between curse/DoT icons, missing-effect icons and Shadow Vulnerability. Existing profiles retain their two-pixel icon spacing.
- Account for both sliders in row and column widths.
- Test Mode now orders marked rows skull, cross, square, moon, triangle, diamond, circle, star, followed by unmarked rows.
- Add mocked geometry and marker-order checks; in-game testing of these additions remains pending.

## 1.6 — 2026-11-03

First OEVG release, based on Wayoff333/Cursive 1.5.

### Tracking
- Add optional ClassicAPI harmful-slot reconciliation for confirmed player effects, refreshes and removals, retaining Nampower casting/GUID tracking.
- Use ClassicAPI harmful aura indices for target ghost icons and Shadow Vulnerability when available.
- Preserve pending casts while discovering confirmed auras; do not erase optimistic casts before their first confirmation.

### Appearance
- Add a Classic WoW settings style with a centered title plaque, ShaguTweaks dark/gold tinting, and an opacity slider with an opaque 100% background.
- Keep the original menu's neutral border when Classic style is off.
- Bundle a Modern Blizzard health-bar texture.
- Add independent tooltip-border options for health bars and aura icons, matching the active ShaguTweaks palette.
- Add a trimmed elite dragon above the bar's upper-right corner for elites, rare elites and world bosses; desaturate rare elites and leave normal mobs/ordinary rares unmarked.
- Add space before aura icons when the dragon option is enabled in the normal layout.
- Add session-only Test Mode using the real row geometry, sample health, raid markers, timers and GCD.
- Reduce the row-rebuild debounce from three seconds to 0.1 seconds, snap sliders to configured steps, and reflect selected text sizes in the preview.
- Fix health-border anchors that referenced a nonexistent healthBar.bar, and clear retired icons from the flash registry.

### Maintenance and validation
- Add Lua 5.0 mocked tests for ClassicAPI reconciliation, menu styling/opacity, elite classification and test-mode layout.
- Add LF checkout attributes and ignore compiled Lua files.
- OEVG tested the appearance changes in game. Broader ClassicAPI combat validation and in-game CPU/memory measurements remain outstanding.

## 1.5 — upstream

Fonts and settings preview. Earlier releases and command behavior are documented in the [upstream repository](https://github.com/Wayoff333/Cursive).
