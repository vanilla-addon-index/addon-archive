# pfQuest-Octo

[![ClassicAPI](https://img.shields.io/badge/ClassicAPI-Required-purple.svg)](https://github.com/brues-code/ClassicAPI)

<img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/mode.png" alt="Original pfQuest mode selector" width="25%" align="right">

pfQuest-Octo is a quest helper and in-game database browser for **OctoWoW 1.18.1** on the **English (enUS)** client. It bundles **pfQuest** and **pfQuest-turtle**, with Vanilla, Turtle, and OctoWoW quest data. The addon marks NPCs, objectives, and turn-ins on the world map and minimap, and lets you search for quests, items, creatures, and objects in game.

## Downloads

Install [ClassicAPI](https://github.com/brues-code/ClassicAPI/releases) before launching the game.

### GitAddonsManager

Add the [pfQuest-Octo repository](https://octowow.st/git/OEVG/pfQuest-Octo) to [Dusk’s GitAddonsManager](https://octowow.st/git/Dusk/GitAddonsManager). One repository contains both addon folders. 

### Manual installation

1. Download the [repository ZIP](https://octowow.st/git/OEVG/pfQuest-Octo/archive/main.zip) and extract it.
2. Copy both `pfQuest` and `pfQuest-turtle` into `Interface/AddOns`, keeping those folder names.
3. Restart WoW and enable both addons.

When switching from another pfQuest edition, replace both addon folders and keep your character settings in `WTF`.

## Controls

- **Click** a world-map pin to cycle its color.
- **Shift-click** a quest giver pin to remove it from the map and mark its quest as done.
- **Ctrl** temporarily hides clusters on the world map or hides nodes while hovering the minimap.
- **Shift-drag** the minimap button or the navigation arrow to move it.

## Addon memory usage

pfQuest and pfQuest-turtle ship about ~39 MiB of English Lua database files covering known spawns, objects, items, and quests. The addons load this data at login and keep most of it in memory while enabled. Actual Lua memory use can differ from the file size and can change during play. I personally disable both addons in large raids like MC, BWL, AQ40, and Naxx to reduce the client’s Lua memory footprint.

If the client reports a script memory limit, raise it from the character selection screen’s **AddOns** panel, or set **Script Memory** to `0` for no limit.

## Map & Minimap Nodes

<img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/arrow.jpg" alt="Upstream navigation arrow" width="35%"> <img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/minimap-nodes.png" alt="Upstream minimap pins" width="59%">

<img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/map-quests.png" alt="Upstream quest pins on the world map" width="55%"> <img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/map-spawnpoints.png" alt="Upstream spawn locations on the world map" width="39%">

Quest givers, objectives, turn-ins, gathering nodes, and other points of interest appear on the map. The route and arrow can guide you toward active objectives. Open `/db config` to adjust minimap refresh, continent pins, exploration filters, and quest level filters.

The ClassicAPI integration reads map names and dimensions, coordinate transforms, flight paths, area triggers, and race and class data from the client. Quest availability also accounts for mutually exclusive offers, repeatable quests, and profession rank requirements where the data provides them.

## Auto-Tracking

<img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/map-autotrack.png" alt="Upstream world-map auto-tracking menu" width="30%" align="right">

Choose a mode from the world map’s tracking menu.

| Mode | Behavior |
| --- | --- |
| **All Quests** | Automatically tracks quests in your log. |
| **Tracked Quests** | Automatically tracks quests you’ve marked for tracking. |
| **Manual Selection** | Displays the quests you add with **Show** in the quest log. |
| **Hide Quests** | Stops automatic quest tracking and hides available quest givers. |
| **Current Zone** | Focuses automatic tracking on the zone your character is in. |

## Database Browser

<img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/browser-spawn.png" alt="Upstream spawn search tab" width="30%"> <img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/browser-quests.png" alt="Upstream quest search tab" width="30%"> <img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/browser-items.png" alt="Upstream item search tab" width="33%">

Click the pfQuest minimap button or enter `/db show` to search the quest, item, creature, and object database. Save frequently used results as favorites or place their locations on the map.

## Quest Log Integration

<img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/questlink.png" alt="Upstream quest link and tooltip" width="38%"> <img src="https://raw.githubusercontent.com/shagu/ShaguAddons/master/_img/pfQuest/questlog-integration.png" alt="Upstream quest-log buttons" width="48%">

![OctoWoW quest log with the pfQuest controls and tinted parchment](docs/screenshots/quest-log.png)

- **Quest links.** Shift-click a quest in the log to link it in chat when quest linking is enabled.
- **Quest log buttons.** Use **Show** or **Hide** to control an individual quest’s pins. Use the **[?]** button to copy its OctoWoW database URL.
- **Quest tracker.** Click a quest to expand or collapse its objectives, or right-click it to open its quest-log entry.

## Turtle Companion Features

**OctoWoW Purple Tint**

<img src="docs/screenshots/map-quest-tints.png" alt="OctoWoW quest pins with yellow and purple detail" width="151"> <img src="docs/screenshots/quest-tooltip.png" alt="OctoWoW quest tooltip with a purple title" width="329">

**Light green tint**

<img src="docs/screenshots/map-quest-tints-green.png" alt="OctoWoW world-map quest pins with yellow and green detail" width="146"> <img src="docs/screenshots/quest-tooltip-green.png" alt="OctoWoW quest tooltip with green titles" width="330">

![OctoWoW Features tab with Turtle tint and reward options](docs/screenshots/features-settings.png)

- Turtle and OctoWoW quest data, item-start locations, tree tracking, nameplate objective icons, and the rare-loot window.
- Quest objective announcements, party progress sharing, optional party objective markers, and quest automation.
- **Turtle Quests Tint.** Toggle parchment, map icon, and tooltip title tinting separately under **Features**. Enabled tints use light green by default. **OctoWoW Purple Tint** switches them to light purple. Accepted quests use a stronger tooltip title shade.
- **Estimated Quest Rewards.** Show estimated XP in the quest log and quest-giver dialog. Estimates account for character level and use fallback data where an exact XP record is unavailable. On compatible ClassicAPI versions, the companion reads the exact quest ID from the open dialog.

![Green-tinted quest parchment showing Estimated XP below the rewards](docs/screenshots/quest-log-green-xp.png)

## Questing Settings

![OctoWoW Questing tab with tracker, nameplate, and announcement options](docs/screenshots/questing-settings.png)

## Chat Commands

| Command | Action |
| --- | --- |
| `/db show` | Open the database browser |
| `/db config` | Open settings |
| `/db tracker` | Toggle the quest tracker |
| `/db journal` | Open quest history |
| `/db flights` | Toggle live flight-master markers |
| `/db herbs`, `/db mines` | Track gathering nodes |
| `/db clean` | Clear database search pins |
| `/db query` | Import completed quests from the server |
| `/db scan` | Look up custom item IDs and names |
| `/db perf login`, `/db perf report` | Show startup or handler timings |

Use `/db perf on` to enable handler profiling and `/db perf off` to stop it.

## Changelog & Credits

See the [changelog](CHANGELOG.md) for the fork’s changes. When reporting a missing or misplaced marker, include the quest ID or title, faction and level, zone and coordinates, and whether it affects an offer, objective, or turn-in.

Based on [Shagu’s pfQuest](https://github.com/shagu/pfQuest), [brues-code’s ClassicAPI fork](https://github.com/brues-code/pfQuest), and [Rivi’s Turtle companion](https://github.com/rivi-s/pfQuest-turtle). Map changes draw on [The Kludge Bureau and paokkerkir](https://github.com/The-Kludge-Bureau/pfQuest), and performance improvements draw on [Hapto](https://octowow.st/git/Hapto/pfQuest). The Vanilla data is based on [VMaNGOS](https://github.com/vmangos).

Reward estimation was adapted from [OctoQuestRewards](https://octowow.st/git/John-The-Baptist/OctoQuestRewards). The quest icon fade was inspired by [ForeverQuestTint](https://www.curseforge.com/wow/addons/forever-quest-tint).

Thanks to Salahaja for identifying additional OctoWoW quests and for the Hexxer’s Ward drop-source and Deadwind Pass pin corrections. [pfQuest-octo-plus](https://github.com/Salahaja/pfQuest-octo-plus)

See the license notices for [pfQuest](pfQuest/LICENSE), [pfQuest-turtle](pfQuest-turtle/LICENSE), and [Estimated Quest Rewards](pfQuest-turtle/quest-rewards/LICENSE).
