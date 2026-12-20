# Changelog

## 1.0.0 — 2026-12-18

- Add an opt-in ClassicAPI setting that makes your and your pet's debuffs
  stand out, including overflow debuffs. **My debuff size** sets personal
  icons to 17–27 px.
- Set the base debuff size from 17 to 27 px for all other debuffs. It defaults
  to 21 px. Use `/tfb bigdebuffs on` with `/tfb debuffsize 17` to draw other
  players' debuffs smaller than yours.
- Set buffs and debuffs per row independently and adjust icon spacing.
  The defaults keep the original rows and gaps.
- With ClassicAPI, show only debuffs from you and your pet and choose a
  separate size for your buffs. Test mode previews all settings on either client.
- Hold Ctrl+Shift+Alt and left-drag a target aura to move its group. Positions
  are saved relative to the target frame. Ctrl+Shift+Alt+right-click resets
  that group, and `/tfb resetpositions` resets both.
- Name the caster in target debuff tooltips as well as buff tooltips, when
  ClassicAPI can identify them.

## 0.9.8 — 2026-11-22

- Show the caster's name in target buff tooltips when ClassicAPI can identify
  them. Resolve the unit token first, then try the caster GUID.

## 0.9.7 — 2026-11-22

- Combine target aura refresh requests into one update per frame. Apply the fixed
  anchors at load and stop the update script when the display is idle.
- Use ClassicAPI aura instance IDs for tooltips and update only changed timers,
  stacks and sweeps on update-only deltas. Rebuild when auras are added, removed,
  reordered, or missing a usable ID. Keep older ClassicAPI and native fallbacks.
- Limit aura scans to the configured display and available overflow space.
- Set the TOC interface to 11200 and add version metadata.

## 0.9.6 — 2026-10-31

- Add settings for the most buffs (0-32) and debuffs (0-16) shown: `/tfb buffs N`,
  `/tfb debuffs N` and two options-panel sliders. A lowered debuff limit hides the
  extras instead of spilling them into the buff row.
- Tests: 23 scenarios.

## 0.9.5 — 2026-10-31

- Fix the `/tfb` help text: `|` is a chat escape character, so it printed garbled.

## 0.9.4 — 2026-10-31

- Add `/tfb test [buffs debuffs]` and an options-panel button: fake auras on the
  current target for checking layout, timers, stacks, borders and sweeps.
- Tests: 21 scenarios.

## 0.9.3 — 2026-10-31

- Warn once in chat when ShaguTweaks Debuff Timer is drawing on target debuffs.
- Use the client font (`STANDARD_TEXT_FONT`) for timers and stack counts.
- Tidy source comments; add `.gitattributes` (LF) and `.gitignore`.
- Rewrite the README: ClassicAPI version table (1.17.11+ recommended for the
  reverse-sweep fix) and a ShaguTweaks compatibility table.
- Tests: 19 scenarios; no machine-specific paths.

## 0.9.2 — 2026-10-30

- ClassicAPI 1.17.10+: use `UNIT_AURA_DELTA`; no periodic polling. The displayed
  snapshot is rebuilt to keep filtered ordering and tooltip indices aligned.
- Older ClassicAPI keeps the 0.5-second fallback.
- Hide native cooldown numbers on our sweeps; disable the expiration flash and
  clear removed sweeps where supported.
- Spellbook and player-pet changes refresh capability-dependent presentation.

## 0.9.1 — Date unrecorded

- Refresh on target change and target aura events, with a 0.5-second fallback.
- Update only active countdowns every 0.2 s from cached expirations.
- Use `GetAuraSlots` / `UnitAuraBySlot` with reusable buffers; positional
  `UnitAura` fallback for older ClassicAPI.
- Stack counts for buffs and overflow debuffs; debuff-type borders.
- Gold borders on enemy buffs you or your pet can remove.
- Optional reverse cooldown sweeps.
- Saved settings, an AddOn Options panel and `/tfb` commands.
- Guard against an aura vanishing just before its tooltip opens.
