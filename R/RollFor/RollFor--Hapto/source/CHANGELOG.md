# Changelog

## 4.8.5 · 2026-12-04

### Added

- Added a `Bank` quick-award button before rolling and a `DE` button after rolling for the Banker and Disenchanter set in pfUI. A button appears only when that player is an online master loot candidate for the item.
- Both buttons follow **Disable confirmation popup on quick award** and, for Bind on Pickup items, the BoP quick-award option.
- Added **Award to pfUI Banker/Disenchanter** to the Quick award options in `/rfo`, on by default. It also toggles with `/rf config pfui-role-buttons`. The quick-award confirmation options stay available when only these buttons are enabled.

### Performance

- Batched group and raid roster updates. The name check, version broadcast, and soft-reserve matching run once, 1 second after the first event of a burst.
- Reduced memory use in soft-reserve name matching by reusing two rows for the edit distance, and cached the similarity scores for each pair of names.

### Kept from the previous version of this repository

- Blackwing Lair never switches back to Group Loot automatically.
- Zul'Gurub keeps the Witherbark Speaker and Vilebranch Speaker boss entries.

## 4.8.4 · 2026-12-03

- Added **Show popup for Raid Warnings** to Client settings, off by default. It opens the popup when another master looter links a single uncommon-or-better item. The popup tracks standard MS, OS, and transmog rolls from raid members and stops accepting rolls after 15 seconds without a valid roll. When enabled, native RollFor broadcasts take precedence.
- Keep options labels clear of their controls and shorten the Bind on Pickup quick-award warning.

## 4.8.3 · 2026-11-21

### Fixed

- Applied Salahaja's ClassicAPI minimap fix. Button releases trigger one click, and finishing a drag leaves the current window state alone.
- Defaulted missing main-spec +1 counts to zero and included the count in tie-break broadcasts. This fixes comparisons against nil for raiders receiving tie data from older clients.
- Hid and released partially drawn rows when a roll-popup render fails. The original error is still reported.

The minimap and tie-break fixes were documented on 2026-11-01.

### Performance

- Reused the group roster and its case-insensitive name lookup until a roster event invalidates the cache or it expires.
- Limited automatic soft-reserve matching and RollFor version broadcasts from roster events to membership changes. Imports rerun matching, clearing an import resets it, and roster events can refresh the minimap's reservation status once per minute.

## 4.8.2 · 2026-10-27

Inherited from prodigeomix.

- Updated Raidres SR+ v3.2 imports to keep the highest points value when a player reserves the same item more than once.
- Protected soft-reserved rare BoE and BoP items from automatic below-threshold looting.
- Deferred switching to Group Loot until active looting and rolling finish. Removed combat-state tracking that could switch loot modes during wipes, Feign Death, or Vanish.
- Updated the Zul'Gurub and Ahn'Qiraj boss lists, including the AQ40 zone entry.
- Guarded FrameXML methods missing from the Vanilla client and removed an invisible frame that could intercept clicks. [Upstream version commit](https://github.com/prodigeomix/RollFor/commit/d377c67)

## 4.8.1 · 2026-10-25

Inherited from prodigeomix.

- Fixed the loot window closing unexpectedly and hardened automatic transitions back to Group Loot. [Upstream fix](https://github.com/prodigeomix/RollFor/commit/ddd281d)
