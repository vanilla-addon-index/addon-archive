# ShaguTweaks — ClassicAPI

[![ClassicAPI](https://img.shields.io/badge/ClassicAPI-Required-purple.svg)](https://github.com/brues-code/ClassicAPI)
[![SuperWoW](https://img.shields.io/badge/SuperWoW-Optional-yellow.svg)](https://github.com/balakethelock/SuperWoW)

English-only fork of [Dusk/ShaguTweaks-ClassicAPI](https://octowow.st/git/Dusk/ShaguTweaks-ClassicAPI), based on [ShaguTweaks](https://github.com/shagu/ShaguTweaks), for the **Turtle WoW-like servers**. 

The goal of ShaguTweaks is to be non-intrusive to the default appearance, but also giving the user the choice to change additional settings if desired.
Focused on stability, compatibility, customization, and performance while keeping the original ShaguTweaks experience.

All tweaks are made to the default interface and might not take effect if you already replaced some of the elements with other addons.



**Version 3.13.1.** See the [changelog](CHANGELOG.md) for what changed.

## Requirements

- **[ClassicAPI](https://github.com/brues-code/ClassicAPI) — required.** Install the DLL and restart the client after a DLL update. v1.25.3 or newer is required. The addon checks the loaded DLL version and core APIs before enabling tweaks. See [current integration notes and the historical review](Docs/CLASSICAPI_UPDATES.md). ClassicAPI is the main API layer.
- **[SuperWoW](https://github.com/balakethelock/SuperWoW) — optional and recommended.** ShaguTweaks detects it automatically and uses it to supplement missing enemy cast timing when Enemy Castbars is enabled. Complete ClassicAPI records are used directly without a second cache. See the [cast tracking review](Docs/CAST_TRACKING_REVIEW.md).
- **~~[ShaguTweaks Extras ClassicAPI](https://octowow.st/git/Dusk/ShaguTweaks-Extras-ClassicAPI)~~ — no longer used.** Its modules are built in since 3.7 (see [Docs/EXTRAS_MERGE.md](Docs/EXTRAS_MERGE.md)). Disable or remove it; while it is enabled, its copies replace the built-in ones.

## Installation

1. Install **ClassicAPI**.
2. Optionally install **SuperWoW**.
3. Rename the addon folder to `ShaguTweaks`.
4. Copy it to `World of Warcraft\Interface\AddOns\ShaguTweaks`.
5. Restart the game.

Settings: **Esc → ShaguTweaks**.

## Screenshots

These use the Bronze UI Palette.

**Settings window.** Pick a category on the left, or search every option.

![Settings window open on the Interface category](screenshots/settings-window.png)

**Movable Interface.** Hold **Ctrl+Shift+Alt** to drag frames, action bars and cast bars.

![Whole screen with the movable frames unlocked](screenshots/movable-interface.jpg)

**Player Auras** in test mode, with buffs above and debuffs below.

![Player buffs and debuffs with timers and stack counts](screenshots/player-auras.png)

**Target Auras** in test mode, around the target frame.

![Target frame with buffs above and debuffs below](screenshots/target-auras.png)

**Animated portraits.** Unit Frame Portrait Style set to **Animated**.

![Target frame cycling through targets with moving 3D portraits](screenshots/animated-portraits.gif)

**World map** with the Transports panel from the OctoBus addon.

![World map of The Barrens with the Transports panel](screenshots/world-map.jpg)

## What's different in this fork

This is what the fork adds or changes compared with [Dusk's version](https://octowow.st/git/Dusk/ShaguTweaks-ClassicAPI). Most additions are off by default. See [Modules](#modules) for every option and how to use it, and the [changelog](CHANGELOG.md) for when it arrived.

**Settings and look**

- A new settings window with categories and a search box, under **Esc → ShaguTweaks**.
- **UI Palette** recolors the interface in Dark or Bronze, and **UI Border** sets the border color separately. Both also cover many supported addons.
- **Movable Interface** moves unit frames, the minimap, buffs and loot rolls with **Ctrl+Shift+Alt**. Cast bars and most of the new frames below move the same way.
- **Modern Class Colors** adds the modern class palette and bar textures.

**Unit frames**

- **Player Auras** replaces your buff, debuff and weapon enchant icons. It can collapse buffs behind one icon, show group buffs you are missing and cancel unwanted ones. It takes the place of VCB.
- **Target Auras** shows up to 32 buffs and 16 debuffs on the target frame, with countdowns and casters. It takes the place of TargetFrameBuff.
- **Target Threat Percent** shows how close you are to pulling aggro above the target's name, using data from ShaguDPS.
- **Focus Frame** is a smaller copy of the target frame for your `/focus`.
- **Personal Resource Display** adds separate health and power bars that you can move and resize. **Hide Player Frame Resources** removes the original ones.
- **Healing Predictions** shows incoming heals on health bars.
- **Big Health**, class colors and portraits each have more choices, and **Hide Pet Unit Frame** is new.

**Cast bars and timers**

- **Swing Timer** and **Wand Timer** follow the server's real attack timers. The wand timer also covers Auto Shot.
- Your cast bar and **Enemy Castbars** can be moved, and share the **Castbar/Swing Timer Style** option with the swing timers.
- **Loss of Control Alert** shows what is stopping you and for how long. **Totem Timers** does the same for a Shaman's totems.

**Action bars**

- **Action Bar 6** and **Action Bar 7** add 24 slots with their own key bindings.
- **Proc & Reactive Spell Highlights** makes buttons glow when a proc or reactive spell is ready. **Cast Progress** fills the icon while you cast.
- **Reduced Action Bar Size** lets you move and snap the bars. **Hold to Unlock Action Bars** lets you drag buttons while the bars are locked.

**Map and minimap**

- The world map adds **Magnify** zoom, **World Map Notes** with pins and drawings, **Level Range**, zone crossing arrows and **World Map Transports** for OctoBus.
- **Addon Button Panel** collects minimap buttons in a drawer, and **Farm Mode** opens a large gathering minimap.

**Loot, chat and tooltips**

- **Loot History** lists recent group rolls and winners, and **Improved Roll Frames** counts the votes.
- **Item Rarity Borders** also cover the bank, mail attachments, trade and loot rolls.
- **Chat Copy** opens recent chat as text you can copy, and **Name Suggestions** helps fill in player names.
- **Equip Compare** uses the game's own item comparison, with stat differences.

**Under the hood**

- Most of Dusk's ShaguTweaks Extras modules are built in. See [where each one went and what was left out](Docs/EXTRAS_MERGE.md).
- Built on ClassicAPI's native events and timers, with less work per frame. The saved player cache is limited to 10,000 players. See [Docs/PERFORMANCE.md](Docs/PERFORMANCE.md).
- Nameplate options, Auto Dismount, AoE Loot and Debuff Timer were removed because ClassicAPI, Target Auras or dedicated addons cover them. See [the replacements](Docs/EXTRAS_MERGE.md#removed-later).
- English only.

## ClassicAPI integration

ClassicAPI backs casts, auras, items and unit data: native cooldown support, filtered unit events, corrected chat identity/payload handling, and reduced duplicate player-cache records when native persistence is already enabled.

Modules that use ClassicAPI directly:

- Range Color
- Chat Tweaks
- Equip Compare
- Free Slot Count
- Improved Castbar
- Item Rarity Borders
- Item Rarity Glows
- Loot History
- Real Health Numbers
- No Toggle Auto-Attack
- Sell Junk
- Skip Gossip Text
- Swing Timer
- Wand Timer
- Loss of Control Alert
- Totem Timers
- Enemy Castbars
- Player Auras
- Target Auras
- Tooltip Details
- World Map Window
- Buy Em All
- Macro Icons and Macro Tweaks
- Minimap Framerate & Latency
- Reagent Counter
- World Map Reveal
- Show Bags and Show Micro Buttons

Other modules can also benefit indirectly from ClassicAPI through shared ShaguTweaks libraries and caches. Per-version notes are in [Docs/CLASSICAPI_UPDATES.md](Docs/CLASSICAPI_UPDATES.md).

## Modules

Names match the in-game options list. Modules marked *(off)* are disabled until you enable them.

### Action Bar

- Auto Stance (enters a required stance/form; to cast Moonfire from Cat Form, enable ClassicAPI Auto Cancel Form instead)
- Range Color *(Disabled by default)* offers Disabled, Faded, Red, and Dark Red for native and extra bars. Dark Red uses the original muted icon tint.
- Cooldown Numbers
- **Cast Progress** (off) fills the spell icon from left to right during casts and channels. Requires ClassicAPI cast timers.
- **Proc & Reactive Spell Highlights** *(off)* adds pale blue glows for supported spells and macros on native and extra bars. Abilities such as Overpower can glow before you switch stance.
- **Action Bar 6** and **Action Bar 7** *(off)* add a horizontal and a vertical bar with 12 slots each. Drop spells, items or saved macros onto them, and drop an action outside the bars or Shift+right-click it to remove it. Empty slots follow **Always Show ActionBars**. Bind the buttons in the game's Key Bindings menu. With Reduced Action Bar Size enabled, hold Ctrl+Shift+Alt to move either bar and snap it to a native row or column.
- **Hold to Unlock Action Bars** offers Disabled, Hold Shift (default), Hold Ctrl and Hold Alt. Hold the key to drag a button while the bars are locked.
- **Gryphons** offers **Default**, **Dragonflight**, and **Hidden**.
- No Toggle Auto-Attack
- Reduced Action Bar Size *(off)*
- Show Bags *(off, requires Reduced Action Bar Size)*
- Show Micro Buttons *(off, requires Reduced Action Bar Size)*
- Reagent Counter *(off)*
- Hide Macro Text *(off)*
- Mouseover Right *(off)*
- Mouseover Right 2 *(off)*
- Center Vertical Actionbar *(off)*
- Floating Actionbar *(off)*

### Unit Frames

- Focus Frame *(off)* shows the unit pinned by `/focus` in a smaller copy of the default target frame, with portrait, level, elite/rare border and a name bar that follows Unit Frame Class Colors. Left-click to target it or right-click to clear it. With Movable Interface enabled, hold Ctrl+Shift+Alt to drag it or right-click to reset its position.
- Unit Frame Big Health *(Disabled by default)*
- Unit Frame Class Colors *(Disabled, Name, or Health Bar)*
- Pets Use Owner Class Color *(off)*
- **Unit Frame Portrait Style** offers **Default** (2D), **Animated** (3D), and **Class Icons**. Class Icons uses the standard portrait for NPCs.
- Unit Frame Energy & Mana Tick *(off)*, on the player frame and Personal Resource Display
- **Personal Resource Display** *(off)* adds separate health and power bars. Hold Ctrl+Shift+Alt to drag a bar or resize it with its bottom-right grip; right-click with those keys held to reset it. Positions and sizes are saved per character.
- Personal Resource Display Class Color *(off)*
- **Hide Player Frame Resources** *(off)* hides the original health and power bars, leaving the portrait and name. Hold Ctrl+Shift+Alt to drag the name; right-click with those keys held to reset it. Works with or without Personal Resource Display.
- Hide Player Name *(off, requires Hide Player Frame Resources)*
- **Healing Predictions** *(off)* shows incoming direct heals and the next HoT ticks in green on player and target health bars. It uses Puppeteer's data when available. Otherwise it estimates your heals after seeing them once, and leaves out amounts it doesn't know. See the [estimator review](Docs/HEALING_PREDICTION_REVIEW.md).
- Hide Pet Unit Frame *(off)*
- Unit Frame Abbreviated Names *(off)*
- Real Health Numbers *(off)* shows health and power numbers. It estimates target health when the server only sends a percentage.
- Unit Frame White Numbers *(off, requires Real Health Numbers)*
- **Target Threat Percent** *(off, requires [ShaguDPS](https://octowow.st/git/OEVG/ShaguDPS) 4.6.5 or newer)* shows a small tag above the target's name that goes from green through yellow to red at 100%, where you pull aggro. It works on elites and bosses in a party or raid.
- Enemy Castbars, with a scale slider. Hold Ctrl+Shift+Alt to drag the bar, even without a target; right-click to reset it.

#### Player Auras

- **Player Auras** *(off)* replaces your buff, debuff and weapon enchant icons. Right-click a buff to cancel it. Hold Shift over a buff to see who nearby is missing it. Hold Ctrl+Shift+Alt to drag a group; right-click with those keys held to reset it.
- Player Auras Countdown Text, with size and warning sliders, and Countdown Inside *(off)*
- Player Auras Flash, Cooldown Sweeps *(off)*, Grow Right *(off)* and Icon Spacing
- Player Auras Test Mode, or `/playerauras test [buffs] [debuffs]`, previews the layout, even before you enable the module.
- **Buffs** and **Debuffs:** Size, per Row
- **Weapon Enchants:** in the buff row or in their own group with their own size
- **Consolidated Buffs** collapses the buffs on your list behind one icon; hover it to see them. The list starts with the group buffs of each class. Shift+right-click a buff to add it or take it out. A buff and its group version, such as Arcane Intellect and Arcane Brilliance, change together. The icon can sit in the buff row or in its own group.
- **Player Buffs Show Missing** adds gray icons for buffs on your list that a nearby group member could give you. Shift+left-click one to whisper that player for the buff, with a link to the spell. For a blessing, a menu lets you choose which one. If it is unknown which Paladin already blessed you, the request goes to raid or party chat.
- **Player Buffs Auto-Cancel** *(on, with an empty list)* cancels the buffs on your list as soon as you get them. Ctrl+right-click a buff to add it, or use **Show List** to see, add and remove buffs. It matches exact names, so add both versions of a buff to cancel both.
- `/playerauras` lists the other commands.

#### Target Auras

- **Target Auras** *(off)* shows up to 32 buffs and 16 debuffs on the target frame (more debuffs use free buff slots), with countdowns, stacks and caster names in tooltips. Hold Ctrl+Shift+Alt to drag the buffs or debuffs; right-click with those keys held to reset them. Buffs sit above the frame by default, so move the frame or the buffs down if it is at the top of the screen.
- Target Auras Countdown Text, with size and warning sliders
- Target Auras Cooldown Sweeps *(off)*
- Target Auras Icon Spacing
- Target Auras Test Mode, or `/targetauras test [buffs] [debuffs]`, shows test auras until you stop it or reload. `/tfb` still works for `test` and `resetpositions`; all other settings are in ShaguTweaks.
- **Buffs:** Highlight Removable, Limit, Size, Mine Size, Resize Mine *(off)*, per Row
- **Debuffs:** Limit, Size, Mine Size, Only Mine *(off)*, Resize Mine *(off)*, per Row

### Nameplate addons

Nameplate Scale, Class Colors and Castbar were removed in 3.8 because enabling them alongside another nameplate addon can cause conflicts. See [the migration guide](Docs/EXTRAS_MERGE.md#nameplate-alternatives) for BlizzNameplatesPlus, UnitPlates and ShaguPlates alternatives.


### Tooltip

- Equip Compare shows your equipped items and stat differences while you hold Shift
- Tooltip Details
- Vendor Values
- **Metric Range** relabels range already printed on English spell and item tooltips. For example, `30 yd range` reads `30 m range`. The number and actual cast range stay the same.
- Cursor Tooltip *(off)*
- **Hide Tooltip in Combat** defaults to **Don't Hide**. **Always Hide** hides tooltips throughout combat. The other choices show them only while you hold Shift, Ctrl, or Alt.

### Chat & Social

- Blue Shaman Class Colors *(off)*
- Chat Tweaks
- Chat Levels *(off)*
- Chat Spam Filter *(off)*
- Social Colors
- Name Suggestions *(off)* suggests player names while you type a command such as `/w` or `/invite`
- Chat Timestamps *(off)*
- Chat Copy *(off)* adds a button on top of the chat buttons (or `/chatcopy`) that opens the last 500 lines of the selected chat window as plain text, ready to copy.
- Enable Text Shadow *(off)*
- Center Text Input Box *(off)*
- Block NPC Spam *(off)*
- World Chat Hider *(off)*

### Minimap & World Map

#### Minimap

- Addon Button Panel *(off)* collects addon launchers into a drawer beside the minimap. Left-click `+` to open the drawer or right-click it for **Release** and **Recollect**. Hover over a row to see its full button name. **Shift+right-click** for dock side, launcher size, collected icon size, icons per row or column, and spacing. Hold **Ctrl+Shift+Alt** and left-drag `+` to move it, or right-click `+` to reset its position. The layout, launcher position, and released buttons are saved across reloads. Enable one minimap collector at a time.
- Minimap Clean *(off)* hides minimap addon buttons and the Addon Button Panel after the cursor leaves their area. Hover over the minimap to show them again.
- Minimap Clock
- **Minimap Darker Backdrops** *(off)* gives the clock, timer, framerate, and latency readouts the Addon Button Panel's background.
- **Minimap Silver Border** *(off)* uses the default tooltip border color for the minimap and its four readouts. Available with the Default UI theme.
- Minimap Square *(off)*
- Minimap Tweaks
- Minimap Scale *(100–250, default 144)*
- Hide Tracking Icon
- Minimap Framerate & Latency *(off)*. With Movable Interface enabled, hold Ctrl+Shift+Alt and drag the clock, framerate, or latency readout to move the row together.

#### World Map

- World Map Class Colors
- World Map Coordinates
- World Map Notes *(off)* saves named pins and drawings per character. Ctrl-right-click to add a note, Ctrl-left-drag a pin to move it, or right-click a pin to edit or delete it. Open Drawing Mode from the note editor. The map toolbar has tool, brush size, and color dropdowns, plus Undo and Delete All for the current map. Inspired by [Cartographer Notes](https://github.com/shagu/Cartographer/blob/master/Modules/Notes.lua).
- Magnify offers **Disabled**, **Pan towards cursor**, and **Pan towards player**. Both zoom modes use the mouse wheel to zoom up to 4× and support left-drag panning. Player mode falls back to the cursor when the player is outside the displayed map. The setting is greyed out while standalone Magnify is loaded.
- World Map Disable Yellow Pulse *(off)* hides the stock pulse around the player position and works independently of Magnify.
- Level Range *(off)* shows zone levels, faction, dungeons, raids and fishing requirements when hovering over zones in the continent view. Open its options with `/lr`. Greyed out while standalone LevelRange is loaded.
- World Map Clean *(off, requires World Map Window)* hides the zoom hint and moves zone titles higher.
- World Map Tweaks *(off)* lets you right-click supported city and instance maps to return to the outdoor zone. It also remembers the last map layout after reload, even with World Map Window disabled.
- World Map Zone Crossings *(off)* shows clickable green arrows to neighboring areas. Existing characters keep their previous arrow visibility when upgrading.
- World Map Transports adds a **Transports** button to the full map and a zeppelin icon to the minimized map. Both toggle [OctoBus](https://github.com/Phridgey/OctoBus) transport timers. Requires OctoBus.
- World Map Window. Drag the title bar to move it, Ctrl+Mousewheel to resize it, or Ctrl+Middle Click to reset its size and opacity. Each layout keeps its own size.
- World Map Reveal

### Loot & Items

- Improved Roll Frames *(off)* shows compact group loot rolls with a countdown and vote counts.
- Loot Cursor
- Loot History (`/loothistory`) lists recent group rolls and their winners. Click an item to see every roll.
- Loot History Auto-Open *(off)* opens and expands the new bind-on-pickup roll. Requires Loot History.
- Loot Quality *(off)* uses the highest item quality present to color the default loot frame and title, or the border and title of RollFor's classic loot window.
- Item Rarity Borders
- Item Rarity Glows *(off)*

### Macro

- Macro Icons adds the older `--showtooltip` and `/pfcast` icon hints. ClassicAPI handles normal macro icons.
- Macro Tweaks keeps macro commands out of chat history and adds `/focus` and `/clearfocus` if they are missing.

### Merchant

- Buy Em All
- Sell Junk

### Interface

- **Movable Interface** (on by default) lets you move unit frames, the minimap, buffs, and the loot roll stack. Hold **Ctrl+Shift+Alt** to drag a frame or loot roll outline. Right-click while unlocked to reset its position. Existing positions carry over.

- **UI Palette** dropdown in the **Interface** category, with **Default**, **Dark** and **Bronze** (Default initially). Select a mode and press Apply to save it and reload the UI. Existing theme selections carry over; old saves with both enabled retain Dark priority. Both themed modes recolor supported addon borders and minimap buttons. Bronze uses WoW: Forever-inspired colors for interface borders, tooltips, and dialogs while retaining default text colors. TrinketMenu keeps its own styling.

- **UI Border** selects the color for tooltips, backdrop borders, and separately drawn trim. Choose **Disabled** to follow UI Palette, or choose **Silver**, **Dark**, **Bronze**, **Gold**, or **Class Based**. Class Based uses your character's original class color. An explicit choice also applies to the minimap and takes precedence over Minimap Silver Border.

Bronze and Dark keep the original NPC quest/gossip parchment, including its torn edges, while styling the outer frame. No stationery overlay is used on those panels.

- **Error Messages:** choose **All Lines** (default), **Single Line**, or **Hide** for gameplay errors such as “Not enough mana.”
- **Castbar/Swing Timer Style** (Classic or Tooltip) sets the border of your cast bar, Enemy Castbars, Swing Timer and Wand Timer. Tooltip is the thin border that tooltips have.
- **Modern Class Colors** (off) uses the modern class palette and bar textures in unit frames and tooltips.
- Loss of Control Alert *(off)* shows a large icon and countdown when you are stunned, feared, silenced, rooted, disarmed or locked out of a spell school. Hold Ctrl+Shift+Alt to move it; right-click to reset it.
- Totem Timers *(off, Shaman)* shows an icon with the time left for each totem. Left-click one to target the totem. Hold Ctrl+Shift+Alt to move them; right-click to reset them.
- Farm Mode *(off)* opens a larger gathering minimap with `/farm` or `/farmmod`. Left-drag to move it, scroll to zoom, Ctrl+scroll to resize, and Shift+scroll to change terrain opacity. Use **Lock** beside the close button to prevent accidental dragging. Use the command again or close the map to restore the regular minimap.
- Improved Castbar *(off)*
- Cast-bar movement is built in. Hold Ctrl+Shift+Alt to drag it and right-click to reset.
- Swing Timer *(off)* shows main-hand and off-hand bars above the cast bar. The main-hand bar changes color for a queued Heroic Strike, Cleave or Maul, and bars turn gray while the target is out of reach. Hold Ctrl+Shift+Alt to move each bar; right-click one to reset it.
- Wand Timer *(off)* also times Auto Shot. It turns red during the last half second, when moving would cancel the shot.
- XP Bar Text (current/needed XP, percentage and rested bonus on hover)

### General

- Free Slot Count
- **Client Mods** shows the detected **ClassicAPI** and **SuperWoW** versions. SuperWoW compatibility activates automatically.
- **Lua Errors** offers **Print to Chat** (default), **Error Window or BugSack**, and **Hide Errors**. The window option uses ClassicAPI's error window or an installed compatible BugGrabber and BugSack setup.
- Turtle WoW Compatibility
- Skip Gossip Text *(off)*

## Removed / integrated modules

The following original ShaguTweaks modules are not included as standalone modules because their functionality is either integrated elsewhere or no longer required:

- **Chat Links** → integrated into **Chat Tweaks**
- **Movable Unit Frames Extended** → integrated into **Movable Interface**
- **ShaguTweaks Extras ClassicAPI** → its modules are built in, except Raid Frames, Bag Item Click, Bag Search Bar and Auction Alt-Buy

## Project identity & licensing

This is an independent community project. Compatibility with **World of Warcraft**, **Turtle WoW-like environments**, **ClassicAPI**, **SuperWoW**, or other referenced projects does not imply affiliation, endorsement, sponsorship, or ownership by their respective rights holders or maintainers.

**World of Warcraft** and **Blizzard Entertainment** names, marks, and game assets remain the property of their respective rights holders.

For detailed provenance and licensing information, see:

- [CHANGELOG.md](CHANGELOG.md)
- [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)
- [PROJECT_IDENTITY.md](PROJECT_IDENTITY.md)
- [Docs/ASSET_PROVENANCE.md](Docs/ASSET_PROVENANCE.md)
- [Docs/MODERN_MANA.md](Docs/MODERN_MANA.md)
- [Docs/PERFORMANCE.md](Docs/PERFORMANCE.md) — player cache limits and other performance notes
- [Docs/UPSTREAM_README.md](Docs/UPSTREAM_README.md) — the Dusk fork's README, kept for reference
- [LICENSES/](LICENSES)

## Credits

Original addon and modules by **Shagu**.

Additional maintenance and Turtle WoW work by **paokkerkir**.

Built on [ClassicAPI](https://github.com/brues-code/ClassicAPI) by **brues-code**.

ClassicAPI compatibility fork maintained by **Dusk-92**, with bug reports from **Jesper_92**.

Additional code and ideas from **[pfUI](https://github.com/brues-code/pfUI)** and **zUI**.

Bronze frame and minimap tint values from **Bodify**'s [BetterBlizzFrames](https://github.com/Bodify/BetterBlizzFrames/blob/0668d398e7eaa4c0d40ad5c473a3ec3b077ddb53/forever/modules/camelotFrames.lua#L177-L183).

Extras modules from **Dusk-92**'s ShaguTweaks-Extras-ClassicAPI, a fork of **paokkerkir**'s ShaguTweaks-extras (MIT, Shagu).

Swing Timer, Wand Timer and Loot History ported from **[brues-code/pfUI](https://github.com/brues-code/pfUI)** (MIT, Shagu and contributors).

Map zoom and panning adapted from [Magnify](https://github.com/paokkerkir/Magnify) by **lookino** and **paokkerkir**.

Level Range adapted from [LevelRange-Octo](https://octowow.st/git/Dusk/LevelRange-Octo), maintained by **Dusk-92** and based on **Philip Hughes (Bull3t)**'s LevelRange with contributions from **Tenyar97, rado-boy, blehz, rafacc87, Diginfotek, and Spartelfant**.

Player Auras takes its feature set from **VCB** by **Shino** ([original repository](https://github.com/Loogosh/VCB)). The code is new.

Target Auras is based on [TargetFrameBuff](https://www.curseforge.com/wow/addons/project-949) by **LumpN**. Its personal aura sizes were inspired by **Spith**'s [CataTargetAuras](https://github.com/Otari98/CataTargetAuras).

Extended Movable Unit Frames support and several of the Extras modules adapted from **TokensWorth/ShaguTweaks-mods**, originally released under MIT by **GryllsAddons**. See `THIRD_PARTY_NOTICES.md`.

Released under the original **MIT License**.
