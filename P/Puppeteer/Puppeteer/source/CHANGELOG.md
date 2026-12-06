# Changelog

OEVG's fork of [OldManAlpha/Puppeteer](https://github.com/OldManAlpha/Puppeteer). Newest version first.

## 1.2.3 (2026-12-02)

- **Nampower 5 compatibility.** Fixed a startup error that prevented Puppeteer's frames from loading with Nampower 5.0.
- **Out of Range Arrow fix.** Uses SuperWoW positions when UnitXP has incomplete coordinates, and uses player facing when camera position is unavailable. Based on [LoveSpongez's arrow fix](https://github.com/LoveSpongez/Puppeteer/tree/v1.1.3-arrowfix).

## 1.2.2 (2026-11-22)

- **Aura timer sweeps.** With ClassicAPI, buffs and debuffs start bright and gradually darken as they expire.
- **Aura timers at login.** Puppeteer rechecks active player buffs shortly after entering the world and avoids duplicate countdowns in aura tooltips.
- **Resurrection icon placement.** The icon replaces the health status during a resurrection. Dead units without an incoming resurrection show red **DEAD**.

## 1.2.1 (2026-11-11)

- **Incoming resurrection icon.** A winged halo appears beside the health status when a friendly unit is being resurrected. Supports ClassicAPI, SuperWoW, and HealComm tracking. Icon artwork from [pfUI](https://github.com/brues-code/pfUI).
- **Outline dragging.** Drag a group or use Move All to preview its new position. The frames move to the outline when you release.
- **More accurate spell costs.** With ClassicAPI 1.20.2 or later enabled, the spells tooltip shows the current resource cost and casts remaining for supported spells.
- **Less work during combat and roster changes.** Frames avoid repeated redraws, and supported ClassicAPI aura refreshes update only the icons that changed.
- **More reliable status displays.** Fixed stale range and line-of-sight when a target or raid slot changes, aura timers that lingered on hidden frames, and heal predictions that could stick after a cast timed out.
- **Range arrow.** Fixed recurring Lua errors when position data is incomplete, such as when joining a raid.
- **Experimental features.** Fixed stale enemy slots and cast icons that could fade at the wrong time.

## 1.2 (2026-11-02)

- **Optional ClassicAPI support.** Adds aura timers without SuperWoW, updates aura stacks and cooldowns in place, and improves range, connection, and resurrection updates. Toggle it under **/pt → Options → Mods** and reload.
- **Tooltip Behavior.** Choose **Default**, **Always**, or **Never** for unit tooltips under **/pt → Options → Other**.
- **Raid test frames while solo.** Use **/pt testui** to preview party and raid layouts without joining a group. Thanks to [fey](https://github.com/fey/Puppeteer).
- **Less background work.** Hidden frames skip redraws and catch up when shown.
- Fixed overlapping resurrection indicators disappearing when only one cast timed out. Fixed settings labels overflowing the options window.

## 1.1.3-lowgc

- **New bar styles.** Added Blizzard Modern, Puppeteer Flat, and Puppeteer Flat Borderless, plus optional white health and power numbers.
- **Pet class colors.** Pets can use their owner's class color. Enabled by default.
- **Move groups with hidden titles.** Hold **Shift+Ctrl+Alt** and left-drag a unit frame in an unlocked group.
- **Raid and healer mana totals.** Shown in the raid header, with reporting for raid leaders and officers. Use **/pt testui [count]** to preview a specific group size. Thanks to [skrymsli](https://github.com/skrymsli/Puppeteer).
- **Reduced memory churn in combat** and shortened group title bars.
