# RollFor

[![ClassicAPI](https://img.shields.io/badge/ClassicAPI-Optional-yellow.svg)](https://github.com/brues-code/ClassicAPI)
[![SuperWoW](https://img.shields.io/badge/SuperWoW-Optional-yellow.svg)](https://github.com/balakethelock/SuperWoW)

RollFor manages raid loot, soft reserves, and item rolls. Version **4.8.5** targets OctoWoW / TurtleWoW 1.18.1 on the Vanilla 1.12 client and builds on prodigeomix's RollFor 4.8.2.

## What's in this fork

- Show the roll popup for the master looter's Raid Warning item links, including when they use another addon or announce rolls by hand.
- Keep settings labels from overlapping checkboxes and other controls.
- Fixed ClassicAPI minimap clicks and accidental window toggles after dragging the button.
- Fixed main-spec tie-break errors and roll rows spilling outside the popup.
- Reduced roster and soft-reserve processing when group membership stays the same.

See the [full changelog](CHANGELOG.md).

## Features

- Roll for one item or several copies at once, run a raid roll, and handle main-spec, off-spec, and transmog rolls. RollFor ignores extra rolls and prompts tied players to reroll.
- Import soft reserves from Raidres, see reserved items in the loot list, and restrict rolls to the players who reserved them.
- Use automatic Master Loot for bosses and return to Group Loot after looting and rolls finish (never automatically in Blackwing Lair). The award window groups recipients by class and confirms the award.
- Open the winners window to review awards and raid trades. Click a column header to sort, right-click it to filter, or right-click a roll type to change it.
- Show the roll popup to group members using RollFor when the master looter starts a roll. Set it to `Eligible` or `Always` with `/rf config client show-roll`.
- Enable **Show popup for Raid Warnings** on the Client tab or toggle it with `/rf config client raid-warning-popup`. When another master looter links one uncommon-or-better item, the popup opens and tracks MS 100, OS 99, and transmog 98 rolls. It stops accepting rolls after 15 seconds without a valid roll. This option is off by default and works independently of **Show roll popup**.

## Bank and DE buttons (pfUI)

Set a **Banker** or **Disenchanter** in pfUI (right-click a unit) to get one-click award buttons in the roll popup:

- `Bank` appears before rolling and awards the item to the banker.
- `DE` appears after rolling and awards the item to the disenchanter.

A button only appears when that player is online and is a master loot candidate for the item. These awards are recorded and announced like any other.

The buttons follow the quick-award confirmation settings: the confirmation popup is skipped only if **Disable confirmation popup on quick award** is on and, for Bind on Pickup items, **Quick-award BoP without confirmation** is on too.

The buttons are enabled by default. Toggle them with `/rf config pfui-role-buttons` or in `/rfo` under Looting, Quick award.

## Installation

Place the `RollFor` folder in `Interface/AddOns` so that `RollFor.toc` is directly inside it. Enable RollFor on the character selection screen, then use `/rfo` in-game to open its options.

ClassicAPI is supported for minimap clicks. SuperWoW enables optional coin auto-looting through `/rf config superwow-auto-loot-coins`.

## Commands

| Command | Action |
| --- | --- |
| `/rf <item link>` | Start a roll for one item. |
| `/rf 2x<item link>` | Roll for two copies. The two highest rolls win. |
| `/arf <item link>` | Let everyone roll even if the item is soft-reserved. |
| `/rr <item link>` | Start a raid roll for an item in your bags. |
| `/irr <item link>` | Run an instant raid roll for an item in your bags. |
| `/fr` / `/cr` | Finish early or cancel the active roll. |
| `/rfw` or Shift-click the minimap button | Open the winners window. |
| `/rfo` or Ctrl-click the minimap button | Open options. |
| `/rf config help` | List configuration commands. |

Use `/roll 99` for off-spec and `/roll 98` for transmog when those rolls are enabled.

### Common options

| Option | Action |
| --- | --- |
| `/rf config auto-master-loot` | Toggle automatic Master Loot when targeting a boss. |
| `/rf config auto-group-loot` | Toggle the return to Group Loot. |
| `/rf config auto-class-announce` | Include class restrictions in roll announcements. |
| `/rf config auto-tmog` | Toggle whether transmog rolls are suppressed for trash loot. |
| `/rf config loot-frame-cursor` | Position the loot frame at the cursor. |
| `/rf config classic-look` | Toggle the classic appearance. Reload to apply it. |

## Soft-reserve setup

1. Create a raid on [Raidres](https://raidres.fly.dev) and ask players to reserve their items.
2. Lock the raid, choose **RollFor export**, and copy the export data.
3. Open `/sr` or left-click the minimap button, paste the data, and choose **Import**.
4. Use `/src` to check reservations and `/srs` to list reserved items. If a player name is still unmatched, use `/sro` to match it manually.

Hover over the minimap button for details. Green means everyone in the group has a reservation, orange means some are missing, red means the import is stale, and white means there is no import. Reimport after changing reservations, or use `/sr init` to clear the data.

## Demos

- [Master Loot and soft-reserve walkthrough](https://youtu.be/f5nY-CxreIM)
- [Classic appearance](https://youtu.be/G37j5XXBKxs)

## Credits

- **Obszczymucha** created the original RollFor addon.
- **sica42** maintained the fork that introduced features such as the winners and options windows. [sica42/RollFor](https://github.com/sica42/RollFor)
- **prodigeomix** maintained the upstream fork used as the 4.8.2 base. [prodigeomix/RollFor](https://github.com/prodigeomix/RollFor)
- **OEVG** maintained the 4.8.4 fork ported here. [OEVG/RollFor](https://octowow.st/git/OEVG/RollFor)
- **Salahaja** contributed the ClassicAPI minimap click fix. [Salahaja/RollFor](https://github.com/Salahaja/RollFor)
- **FSuhas** created LootBlare, the reference for the Raid Warning trigger. [FSuhas/LootBlare](https://github.com/FSuhas/LootBlare)
- **Itamedruids** built Raidres and its RollFor export. Thanks to the Turtle WoW team, raiders, testers, and bug reporters.
