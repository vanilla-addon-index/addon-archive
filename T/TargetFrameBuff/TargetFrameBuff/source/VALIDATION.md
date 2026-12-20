# TargetFrameBuff v1.0.0 validation

48 simulated regression scenarios passed under Lua 5.1 (lupa) with the mock
client in `tests/`, and the XML parsed. The addon targets Lua 5.0 and has not
been run under it.

- A stock refresh and repeated update-only deltas in the same frame produced
  one instance lookup, zero slot scans and zero anchor writes.
- Instance tooltips used the correct ID for an overflow debuff. Tests covered
  aura removal before hover, target switches, and the filtered-index fallback.
- Buff tooltips resolved names from unit tokens and GUIDs, updated when the
  caster changed, and omitted the line for unknown casters and preview auras.
- Full snapshots remained available for structural changes, changes that affect
  sort order, and auras without instance IDs. Older ClassicAPI builds still
  poll at 0.5-second intervals while a target is visible.
- Tests covered sweep and timer start and stop, the idle update script,
  zero display limits, and the native client fallback.
- Debuff sizing tests covered the settings panel, player and pet ownership,
  icon and sweep alignment, overflow, slot reuse, and the native fallback.
- The personal debuff size slider and slash command were tested at both
  limits, with the emphasis toggle off, and after cancel and reset. At
  27 px the icon, hover target, border, sweep and row spacing were checked.
- Layout tests covered icons per row and spacing for both groups, the 0 and
  -1 defaults, the base debuff size, own buff size, show-only-my-debuffs before
  the display limit, the native fallback, and recovery from invalid settings.
- Debuff tooltips named the caster for a party member and for the player, and
  omitted the line for overflow debuffs with no known caster and test auras.
- Dragging tests covered both groups, modifier gating, scaled cursor movement,
  saved offsets, right-click reset, overflow, and a target switch during a drag.

In-game testing is pending. On OctoWoW with ClassicAPI 1.24.4, check recasts,
stack changes, buff caster names, target clearing while hovering, and sweeps
with `countdownForCooldowns` enabled. Try `/tfb bigdebuffs on` followed by
`/tfb test 0 18` to check both sizes, including overflow and any extra borders
from ShaguTweaks Dark UI Elements. Compare addon CPU during similar raid combat
with `/console scriptProfile 1` and `/reload`.

With a target selected, hold Ctrl+Shift+Alt and left-drag a buff, then a
debuff. Reload to verify both saved positions, then right-click each group
with the same modifiers to reset it.
