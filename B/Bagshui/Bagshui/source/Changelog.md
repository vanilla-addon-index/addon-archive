# Bagshui Changelog

## 1.6.15 - 2026-11-28

### Fixed

- Alt-clicking Highlight Changes clears stock indicators in both Bags and the docked Keyring for the selected character, including when the Keyring is closed.
- When Bags and Keyring are pointed at different characters, clearing one character's indicators preserves the other character's stock history.

## 1.6.14 - 2026-11-12

### Added (test build)

- **Server-native bag swapping is disabled by default until its compatibility with Bagshui is fully tested.** Users can opt in to testing; the existing method remains the default.
- Optional character setting under General / Behaviors: Use Server-Native Bag Swapping (Test), disabled by default. Intended only for servers supporting populated-bag swaps; no automatic capability detection is assumed.
- Outside replacement: one equip attempt, without evacuating or refilling contents. Inside replacement: move only the replacement to a live-verified empty general-purpose slot outside the old bag, confirm that move, then equip.
- Verify both the newly equipped bag and the old bag at the replacement's source slot. Stop on rejection, timeout, changed source/container or lost bank access; never automatically switch to the old method after failure. Identical bag links are refused in test mode because these checks cannot distinguish success from rejection.
- Keep existing swaps when the setting is off. Native mode's bag tooltip explains its one-slot exception instead of requiring space for every item.

### Validation

- All eight Lua 5.0 regression suites and changed-file syntax checks passed. Simulated movement tests cover direct and inside-bag swaps, no free space, rejected/unconfirmed equips, repeated clicks, bank closure and stale callbacks.
- OEVG confirmed full-bag swaps to equal/larger replacements and the inside-bag relocation workaround in game. Downsizing succeeds when occupied slots fit the replacement; no fixed two-free-slot rule applies. Binding-dialog cancellation and interruption cases remain simulated or unconfirmed in game.

## 1.6.13 - 2026-11-11

### Performance

- Tracked bar reuses count/texture tables, avoids unchanged icon/count/geometry setters, and detaches its update handler when idle. It continues reading the logged-in character's bags independently of the selected offline inventory.
- Tooltip text uses reusable fragment buffers and a single concatenation, preserving separators, whitespace, colors and parsed properties. Nested calls use separate buffers.
- Coalesced BAG_UPDATE events retain all changed bag IDs. Cache passes read native slot data only from those bags, while rebuilding inventory-wide totals, empty-slot lists, stock state and partial-stack tracking from the complete cache. Container metadata is still checked for every bag.
- Stable-slot count, charge and lock changes can refresh button contents without rebuilding anchors or window dimensions. Categorization and proposed sorting still run as needed, and Resort indications remain current.
- Initial/forced scans, ambiguous lock events, external invalidations, bag swaps and failed item-info reads retain a full-scan fallback. Item replacement, empty-slot changes, explicit redraws, Edit Mode and applied resorts retain full layout rendering.

### Fixed

- Missing item information now records pending IDs, listens for successful item-data notifications, and schedules up to five delayed fallback retries per pending ID. Incomplete cache passes defer layout refresh and Restack; successful recovery publishes a full cache change. Additional charge APIs are feature-detected, retaining tooltip/negative-count fallbacks.
- Clear partially accumulated item totals before retrying a cache pass after failed item-info reads.
- Reset transient lock-only redraw state before each update so a previous pass cannot suppress later work.

### Validation

- The initial 1.6.13 scan/render build was confirmed working in game by OEVG. The subsequent tracked-bar, missing-data and tooltip cleanup keeps version 1.6.13 as requested; its in-game verification and performance measurement remain pending.
- Lua 5.0 regression coverage includes native slot-read counts, event coalescing, untouched-bag aggregates, retry totals, content refreshes, Resort state, full redraw fallbacks, tracked-bar idle/presentation behavior, bounded data retries, and byte-for-byte tooltip output including nested calls.
- The preceding 1.6.12 bank-click guard was confirmed working by OEVG before this change.

## 1.6.12 - 2026-11-10

### Performance

- Opening bags or bank with automatic resort enabled now applies the sorted layout without forcing every item's category to be re-evaluated. The existing one-minute refresh remains, and changed items, explicit Resort, settings/layout changes, and character switches still invalidate the relevant caches.
- Closing a window no longer invalidates categories when its selected character has not changed.
- Lock-only inventory notifications no longer rebuild Catalog totals or mark cross-account sharing dirty. Content changes and notifications without a change reason retain their previous behavior.

### Fixed

- Added a preventative guard for rapid right-click bank transfers (2026-11-11): shared across bags and bank, checks live locks and source identity, waits for the previous source to change, and spaces requests by at least 0.2 seconds. Extra clicks are discarded, never replayed. Unchanged/rejected requests expire after three seconds; live locks still block further transfers. This mitigates overlapping requests; the reported lock persisting across reload has not been reproduced or conclusively diagnosed.
- ClassicAPI move batches now validate live slot identities and counts, serialize dependent moves, and confirm both source and destination before reporting progress. Locked slots have bounded waits; rejected or timed-out moves stop without blindly resending.
- Bag swaps verify evacuation and equipped-bag state before continuing. Temporary refill records preserve expected contents; interrupted swaps stop with a warning instead of automatically moving uncertain items.
- Pending categorization and resort requests are no longer skipped by the no-change shortcut, including when automatic resort is disabled.

### Validation

- Targeted Lua 5.0 tests cover warm/cold opens, changed items, cache expiry, explicit Resort, layout invalidation, automatic resort disabled, deferred updates, character switching, and cache-to-Catalog notifications.
- Original 1.6.12 changes and subsequent inventory/bank bag swaps confirmed working in game by OEVG. Very rapid right-click bank transfers were reported to leave an item locked until relogging, with no Restack or swap running. The subsequent bank-click guard passes simulated Lua 5.0 tests through the actual click handler; in-game verification of that guard is pending.

## 1.6.11 - 2026-11-09

### Fixed

- Tracked Item Bar counts charged items as individual items instead of adding their negative charge counts.
- Hearthstone toolbar updates remain active after idle frames, preserving cooldown and hover refreshes.
- Cross-account sharing schedules a delayed write when rate limited, so the final change is published without needing another inventory event. Changes during a staged write and failed writes are retried; logout completes an in-progress snapshot even when its dirty flag has already been cleared.

### Validation

- Lua 5.0 Catalog regression checks cover delayed writes, changes during serialization, failed-write retries, forced logout, unchanged data, and missing file APIs.
- Tested in game by OEVG; confirmed working on 2026-11-10.

## 1.6.10 - 2026-11-02

### Added

- Bag swapping can use free space in specialty bags (soul, herb, enchanting and engineering bags, quivers, ammo pouches, and Turtle's meat, fish, leather and mining bags) for the items that fit them, so a swap needs less general space. Your own specialty bags are used first, then those in the bank/bags only if general space runs short. Swapping in a specialty bag only refills it with items that fit. Needs ClassicAPI (`C_Item.GetItemFamily`).
- Restack also moves items from general bags into free slots of matching specialty bags (herbs into an herb bag, soul shards into a soul bag, arrows into a quiver...) before consolidating stacks. The Restack button lights up when there's something to move. Needs ClassicAPI.

## 1.6.9 - 2026-11-02

### Performance

- Restack and bag swapping move items with ClassicAPI's `C_Container.MoveItem()` instead of picking each item up and putting it down, the same way pfUI's instant bag sort does. Moves are sent in batches and each batch waits for the server's confirmation, so restacking many stacks or emptying a bag takes about a second instead of several. Without ClassicAPI, the old one-at-a-time method is used.

### Fixed

- Swapping a bag that held an item with charges (for example Wizard Oil) moved the items out and back without putting the new bag in. Instant moves skipped the charged item because the game reports its count as a negative number, so the old bag was never empty.
- Bag swaps now wait (up to about 3 seconds) until the old bag is confirmed empty before putting the new one in, and put bags into bank bag slots with `PutItemInBag()`, like the game's own bank bag buttons.

## 1.6.8 - 2026-11-01

### Performance

- Opening a window re-checks every item's category at most once a minute, so opening and closing the bags or bank repeatedly is cheaper. (Categories based on Outfitter/ItemRack sets, the AtlasLoot wishlist or transmog catch up within a minute.)
- An item locking or unlocking (picked up, or moving between the bags and bank) now only refreshes that item's button instead of redrawing the whole window.
- Only groups whose items changed are re-sorted; the others keep their previous order.

## 1.6.7 - 2026-11-01

### Performance

- Moving items between the bags and the bank (right-click) dropped the frame rate: every move re-ran the category rules for every item, and each rule call spent most of its time building its argument list. Rule calls are now much cheaper.
- Clicking an item no longer runs a full window update right away and then another one when the bag events arrive; the two are merged into one.
- Every inventory update re-read the item info and re-scanned the tooltip of every slot, changed or not, because the cached "locked" value (0) never matched what the game reports for unlocked items (nil). Only slots that actually changed are refreshed now.
- An item being locked or unlocked (picked up, or moving between the bags and bank) no longer re-runs the category rules for every item; the window just redraws so the item turns gray and back.
- Moving items only re-categorizes the items that changed; the others keep their category. Every item is still re-checked when a window opens, on Resort, and when settings, categories, profiles, quests, gear, zone or group change. Categories that use Outfitter/ItemRack sets, the AtlasLoot wishlist or transmog (which Bagshui gets no notice for) catch up the next time the window opens.
- The quest log is only re-read into a full inventory update when quest items or their counts actually changed (the game reports quest log updates very often).
- Item buttons no longer run code every frame; only the button under the mouse does. Stock badges ("new", "up", "down") are refreshed once a minute by the window instead.

## 1.6.6 - 2026-10-31

### Fixed

- The whole game froze while dragging the Bags or Bank window (seconds at a time with the Bank open): the game re-positioned every item button inside the window on each mouse movement. A light outline now follows the mouse while dragging, and the window moves once, when you drop it.

## 1.6.5 - 2026-10-31

### Fixed

- A window anchored to the Right or Top jumped toward the left/bottom edge whenever it refreshed if the game's UI scale wasn't 1. The saved position is now calculated the same way it is restored.
- Possible hitch while dragging a window: a full redraw (for example from bag changes while looting or in combat) could run while the window was moving. Redraws are now held until the window is dropped, then run once. If the drop is missed, updates resume after 10 seconds.

### Performance

- Bag changes now redraw as soon as the game finishes sending them (ClassicAPI's `BAG_UPDATE_DELAYED`) instead of after a fixed 0.07-second wait. Swapping bags between slots keeps the old timing so the redraw waits until the swap has settled.
- Queuing an inventory update (on every bag change) no longer builds a new string each time, which cuts garbage collection work.

## 1.6.4 - 2026-10-27

### Fixed

- Edit Mode made the window extremely tall because every group, including empty ones, was squeezed into Maximum Columns. Edit Mode now allows rows at least 20 columns wide.
- Maximum Columns was ignored for rows with wide groups (for example a large gear group in the Bank). A guard added in 1.6.3 stopped the layout from making groups taller too early. It now only stops when every group is already one column wide.

## 1.6.3 - 2026-10-24

### Added

- **Tracked Item Bar:** a small movable bar that shows the items you track with how many of each are in your bags (a farming counter). Track an item from its item menu (Alt+right-click > Track Item). Click a button to use the item, Alt+click to stop tracking, Shift+drag to move the bar. Settings: Show Tracked Item Bar, Button Size and Orientation (horizontal or vertical) (Settings > General). Tracked items and position are saved per character. Inspired by Guda.
- **Auto-Compact Layout** (Settings > Design > Sizing, off by default): rearranges the visible groups into rows to make the inventory window as small as possible. It doesn't change your saved Structure layout and is turned off in Edit Mode. From [selfinterest/Bagshui](https://github.com/selfinterest/Bagshui).

### Fixed

- A window (for example the Bank) could end up off the screen and unreachable, for instance if the game hitched while dragging it. Windows are now kept on the screen, a window dropped off the edge is moved back, a stuck drag state is cleared when the window closes, and the rescue distance is larger (50 pixels). If it still happens, `/bs bank resetposition` fixes it.
- Possible game freeze when a row had more visible groups than Maximum Columns allows. The layout loop now stops instead of repeating forever. From [selfinterest/Bagshui](https://github.com/selfinterest/Bagshui).

## 1.6.2 - 2026-10-19

### Added

- **Classic theme:** Bagshui windows now use the stock Blizzard dialog frame (menus and dialogs) and the silver tooltip border (bag, bank and keyring windows). pfUI users keep the pfUI look when pfUI is skinning Bagshui. Set `useClassicSkin = false` in `Config/Skins.lua` to go back to the original flat look.

### Changed

- The repository's main branch is now `main` (it was `vanilla`).
- README: reorganized, Nampower listed as an optional requirement, and links to the deleted upstream wiki now point to a web archive snapshot.
- Credits: added Bagertz (cross-account sharing) and GudaBags / Guda (per-bag hide).

### Removed

- The Chinese (zhCN) translation. This fork supports English only. Other clients fall back to English.

## 1.6.1 - 2026-10-19

First stable release. The earlier 1.6.0-octo.N builds were betas; their notes are kept below.

### Added

- **Hide a bag's items:** right-click or Ctrl+Click a bag icon to hide or show everything in that bag (inventory and bank). Saved per character; Show Hidden and Edit Mode reveal hidden items.
- **Cross-account sharing** of the Catalog, gold, equipped gear and full inventories between accounts on the same computer (requires Nampower).

### Fixed

- Freeze when a frame-scanning profiler such as FpsWatch ran with Bagshui loaded.
- Hitching from the shared-data writer, which now writes in small staged steps and skips unchanged data.

## 1.6.0-octo.12 - 2026-10-18

### Fixed

- Right-click and Ctrl+Click on a Bank bag button picked the bag up instead of hiding its items. The Bank now uses the same hide/show handling as the inventory (and it works offline).

## 1.6.0-octo.11 - 2026-10-18

### Fixed

- Hiding a bag with right-click or Ctrl+Click failed with "Invalid setting hideBag4" because the per-bag settings weren't registered. They are now.

## 1.6.0-octo.10 - 2026-10-18

### Added

- **Hide a bag's items:** right-click (or Ctrl+Click) a bag button in the bag bar to hide everything in that bag, such as profession bags, quivers, ammo pouches or soul bags. The bag's icon is dimmed while hidden. The setting is saved per character and works on every bag except the Backpack, the main Bank container and the Keyring. Hidden items come back with **Show Hidden** (or while the bag's highlight is locked), and empty slots in hidden bags aren't counted in the empty-slot stacks. Idea from GudaBags.

## 1.6.0-octo.9 - 2026-10-17

### Fixed

- Addons that walk through every frame (such as FpsWatch's combat profiler) could freeze the game, because Bagshui's helper proxy frames for item buttons made that walk loop forever. The proxies are now plain tables instead of real frames, which also removes two frames per item slot.

## 1.6.0-octo.8 - 2026-10-17

### Changed

- Your character's shared file is now only rebuilt when your items, equipment, money or character info actually changed, instead of every minute. Idle play does no sharing work at all.

## 1.6.0-octo.7 - 2026-10-17

### Fixed

- Other accounts' characters showed "Offline inventory not available" because octo.6 wrote an empty inventory section. Each character needs to log in once with this version to rewrite its file.

## 1.6.0-octo.6 - 2026-10-16

### Changed

- Writing your character's data for other accounts is now spread over many frames (one bag at a time) instead of one long pause, which could cause a brief hitch about once a minute. The final write at logout is unchanged.

## 1.6.0-octo.5 - 2026-10-16

### Fixed

- Viewing another account's character failed with "is not a known character". Shared files are now written with a serializer that handles line breaks in item tooltips, and the error now says why a character can't be shown. Each character needs to log in once with this version to rewrite its file.

## 1.6.0-octo.4 - 2026-10-16

### Added

- Characters from your other accounts now appear in the Character menu, so you can view their bags, bank and keyring the same way as your own alts (offline view, read-only). Their full inventory is stored in the shared file and only read when you select them.

### Changed

- Shared files are rewritten at most once per minute (was 30 seconds) because they now hold the full inventory.

## 1.6.0-octo.3 - 2026-10-16

### Added

- Characters from your other accounts are now listed in the Character Data manager, marked "other account". They are view-only there and can only be deleted from the account they belong to.

### Changed

- Deleting an alt in the Character Data manager now also stops sharing it with your other accounts (its shared file is cleared and it's removed from the shared roster).

## 1.6.0-octo.2 - 2026-10-16

### Added

- **Share the Catalog between accounts on the same computer** using Nampower's `WriteCustomFile`/`ReadCustomFile`. Each character writes its items, equipped gear and gold to the shared `CustomData` folder, and characters from your other accounts appear in the Catalog, Catalog search and item tooltips (read-only). Requires Nampower; without it nothing changes. See the README.

## 1.6.0-octo.1 - 2026-10-16

Fork of Bagshui 1.5.16 (last Vanilla release of The-Kludge-Bureau/Bagshui) for WoW 1.18.1 Clients, built on [ClassicAPI](https://github.com/brues-code/ClassicAPI) by Brues-Code.

### Fixed

- Scrollable edit boxes (such as in the Edit Category window) no longer spam `GetVerticalScrollRange` errors when ClassicAPI is loaded. ClassicAPI passes the frame as the first script argument, which Blizzard's `ScrollingEdit_OnUpdate()` doesn't expect.

### Changed

- **ClassicAPI is now required.** Without `ClassicAPI.dll` loaded (via VanillaFixes), Bagshui prints an explanation and stays disabled without touching SavedVariables.
- Item move queue now checks slot locks through `C_Container.GetContainerItemInfo()`.
- Item charges are now read from `C_Container.GetContainerItemCharges()` when SuperWoW hasn't already provided them, avoiding tooltip parsing for charged items.
- Catalog: build the account-wide item list with a lookup table instead of rescanning the list for every item (it was quadratic and ran on every Catalog update), and preload other characters' item data once instead of once per character.
- SavedVariables name (`BagshuiData`) and addon folder name (`Bagshui`) are unchanged, so this is a drop-in replacement for upstream Bagshui. Do not run both.

## 1.5.16 - 2026-03-21

### Changed

- Improve the 1.5.x inventory update pipeline by tracking dirty state so Bagshui can skip redundant categorize, sort, lookup-table, and window rebuild work.

### Fixed

- Ensure forced resorts and lookup table rebuilds are preserved through dry-run, event, and Edit Mode update paths so category, sort order, profile, and setting changes still produce correct layouts.
- Ensure cache changes still rebuild the window when needed, even if the dry run reports no layout change.
- Refresh item button cooldowns immediately on `BAG_UPDATE_COOLDOWN`.

## 1.5.15 - 2025-08-23

### Fixed

- _Actually_ fix [empty slot backgrounds in non-enUS clients that don't have a Bagshui localization](https://github.com/veechs/Bagshui/issues/175) (was working in 1.5.13, but only due to the bug that was resolved in 1.5.14). <sup><small>🪲&nbsp;[@Trust-WoW](https://github.com/Trust-WoW)</small></sup>
- _Actually_ move WoW 1.18.1 Clients' **Verdant Rune** [to the Teleports Category](https://github.com/veechs/Bagshui/issues/179). <sup><small>🗃️&nbsp;[@xeropresence](https://github.com/xeropresence)</small></sup>

## 1.5.14 - 2025-08-23

### Fixed

- Remove stray double negative in localization checks introduced by the #175 fix.

## 1.5.13 - 2025-08-23

### Fixed

- Empty slot backgrounds in non-enUS clients that don't have a Bagshui localization [shouldn't go on vacation anymore](https://github.com/veechs/Bagshui/issues/175). <sup><small>🪲&nbsp;[@Trust-WoW](https://github.com/Trust-WoW)</small></sup>
- Prevent [an error](https://github.com/veechs/Bagshui/issues/177) during the bank slot purchase flow. <sup><small>🪲&nbsp;[@Arcitec](https://github.com/Arcitec)</small></sup>
- Fix for [rare occurrence of missing toolbars](https://github.com/veechs/Bagshui/issues/172). <sup><small>🪲&nbsp;[@Sleepybear](https://github.com/Sleepybear)</small></sup>
- WoW 1.18.1 Clients' **Verdant Rune** is now [correctly placed in the Teleports Category](https://github.com/veechs/Bagshui/issues/179). <sup><small>🗃️&nbsp;[@xeropresence](https://github.com/xeropresence)</small></sup>

## 1.5.12 - 2025-08-20

### Fixed

- The new "Concoctions" in WoW 1.18.1 Clients are now [correctly categorized with elixirs](https://github.com/veechs/Bagshui/issues/173). <sup><small>🗃️&nbsp;[@xeropresence](https://github.com/xeropresence) + [@Sunelegy](https://github.com/Sunelegy) for zhCN</small></sup>

## 1.5.11 - 2025-08-04

### Fixed

- [Sharing works consistently now](https://github.com/veechs/Bagshui/issues/160) (previously there were errors if all objects of a given type were selected). <sup><small>🪲&nbsp;[@Szalor](https://github.com/Szalor)</small></sup>

## 1.5.10 - 2025-04-26

### Fixed

- Prevent lag while in a raid group. Additional protections for in-combat performance are being tested, but this should resolve the worst of the [issues](https://github.com/veechs/Bagshui/issues/153). Thanks to jj for their patient testing that helped me locate the root cause.

## 1.5.9 - 2025-04-26

### Fixed

- Avoid localization errors. Whoops (x2).

## 1.5.7 - 2025-04-26

### Changes

- zhCN localization now includes everything added/changed in 1.5. Many thanks to [@Sunelegy](https://github.com/Sunelegy) for keeping up with this!

## 1.5.6 - 2025-04-26

### Fixed

- Matching item properties that contain Lua pattern characters (most notably `-` but could be any of `^$()%.[]*+-?`) [now works as it should](https://github.com/veechs/Bagshui/issues/149). <sup><small>🪲&nbsp;[@AsunaSalata](https://github.com/AsunaSalata)</small></sup>

## 1.5.5 - 2025-04-15

### Fixed

- Prevent [doubled cooldown text](https://github.com/veechs/Bagshui/issues/143) when ShaguPlates, ShaguTweaks, and pfQuest are enabled. Thanks to [@shagu](https://github.com/shagu) for identifying the cause and suggesting how to fix it. <sup><small>🪲&nbsp;[@Vymya](https://github.com/Vymya)</small></sup>
- Capture custom WoW 1.18.1 Clients recipes that are [wrongly categorized on the server side](https://github.com/veechs/Bagshui/issues/144). <sup><small>🗃️&nbsp;[@Szalor](https://github.com/Szalor)</small></sup>

## 1.5.4 - 2025-04-12

### Fixed

- Ensure Alt+click bag highlights [persist correctly](https://github.com/veechs/Bagshui/issues/141).

## 1.5.3 - 2025-04-12

### Fixed

- Prevent [items from getting stuck in locked (grayed-out) state](https://github.com/veechs/Bagshui/issues/138). <sup><small>🪲&nbsp;[@Szalor](https://github.com/Szalor)</small></sup>

## 1.5.2 - 2025-04-06

### Fixed

- Avoid [error from Manage Character Data window](https://github.com/veechs/Bagshui/issues/132) when a character has never logged out. <sup><small>🪲&nbsp;[@Szalor](https://github.com/Szalor)</small></sup>

## 1.5.1 - 2025-04-06

### Fixed

- Prevent [error when unequipping a tabard](https://github.com/veechs/Bagshui/issues/130). <sup><small>🪲&nbsp;bonho</small></sup>

## 1.5.0 - 2025-04-05

### Changes

- **Automated bag swapping**<br>One of the most-requested features! Just equip a new bag and Bagshui [takes care of the rest](https://github.com/veechs/Bagshui/wiki/FAQ#how-do-i-swap-bags-when-i-get-bigger-ones).<br><sup><small>Sufficient free space is required, but you can visit the Bank to supplement without cleaning your Bags.</small></sup><br><sup><small>🫶&nbsp;[@Nikki1993](https://github.com/Nikki1993), Kralomax, and everyone on the TW Discord who has asked</small></sup>
- **Shiny new toolbar buttons**<br>**Clam** (Open Container), **Disenchant**, and **Pick Lock**. <sup><small>🫶&nbsp;[@melbaa](https://github.com/melbaa), [@Azzc0](https://github.com/Azzc0)</small>
- **Selling protection for your valuables**<br>Ever accidentally right-clicked the wrong thing at a vendor? High quality, active quest, and soulbound items now require confirmation.<sup><small>🫶&nbsp;[@selax1](https://github.com/selax1)</small></sup><br><sup><small>Configurable in **Settings** > **General**. Can also include anything you've ever equipped.</small></sup>
- **More sensible gear slot sorting**<br>Equipment is now sorted by character sheet order (head first, fingers last) instead of slot name, which should be a little more intuitive. <sup><small>🫶&nbsp;Kord2998</small></sup>
- **Improved utilization display**<br>Even if you hide bag slots, you can now show free/used totals. <sup><small>🫶&nbsp;[@thecreth](https://github.com/thecreth)</small></sup><br><sup><small>Super customizable in **Settings** > **View** > **Utilization**.</small></sup>
- **Powerful new [rule functions](https://github.com/veechs/Bagshui/wiki/Rules#available-rule-functions)**<br>`MatchCategory()`, `RecentlyChanged()`, `Zone()`/`Subzone()`, `PlayerInGroup()`, and `LootMethod()`/`LootMaster()` allow more dynamic categorization than ever before. Plus `Openable()` for chests and lockboxes. <sup><small>🫶&nbsp;[@melbaa](https://github.com/melbaa)</small></sup>
- **But wait, there’s more…**
  - Synchronized searches between open inventory windows. <sup><small>🫶&nbsp;[@thecreth](https://github.com/thecreth)</small></sup>
  - The **Organize** toolbar button is smarter and should only light up if there's something to do.
  - New **Openable** default Category and Group.
  - Hidden Groups have an indicator in Edit Mode.
  - `/Bagshui Info <ItemId>` will open the Item Information window for an arbitrary item.
  - Empty slot graphics can be hidden and a custom background color set. <sup><small>🫶&nbsp;[@RetroCro](https://github.com/RetroCro)</small></sup>
  - Settings menu has been given a thorough polishing.

### Fixed

- Dropping a profession now correctly removes it from Bagshui's reagents and crafts tracking.
- Highlight Changes mode should be much more reliable.
- Equipping gear should now more consistently update the history.
- Key internal data is now validated to avoid errors (things you should hopefully never need to care about).

## 1.4.11 - 2025-03-29

### Fixed

- Mounts, companions, and toys should all be [correctly categorized now](https://github.com/veechs/Bagshui/issues/116) on both WoW 1.18.1 Clients and true Vanilla. Thanks as always to [@Sunelegy](https://github.com/Sunelegy) for zhCN guidance.<sup><small>🗃️ [@jilinge2](https://github.com/jilinge2)</small></sup>
- Attempt to protect against [rare errors during sorting](https://github.com/veechs/Bagshui/issues/127). <sup><small>🪲&nbsp;bonho</small></sup>

## 1.4.10 - 2025-03-28

### Fixed

- Locking a bag's highlight via Alt+Click now [temporarily unhides all items in that bag](https://github.com/veechs/Bagshui/issues/125). <sup><small>🪲&nbsp;[@RetroCro](https://github.com/RetroCro)</small></sup>

## 1.4.9 - 2025-03-27

### Changed

- zh-CN localization updates by [@Sunelegy](https://github.com/Sunelegy).

### Fixed

- ItemRack integration now also ignores enchant codes since, like Outfitter, it seems they aren't always updated. <sup><small>🪲&nbsp;Surtugal</small></sup>

## 1.4.8 - 2025-03-26

### Changed

- pfUI tooltip "Dodge"-mode lovers, rejoice! Bagshui now tells pfUI when to anchor the tooltip to its windows. Thanks to [@shagu](https://github.com/shagu) for [making this possible](https://github.com/shagu/pfUI/issues/1391). <sup><small>🫶&nbsp;Bahamutxd</small></sup>

## 1.4.7 - 2025-03-26

### Fixed

- The first time a character logged in, [using Edit Mode in Bags would not change the Structure for Bank and vice-versa](https://github.com/veechs/Bagshui/issues/121). <sup><small>🪲&nbsp;[@Szalor](https://github.com/Szalor)</small></sup>
- Renaming a group could throw an error under certain circumstances.
- Tooltips in Edit Mode for left-anchored inventory windows will no longer decide to be super wide.

## 1.4.6 - 2025-03-15

### Fixed

- Alt/Ctrl+click and right-click [compatibility](https://github.com/veechs/Bagshui/issues/118) with ["Old Interface" Aux](https://github.com/mrrosh/aux-addon_old-interface/). <sup><small>🪲&nbsp;[@StrayDemon-13](https://github.com/StrayDemon-13)</small></sup>

## 1.4.5 - 2025-03-04

### Fixed

- Picking up the Hearthstone by dragging the toolbar button [works again](https://github.com/veechs/Bagshui/issues/111). <sup><small>🪲&nbsp;[@p3isman](https://github.com/p3isman)</small></sup>

## 1.4.4 - 2025-03-02

### Fixed

- Keep Bags and Bank settings [in sync](https://github.com/veechs/Bagshui/issues/108) when they are using the same profiles (hard to believe I missed this for so long). <sup><small>🪲&nbsp;Evilko</small></sup>
- Ensure bottom toolbar size doesn't [do silly things](https://github.com/veechs/Bagshui/issues/107) when bag slots are hidden. <sup><small>🪲&nbsp;Evilko</small></sup>

## 1.4.3 - 2025-03-01

### Fixed

- Clicking a bag slot with Outfitter installed will no longer [error](https://github.com/veechs/Bagshui/issues/101) (this was somehow an issue since 1.0‽). <sup><small>🪲&nbsp;bonho</small></sup>
- Prevent [errors](https://github.com/veechs/Bagshui/issues/102) while processing items with very long tooltips. <sup><small>🪲&nbsp;bonho</small></sup>

## 1.4.2 - 2025-02-22

### Fixed

- Hearthstone toolbar button won't throw errors anymore.

## 1.4.1 - 2025-02-22

### Fixed

- Small improvement to item slot button proxying to avoid errors from Blizzard code.

## 1.4.0 - 2025-02-22

### Changed

- Added [window strata option](https://github.com/veechs/Bagshui/issues/91). Find it at **[Settings](https://github.com/veechs/Bagshui/wiki/Home#settings)** > **Advanced** > **Window** • **Strata**. <sup><small>🫶&nbsp;[@Nikki1993](https://github.com/Nikki1993)</small></sup>

### Fixed

- Yet another rework of how Bagshui's item slot buttons interact with Blizzard code. Hopefully third time's the charm! This also fixes [partial stack selling](https://github.com/veechs/Bagshui/issues/93).
  - If you're interested in what's going on with this, [here's some exciting reading](https://github.com/veechs/Bagshui/pull/95).

## 1.3.0 - 2025-02-17

### Changed

- Accuracy of unusable item tinting has been vastly improved (things like fist weapons that gave it fits before now work correctly).<br><sup><small>Thanks to [@Sunelegy](https://github.com/Sunelegy) for bringing the problems to my attention and [@shagu](https://github.com/shagu) for the pfUI code pointing me to the right solution.</small></sup>

### Fixed

- Significant zh-CN localization refinements by [@Sunelegy](https://github.com/Sunelegy).
- No more errors in FrameXML.log. <sup><small>🪲&nbsp;[@RetroCro](https://github.com/RetroCro)</small></sup>

## 1.2.29 - 2025-02-16

### Fixed

- Another rule function menu fix. Hopefully the last one.

## 1.2.28 - 2025-02-16

### Fixed

- The rule function menu in the Category editor has been broken since 1.1. Big oops.

## 1.2.27 - 2025-02-15

### Changed

- Add [Gemstone of Ysera](https://github.com/veechs/Bagshui/issues/84) to default Keys Category. <sup>🗃️&nbsp;[@Mats391](https://github.com/Mats391)</sup>

## 1.2.26 - 2025-02-13

### Fixed

- Avoid [errors](https://github.com/veechs/Bagshui/issues/73) when making bulk purchases at merchants. <sup><small>🪲&nbsp;Roido</small></sup>

## 1.2.25 - 2025-02-12

### Changed

- Added zh-CN localization. Many thanks to [@Sunelegy](https://github.com/Sunelegy)!

## 1.2.24 - 2025-02-10

### Fixed

- Multiple objects (Categories, Sort Orders, etc.) created simultaneously will no longer run the risk of overwriting each other.

## 1.2.23 - 2025-02-09

### Fixed

- Unequipping a bag now [correctly unlocks slot highlighting](https://github.com/veechs/Bagshui/issues/70). <sup><small>🪲&nbsp;[@Nikki1993](https://github.com/Nikki1993)</small></sup>

## 1.2.22 - 2025-02-05

### Fixed

- [Don't reset window position while drag is in progress](https://github.com/veechs/Bagshui/issues/69). <sup><small>🪲&nbsp;[@Nikki1993](https://github.com/Nikki1993)</small></sup>

## 1.2.21 - 2025-02-04

### Changed

- Added `Lock` and `Unlock` parameters to `/Bagshui Bags/Bank`.

### Fixed

- Significant improvements to Settings menu positioning to keep it onscreen at all times. <sup><small>🪲&nbsp;leiaravdenheilagekyrkja</small></sup>
- Resetting the window position via `/Bagshui Bags/Bank ResetPosition` now works correctly regardless of window anchoring. <sup><small>🪲&nbsp;leiaravdenheilagekyrkja</small></sup>

## 1.2.20 - 2025-01-25

### Fixed

- Ensure [stack splitting targets the correct item](https://github.com/veechs/Bagshui/issues/63) (and don't break everything like 1.2.17 did).

## 1.2.19 - 2025-01-25

### Fixed

- Temporarily revert change from 1.2.17 because it seems to be [breaking some things](https://github.com/veechs/Bagshui/issues/65).

## 1.2.18 - 2025-01-25

### Fixed

- Outfitter integration now [ignores enchant codes](https://github.com/veechs/Bagshui/issues/62) since those don't always seem to be updated on the Outfitter side. <sup><small>🪲&nbsp;bonho</small></sup>

## 1.2.17 - 2025-01-25

### Fixed (but not really, since it caused all kinds of issues)

- Ensure [stack splitting targets the correct item](https://github.com/veechs/Bagshui/issues/63). <sup><small>🪲&nbsp;bonho</small></sup>

## 1.2.16 - 2025-01-21

### Fixed

- [Offline tooltips in Bags](https://github.com/veechs/Bagshui/issues/60) work, which were broken since 1.2.4. <sup><small>🪲&nbsp;[@Kirius88](https://github.com/Kirius88)</small></sup>

## 1.2.15 - 2025-01-19

### Fixed

- Improve [accuracy of unusable item coloring](https://github.com/veechs/Bagshui/issues/58). <sup><small>🪲&nbsp;bonho</small></sup>

## 1.2.14 - 2025-01-19

### Fixed

- Prevent errors when opening menus. <sup><small>🪲&nbsp;Miwi</small></sup>

## 1.2.13 - 2025-01-18

### Changed

- Item stock change badges (new/increased/decreased) [will not disappear immediately when the item is clicked](https://github.com/veechs/Bagshui/issues/57) by default.
  ℹ️ If you prefer the old behavior, it's available by enabling **Clear on Click** under **Settings** > **More** > **Stock Change Timers**.

## 1.2.12 - 2025-01-18

### Fixed

- Locked items now [dim like they should](https://github.com/veechs/Bagshui/issues/56).

## 1.2.11 - 2025-01-18

### Fixed

- Edit Mode [Direct Assignment](https://github.com/veechs/Bagshui/wiki/Edit-Mode#managing-direct-assignment) didn't work correctly with Class Categories. [Now it does](https://github.com/veechs/Bagshui/issues/55).

## 1.2.10 - 2025-01-17

### Fixed

- Better error handling [when a quest link is clicked in chat and pfQuest isn't installed](https://github.com/veechs/Bagshui/issues/52). <sup><small>🪲&nbsp;[@doctorwizz](https://github.com/doctorwizz)</small></sup>
- Really truly [prevent built-in Categories from being edited](https://github.com/veechs/Bagshui/issues/35). <sup><small>🪲&nbsp;bonho</small></sup>

## 1.2.9 - 2025-01-16

### Changed

- [Add Tokens to default Profiles](https://github.com/veechs/Bagshui/issues/42) to capture most pseudo-currency items like reputation and battleground turn-ins. <sup><small>🗃️&nbsp;[@KameleonUK](https://github.com/KameleonUK)</small></sup><br>**_Please note:_**
  - If the Profiles you're using are still pretty close to the default, you should get Tokens added automatically.
  - If you don't receive a Tokens Group and want one, [it's pretty easy](https://github.com/veechs/Bagshui/wiki/Walkthroughs#creating-a-group) to create a Group and assign the Tokens Category.

### Fixed

- Fix [Bank bag slot highlighting](https://github.com/veechs/Bagshui/issues/50) and a [possible tooltip error](https://github.com/veechs/Bagshui/issues/51). <sup><small>🪲&nbsp;[@Nikki1993](https://github.com/Nikki1993)</small></sup>
- Fix Edit Mode Group tooltips potentially not displaying all Categories.

## 1.2.8 - 2025-01-15

### Fixed

- [Improved offscreen window detection](https://github.com/veechs/Bagshui/issues/49). <sup><small>🪲&nbsp;[@doctorwizz](https://github.com/doctorwizz)</small></sup>

## 1.2.7 - 2025-01-15

### Fixed

- Stop item charge counts from [disappearing](https://github.com/veechs/Bagshui/issues/36).

## 1.2.6 - 2025-01-15

### Fixed

- 🚨 Important bug fix to avoid [the wrong quest being abandoned](https://github.com/veechs/Bagshui/issues/48). <sup><small>🪲&nbsp;[@Nikki1993](https://github.com/Nikki1993)</small></sup>
- Item categorization updates for [Bright Dream Shard](https://github.com/veechs/Bagshui/issues/44) and [Arena Mark of Honor](https://github.com/veechs/Bagshui/issues/41). <sup><small>🗃️&nbsp;bonho and [@KameleonUK](https://github.com/KameleonUK)</small></sup>

## 1.2.5 - 2025-01-11

### Changed

_The [Info Tooltip Taming](https://github.com/veechs/Bagshui/milestone/2?closed=1) Update_

- [Bagshui Info Tooltips](https://github.com/veechs/Bagshui/wiki/Item-Information#info-tooltip) should behave much better with fewer edge cases and improved compatibility. <sup><small>🫶&nbsp;[@Distrattos](https://github.com/Distrattos), [@doctorwizz](https://github.com/doctorwizz), and [@thecreth](https://github.com/thecreth)</small></sup>
- It will appear above the item tooltip for auction listings to avoid obscuring the row.
- Listings in [aux](https://github.com/shirsig/aux-addon-vanilla) will now get Info Tooltips too.<br><sup>This was a _whole thing_ because aux likes to do things its own special way.</sup>

## 1.2.4 - 2025-01-11

### Fixed

- [Improve compatibility with tooltip addons](https://github.com/veechs/Bagshui/issues/11), including **CompareStats** and anything **GFW\_**. <sup><small>🪲&nbsp;bonho and [@thecreth](https://github.com/thecreth)</small></sup>

## 1.2.3 - 2025-01-09

### Fixed

- Catalog won't [annoyingly clear your search text when it shouldn't](https://github.com/veechs/Bagshui/issues/24). <sup><small>🪲&nbsp;[@tippfelher](https://github.com/tippfelher)</small></sup>
- [Turn off Highlight Changes when there's nothing left to highlight](https://github.com/veechs/Bagshui/issues/19). <sup><small>🪲&nbsp;[@Distrattos](https://github.com/Distrattos)</small></sup><br><sup>There's some interplay between Bags and Keyring around this that still needs to be resolved but I don't think anyone uses Keyring enough to _really_ care.</sup>
- Tweak Recipes category to include Top Half/Bottom Half Advanced Volumes (thanks Melo)
- Try to make it clear during Direct Assignment in Edit Mode that a [custom Category is required](https://github.com/veechs/Bagshui/wiki/FAQ#why-cant-i-edit-built-in-objects).

## 1.2.2 - 2025-01-08

### Fixed

- [Windows that try to go for an adventure off the screen](https://github.com/veechs/Bagshui/issues/18) should now be brought back. `/bagshui Bags ResetPosition` (or `Bank`) has also been made available in case manual intervention is required.

## 1.2.1 - 2025-01-06

### Fixed

- Fix [Direct Assignment bug](https://github.com/veechs/Bagshui/issues/17) that was causing a lot of confusion. Sorry everyone, and thanks to Kord2998, Secrett, and [@saintsareprey](https://github.com/saintsareprey) for bringing this to my attention.

## 1.2.0 - 2025-01-05

### Changed

- [Add setting](https://github.com/veechs/Bagshui/issues/14) to prevent automatic reorganization when the Inventory window is closed and reopened. <sup><small>🫶&nbsp;Serbz and Caveira</small></sup>
  - Find it at **[Settings](https://github.com/veechs/Bagshui/wiki/Home#settings)** > **Advanced** > **Behaviors** > **Manual Reorganization**.
- [Add setting](https://github.com/veechs/Bagshui/issues/12) to display [Bagshui Info Tooltip](https://github.com/veechs/Bagshui/wiki/Item-Information#info-tooltip) without holding Alt. <sup><small>🫶&nbsp;[@doctorwizz](https://github.com/doctorwizz)</small></sup>
  - Find it at **[Settings](https://github.com/veechs/Bagshui/wiki/Home#settings)** > **More** > **Integration** > **Info Tooltip** > **Show Without Alt**.

## 1.1.1 - 2025-01-04

### Fixed

- [Remove "long cooldown" workaround](https://github.com/veechs/Bagshui/issues/10) (special thanks to [@shagu](https://github.com/shagu) for working through this).

## 1.1.0 - 2025-01-04

### Changed

- Add `Transmog()` [rule function](https://github.com/veechs/Bagshui/wiki/Rules) stub to support transmog collection data via [Bagshui-Tmog](https://github.com/veechs/Bagshui-Tmog). <sup><small>🫶&nbsp;Tyrchast</small></sup>
- Internal rework of rule function management.
- Refactor [3rd party API](https://github.com/veechs/Bagshui/wiki/Developers:-API).

## 1.0.8 - 2025-01-02

### Fixed

- Fix [Profile Replace error](https://github.com/veechs/Bagshui/issues/9).

## 1.0.7 - 2025-01-01

### Fixed

- Fixes to [3rd party `Bagshui:AddRuleFunction()` API](https://github.com/veechs/Bagshui/wiki/Developers:-API) (i.e. it'll actually work now).

## 1.0.6 - 2025-01-01

### Fixed

- Fix [Active Quest Item error](https://github.com/veechs/Bagshui/issues/6). <sup>💞&nbsp;[absir](https://github.com/absir)</sup>

## 1.0.5 - 2024-12-31

### Fixed

- Fix [tDF MinimapButtonBag tweaks](https://github.com/veechs/Bagshui/issues/5). <sup><small>🪲&nbsp;Amon_RA</small></sup>

## 1.0.4 - 2024-12-31

### Changed

- [Window scale setting added](https://github.com/veechs/Bagshui/issues/4). <sup><small>🫶&nbsp;[mmrosh](https://github.com/mrrosh)</small></sup>
- Adjust default categories: <sup><small>🗃️&nbsp;[@melba](https://github.com/melbaa)</small></sup>
  - Add WoW 1.18.1 Clients items to Teleport and decrease sequence number to run before Soulbound.
  - Add missing Anti-Venoms to First Aid (formerly Bandages).

## 1.0.3 - 2024-12-30

### Changed

- Open All Bags key binding will now [toggle Bags to match default Blizzard behavior](https://github.com/veechs/Bagshui/issues/3).

## 1.0.2 - 2024-12-30

### Fixed

- Prevent [nil colorStr error](https://github.com/veechs/Bagshui/issues/2). <sup><small>🪲&nbsp;Gondoleon</small></sup>

## 1.0.1 - 2024-12-30

### Fixed

- Improve efficiency of [searching via rules](https://github.com/veechs/Bagshui/wiki/Searching#advanced-searches).

## 1.0.0 - 2024-12-30

- Initial release.
