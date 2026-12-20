# TargetFrameBuff

[![ClassicAPI](https://img.shields.io/badge/ClassicAPI-Optional-yellow.svg)](https://github.com/brues-code/ClassicAPI)

**Fork version: 1.0.0** · [Fork changelog](CHANGELOG.md)

Shows up to **32 buffs** and **16 debuffs** on the default target frame of a
1.12 client (tested target: Turtle WoW 1.18.1). By default, buffs sit above the frame in
rows of 5-11-11-5, debuffs below it in rows of 4-4-8.

With the optional [ClassicAPI](https://github.com/brues-code/ClassicAPI) client
mod it also adds countdown text, stack counts, debuff-type borders, a gold
border on enemy buffs you can remove, optional cooldown sweeps, and accurate
tooltips that name the caster of a buff or debuff when ClassicAPI can identify them.
Without ClassicAPI it behaves like the original: more icons, no timers.

## Installation

1. Copy the `TargetFrameBuff` folder into `Interface/AddOns`, replacing any older copy.
2. Restart the client (or `/reload`).
3. Optional: install ClassicAPI.

## ClassicAPI

| Version | What you get |
| --- | --- |
| none | Extended icons and stock debuff stack counts and borders |
| 1.17.x | Timers, stack counts and borders. Builds without aura deltas also re-read auras every 0.5 s |
| 1.17.10+ | Event-driven updates with `UNIT_AURA_DELTA` |
| 1.17.11+ | Fixes the reverse sweep briefly showing a bright icon just before an aura ends |
| 1.23.1+ | Instance-ID tooltips and updates for individual aura refreshes and stack changes when the API supplies an ID |

Harmful auras beyond the first 16 use free buff-row slots (only while the debuff limit is 16; the buff limit still applies). ClassicAPI decides
aura order and lists your own auras first.

## Settings

`/tfb` opens the AddOn Options panel (or prints help if the client has none).

| Command | Action | Default |
| --- | --- | --- |
| `/tfb timers [on\|off]` | Countdown text | on |
| `/tfb highlight [on\|off]` | Gold border on removable enemy buffs | on |
| `/tfb sweeps [on\|off]` | Reverse cooldown sweeps | off |
| `/tfb debuffsize 17-27` | Base size for all debuffs, including overflow | 21 px |
| `/tfb bigdebuffs [on\|off]` | Use a separate size for your and your pet's debuffs (ClassicAPI) | off |
| `/tfb owndebuffsize 17-27` | Icon size for your and your pet's debuffs when **Make my debuffs stand out** is on | 21 px |
| `/tfb onlymine [on\|off]` | Show only debuffs from you and your pet (ClassicAPI) | off |
| `/tfb ownbuffsize 17-27` | Size of buffs from you and your pet, independent of debuff sizing (ClassicAPI) | 21 px |
| `/tfb buffsperrow 0-32` | Buff slots per row. 0 restores 5-11-11-5. | 0 |
| `/tfb debuffsperrow 0-16` | Debuff slots per row. 0 restores 4-4-8. | 0 |
| `/tfb spacing -1` or `/tfb spacing 0-12` | Gap in pixels between slots and rows. -1 restores 3 px across and 2 px between rows. | -1 |
| `/tfb size 6-20` | Countdown font size | 9 |
| `/tfb warning 0-30` | Seconds left at which text turns red | 5 |
| `/tfb buffs 0-32` | Most buffs shown | 32 |
| `/tfb debuffs 0-16` | Most debuffs shown. Below 16, extra debuffs are hidden rather than moved into the buff row. | 16 |
| `/tfb test [buffs debuffs]` | Fake auras on your target for checking layout (default 32 and 16; 0-32 each). Run again or `/tfb test off` to stop. | off |
| `/tfb resetpositions` | Restore the default buff and debuff positions | |
| `/tfb reset` | Restore defaults | |

The base and personal debuff sizes both start at 21 px. To draw other
players' debuffs smaller than yours, use `/tfb bigdebuffs on` and
`/tfb debuffsize 17`. Smaller icons keep their 21 px slots. Larger icons
expand their slots and add space between rows.

**Show only my debuffs** excludes unknown casters and applies before the
display limit. Without ClassicAPI, the client cannot identify casters, so
real auras use the base sizes and all casters remain visible. Your settings
are saved on either client.

Hold **Ctrl+Shift+Alt** and **left-drag** any visible aura to move its group.
Buffs and debuffs move independently and keep their saved positions relative
to the target frame. Overflow debuffs move with the buff rows where they appear.
Hold the same keys and **right-click** an aura to reset just its group.

**Test mode** fills the target frame with fake buffs and debuffs so you can check
layout, borders, stack counts and, with ClassicAPI, timers, sweeps and the
red warning. It targets you if you have no target, restarts expiring fake auras
so timers keep running, and turns off on `/reload`. With ClassicAPI, debuffs
past 16 spill into free buff slots. The options panel has a matching button.
On either client, odd-numbered test buffs and debuffs are yours and even
ones belong to another player. Try `/tfb test 8 12` with `/tfb onlymine on`
to see eight buffs and six debuffs at the default display limits.

## Compatibility with ShaguTweaks

The OEVG ShaguTweaks-ClassicAPI fork removed **Debuff Timer** in version 3.8.
The overlap warning still applies to older versions and forks with that option.

| ShaguTweaks option | Effect | What to do |
| --- | --- | --- |
| **Unit Frames > Debuff Timer** | Adds its own timer text, sweep and green stack count to debuffs 1-16. | Disable it if present. TargetFrameBuff prints a warning in chat if it detects it. |
| Cooldown Numbers | No conflict found. It only hooks `CooldownFrame_SetTimer`; our sweeps use `SetCooldown`. | Keep. |
| Dark UI Elements | Adds a dark border to every `TargetFrameBuff*` button. Ours draws above it, so the gold removable-buff border should stay visible. | Not verified in-game. |
| Target Castbar | Positions the castbar from debuff 7 and 11 being shown. With the 4-4-8 layout it can sit over the second and third debuff rows. | Disable it or move the castbar if it overlaps. |
| Move Unit Frames | Buff and debuff buttons are children of `TargetFrame`, so they follow it. | Keep. |

## Notes

- Timings from ClassicAPI are best effort. Unobserved applications and some
  max-stack refreshes have unknown expiration; their timer and sweep stay hidden
  while the icon remains.
- See [VALIDATION.md](VALIDATION.md) for the simulated checks and the in-game
  test checklist.

## Credits

- **LumpN** created the original addon and its expanded stock target aura display. [TargetFrameBuff on CurseForge](https://www.curseforge.com/wow/addons/project-949)
- **brues-code** maintains the client mod that supplies aura timings, dispel information, change events, and instance-ID tooltips. [ClassicAPI](https://github.com/brues-code/ClassicAPI)
- **Shagu and the brues-code pfUI contributors** developed the unit-frame code that served as a reference for batching aura refreshes and using instance IDs for tooltips. [pfUI](https://github.com/brues-code/pfUI)
- **Spith** used two icon sizes to distinguish personal auras in the Cataclysm backport that inspired this option. [CataTargetAuras](https://github.com/Otari98/CataTargetAuras)
