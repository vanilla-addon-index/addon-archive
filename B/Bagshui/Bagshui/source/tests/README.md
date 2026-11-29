# Bagshui checks

## Native swap test build (1.6.14)

Enable **Use Server-Native Bag Swapping (Test)** in inventory Settings > General >
Behaviors. It is off by default. Test:

- Populated normal/specialty bags, equal/larger replacements outside the old bag.
  Contents should not visibly move; only the equipped bag changes.
- Smaller replacement with sufficient capacity, then insufficient capacity;
  incompatible specialty contents. Rejection must not trigger evacuation/refill.
- Replacement inside the old bag, with one free general slot elsewhere: only
  the replacement moves before equipping. With no suitable free slot, stop.
- Bank bag swaps, bank closure mid-swap, rapid repeated clicks, binding prompts.
- Check all item counts, bag capacity, categories, Catalog totals and gray locks.
- Disable the setting and verify the old swap method still works.

Identical item links cannot prove a swap happened, so this test mode refuses
swapping identical bags. Use the old method for that case. On any timeout, inspect
inventory before retrying; a server operation may still finish afterward.

From the repository root, run:

```
lua5.0 tests/test_shared_writes.lua
lua5.0 tests/test_update_pipeline.lua
lua5.0 tests/test_catalog_notifications.lua
lua5.0 tests/test_move_queue.lua
lua5.0 tests/test_bank_clicks.lua
lua5.0 tests/test_tracked_bar.lua
lua5.0 tests/test_item_info_retry.lua
lua5.0 tests/test_tooltip_fragments.lua
```

The update-pipeline test runs the actual open/close, update, dry-run, category,
and sort-cache code with simulated UI and inventory input. The notification test
runs the actual inventory cache producer and Catalog event consumer with native
slot APIs mocked. These are behavior checks, not in-game performance benchmarks.

The test loads the actual Catalog component with simulated time, frames, callbacks,
and file APIs. It covers delayed writes after idle, changes during serialization,
write failure/retry, forced logout during a write, unchanged data, and missing Nampower.
It does not test the game client's UI or native file functions.

## 1.6.11 in-game checklist

- Track a charged item such as Wizard Oil: one item should show 1 regardless of charges.
  Check multiple charged items, ordinary stacks, and an item absent from the bags.
- Open bags, wait without hovering the hearthstone, then hover it. Toggle Alt while
  stationary; leave and re-enter several times. Use it and check cooldown updates.
- With Nampower, allow an initial share to finish, change inventory or money within
  60 seconds, then stay idle for over a minute. Reload another account's client and
  verify the final change appears in Catalog.
- Make changes during sharing and log out soon afterward; verify the final snapshot
  from the other account. Check ordinary bag behavior with Nampower disabled.

Version 1.6.11 was confirmed working in game by OEVG on 2026-11-10.

## 1.6.13 in-game checklist

The initial scan/render build was confirmed working by OEVG. Additional cleanup
under the same version needs these checks:

- Track/untrack items, resize and rotate the bar, hide/show it, and remove all
  entries then add one again. Verify zero counts, charged items and icon reuse.
- Loot/use tracked items with bags closed and while viewing an offline character.
  Counts should continue reflecting the logged-in character's carried inventory.
- On first login/bank open, verify initially unavailable item data recovers without
  another inventory action. Repeat with an unfamiliar item if naturally encountered.
  Real server cache misses cannot reliably be forced by an addon test.
- Check tooltip-based category rules, charges, openable/locked indicators and
  usable-item tinting, including pfQuest tooltip additions when enabled.
- Recheck Restack, bag swaps and rapid bank transfers.

The three new tests exercise the real components with simulated frames, slot APIs
and data-ready notifications. They do not measure in-game CPU or garbage rates.

- Loot/use items and change stack counts in different bags. Check counts, charges,
  stock badges, tooltips, Catalog totals, and Restack availability.
- Change counts enough to change the proposed sort order: positions should remain
  stable while open, Resort should light up, and clicking it should apply the order.
- Empty/fill slots with empty-slot stacking on; replace one item with another;
  hide bags/items, search, change layout, and enter/exit Edit Mode.
- Swap ordinary/specialty bags, including different sizes and bank-assisted swaps.
  Recheck rapid bank right-clicks and bank closure while moving items.
- Close bags, change items, reopen; view an offline character and switch back.
- Compare the same 30-second looting/stack-use scenario against the confirmed
  1.6.12 ZIP using ClassicAPI addon CPU/memory profiling. Mocked tests establish
  fewer native slot reads and skipped geometry work, not measured game speedups.

The selective-scan checks extend `test_catalog_notifications.lua`; event and
content-render checks extend `test_update_pipeline.lua`. Run all five tests.

## 1.6.12 in-game checklist

2026-11-11 bank-click guard: run `lua5.0 tests/test_bank_clicks.lua`. This executes
the actual default right-click handler with mocked native slots, testing bursts,
delayed source updates, destination locks, stale identities, both directions,
full-bank/rejected requests, active movement, and normal non-bank clicks.

In game, test rapid right-click deposits and withdrawals after relogging to clear
any existing lock. Extra clicks during a transfer are deliberately ignored;
click remaining items again once it settles. Test a full bank (an unchanged
request can pause transfers for three seconds), ordinary item use away from the
bank, and normal swaps/Restack. This guard cannot clear an existing native lock.

The original 1.6.12 build was confirmed working by OEVG. The subsequent move-queue
hardening keeps that version and needs these additional in-game checks:

- Restack multiple partial stacks, including several moves involving the same stack.
- Swap ordinary and specialty bags, including a replacement stored inside the old
  bag, a smaller replacement, and swaps using temporary bank space.
- Close the bank during movement; check that the queue stops and the UI refreshes.
- On a failed or timed-out swap, inspect temporary slots manually. The addon should
  warn and stop, without blindly retrying or automatically refilling uncertain items.
- Check normal bag swaps with ClassicAPI disabled to exercise the cursor fallback.

Run `lua5.0 tests/test_move_queue.lua` for simulated native movement regression
checks. It covers batching, dependent moves, partial server updates, locks,
timeouts, rejected calls, changed slots/bags, bank closure, and equip confirmation.

- With automatic resort enabled, open/close bags and bank repeatedly within a
  minute. Items should sort on open, with the same categories and layout as before.
- Change stack counts or move items, then reopen: changed items and sort order
  should update. Leave the window closed for over a minute and reopen as well.
- Click Resort, change a category/layout setting, and switch between the current
  character and an offline character. Verify categories and positions refresh.
- Disable automatic resort: ordinary updates should keep positions stable; the
  Resort button should still apply the new layout.
- Pick up an item and put it back, including an incompatible destination: lock
  dimming must clear. Transfer, loot, or split actual items and verify Catalog
  totals and tooltip counts update after the normal delay.
- With Nampower, verify actual inventory changes still appear on another account
  after the share interval and reload. Lock-only changes should need no rewrite.
- Compare repeated opens and 30 seconds of bag/bank transfers against 1.6.11 with
  the same settings and profiling configuration. No speedup is claimed from the
  mocked tests; these checks require the game client and remain pending.
