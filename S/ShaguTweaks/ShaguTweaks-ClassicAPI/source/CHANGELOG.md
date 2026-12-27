# Changelog

Changes in OEVG/ShaguTweaks-ClassicAPI, newest first. Entries summarize released behavior; development iterations and test notes belong in `Docs/` and `tests/`.

Based on [Dusk/ShaguTweaks-ClassicAPI](https://octowow.st/git/Dusk/ShaguTweaks-ClassicAPI) at `4391564` (2026-09-08). Earlier history is available upstream.

## 3.13.1 — 2026-12-23 — Target Threat Percent and less memory use

- New **Target Threat Percent** option (Unit Frames, off by default): a small tag above the target's name shows how close you are to pulling aggro, from green through yellow to red at 100%. It works on elites and bosses in a party or raid and needs [ShaguDPS](https://octowow.st/git/OEVG/ShaguDPS) 4.6.5 or newer; without it the option is grayed out. While it is on, **Target Auras** buffs you haven't dragged sit slightly higher to make room.
- **Action Bars 6 and 7** no longer create garbage on every cooldown and power change.
- **Chat Copy** cleans up chat lines only when you open its window, and **Chat Timestamps** formats the time once per second instead of once per line.
- **Player Buffs Show Missing** no longer rebuilds its member list and rescans your buffs when nobody nearby has changed.
- **Proc & Reactive Spell Highlights** checks only reactive spells and macros when your power, health or target changes, instead of every button.
- **Item Rarity Borders** and **Glows** no longer search 25,818 item IDs each time the Enchanting window updates. Enchanted Thorium now shows its rarity color there too.

## 3.13 — 2026-12-22 — Player Auras

- New **Player Auras** module (off by default) with its own settings page under **Unit Frames**. It replaces your buff, debuff and weapon enchant icons with groups you can size, space and drag, and adds countdowns, optional cooldown sweeps and caster names in tooltips. Hold Shift over a buff to see who nearby is missing it. It replaces the separate VCB addon.
- **Consolidated Buffs** collapses the buffs on your list behind one icon. The list starts with the group buffs of each class. A buff and its group version are added or removed together.
- **Player Buffs Show Missing** adds gray icons for buffs on your list that a nearby group member could give you. Shift+left-click one to ask for it by whisper, with a link to the spell. When it is unknown which Paladin still owes you a blessing, the request goes to raid or party chat.
- **Player Buffs Auto-Cancel** cancels the buffs on your list as soon as you get them. **Show List** opens a window to see, add and remove them.
- **Player Auras Test Mode** or `/playerauras test` previews the layout, even before you enable the module.
- VCB's lists and some of its settings are copied once per character while that addon is still enabled. See the upgrade note in [EXTRAS_MERGE.md](Docs/EXTRAS_MERGE.md).
- **Target Auras:** test mode is now a **Start Test** button instead of a checkbox and starts with the changes you haven't applied yet.
- **Target Auras:** fix cooldown sweeps that stood still when an aura had more time left than its normal duration, and sweeps that disappeared while you dragged the icons.

## 3.12.1 — 2026-12-20 — World Map player arrow

- Fix the player arrow missing from the World Map with **Magnify** on, which could last until a client restart.
- **Magnify** no longer keeps its zoom when you close and reopen the map.

## 3.12 — 2026-12-18 — Target Auras

- New **Target Auras** module (off by default) with its own settings page under **Unit Frames**. It shows up to 32 buffs and 16 debuffs on the target frame (more debuffs use free buff slots), with countdowns, stacks, debuff-type borders, optional cooldown sweeps, and caster names in tooltips. It replaces the separate TargetFrameBuff addon.
- Set the size, limit, row length and spacing of target buffs and debuffs, give your own a different size, or show only your own debuffs. Hold Ctrl+Shift+Alt to drag the buffs or debuffs; right-click with those keys held to reset them.
- Target Auras settings show their effect before you click Apply, and Cancel undoes them. **Target Auras Test Mode** or `/targetauras test` fills the frame with test auras.
- TargetFrameBuff settings are copied once per character while that addon is still enabled. See the upgrade note in [EXTRAS_MERGE.md](Docs/EXTRAS_MERGE.md).
- **Enemy Castbars** moves below the target's aura icons when Target Auras is on, whatever their size, row length or position, unless you placed the bar yourself. The new **Enemy Castbars Scale** slider sets its size from 50% to 200%.
- New **Castbar/Swing Timer Style** option under Interface for your cast bar, Enemy Castbars, Swing Timer and Wand Timer. **Classic** (default) uses the standard cast bar border, now also on Enemy Castbars. **Tooltip** uses the thin tooltip border Enemy Castbars had before.
- **Swing Timer** and **Wand Timer** no longer leave the spark stuck at the right edge after you preview an idle bar with Ctrl+Shift+Alt.

## 3.11.5 — 2026-12-17 — ClassicAPI 1.25.3 required

- New **Chat Copy** module (Chat & Social, off by default): a button beside the chat scroll buttons opens a window with the recent chat history (last 500 lines per chat window) to select and copy. `/chatcopy` does the same.
- **Focus Frame** now looks like a smaller copy of the default target frame: portrait, name bar, level or skull, and elite/rare borders. Its name bar follows the class color "Name" option.
- Show macro names on Action Bars 6 and 7. **Hide Macro Text** hides them there too.
- **Requires ClassicAPI 1.25.3 or newer.** Update the ClassicAPI DLL, then fully restart the client. Older versions show a chat message and ShaguTweaks stays off. See the upgrade note in [EXTRAS_MERGE.md](Docs/EXTRAS_MERGE.md).
- Castbars, Swing Timer, Energy/Mana Tick, Loss of Control, Totem Timers, Range Color, Class Portraits, Focus Frame, Improved Roll Frames, Item Colors and the frame movers now use only ClassicAPI's native events and timers. Their Lua polling fallbacks for older ClassicAPI versions are removed.
- Remove compatibility code for older ClassicAPI versions: version checks, roster/modifier/key-state fallbacks, the legacy Macro Icons scanner and the Macro Tweaks `#showtooltip` chat filter (ClassicAPI handles both).

## 3.11.4 — 2026-12-09 — Cast Progress and combat tooltip fixes

- Add optional **Cast Progress** under Action Bar. A left-to-right fill shows casts and channels on native and extra action buttons.
- Add **Dark Red** to **Range Color**, using the original muted red icon tint.
- Reduce tooltip flicker when switching hover targets with **Hide Tooltip in Combat** enabled.

## 3.11.3 — 2026-12-08 — Interface movement and performance fixes

- Let ClassicAPI color chat senders while Social Colors styles player links in the message body. Add optional **Name Suggestions** for the chat input.
- Combine the unit-frame and loot-frame movers under **Movable Interface**. Ctrl+Shift+Alt lets you drag the minimap clock, FPS, or latency display to move the three together.
- **Show Bags** and **Show Micro Buttons** now require **Reduced Action Bar Size** and use the shared movement shortcut. Improve mouseover hiding and reveal bounds for the two right action bars.
- Preserve the newest 10,000 cached player records when timestamps tie. Keep accented initials intact when abbreviating long unit names.
- Batch range queries on Action Bars 6 and 7, skip repeated formatting of stationary map coordinates, and avoid scanning the SuperWoW remote cast cache on every insertion.
- Refresh Minimap Clean when panel buttons are collected or released and detect replacements with the same child count. Remove a redundant Sell Junk button texture assignment.

## 3.11.2 — 2026-12-07 — World Map Notes and UI Palette

- Add **World Map Notes** with per-character pins, four icons, and Ctrl-drag repositioning. Drawing Mode adds a freehand brush, three shapes, ten colors, three brush sizes, Undo, and Delete All for the current map.
- Rename **UI Recolor** to **UI Palette**. Add **UI Border** for independently styling borders, including unit frames, minimap elements, and supported addon widgets.
- Split **World Map Zone Crossings** and **World Map Disable Yellow Pulse** into separate settings. Magnify can pan towards the cursor or player.
- Give **Range Color** Disabled, Faded, and Red choices. Update native buttons by slot and share duplicate range queries across Action Bars 6 and 7.
- Match stock tooltip placement on Action Bars 6 and 7, show active-state feedback for casts, auto-attack, and Shoot, and color keybind text red for out-of-range actions.

## 3.11.1 — 2026-12-07 — Bronze Recolor and Fixes

- Rename the Interface selector to **UI Recolor** and its themes to **Dark** and **Bronze**. Existing selections carry over.
- Use BetterBlizzFrames' WoW: Forever-inspired Bronze tints for interface borders and minimap rims.
- Match the framerate and latency borders to the clock and timer in each recolor mode.
- Apply the active border color to the Improved Castbar spell icon while preserving its artwork.
- Fix the invalid inventory slot error during item moves. Stock bank rarity borders now look up the purchased bag slots directly and skip updates while the bank is closed.
- Skip Magnify's native world map update until both map center coordinates are available, preventing a Lua error during layout changes.

## 3.11.0 — 2026-12-06 — Settings Overhaul

- Open **ShaguTweaks Options** through **Esc → ShaguTweaks**. The window has one ShaguTweaks tab, a vertical category list, a settings pane, and search across all categories.
- Use ClassicAPI's window frame, tab, search box, checkboxes, and slim scrollbar when available. The UI theme selector in the Interface category uses ClassicAPI's dropdown with stepper buttons.
- Use ClassicAPI's settings backgrounds, category highlights, heading fonts, and divider art. The horizontal and vertical dividers follow the selected UI recolor.
- Add **Error Messages** to Interface with All Lines as the default, and **Lua Errors** to General with Print to Chat as the default. Carry Smaller Error Frame over to Single Line and the old Hide Errors setting over to Lua Errors.
- Rename **Loot** to **Loot & Items** and **Tooltip & Items** to **Tooltip**. Move Item Rarity Borders and Glows to Loot & Items, Free Slot Count to Interface, and Sell Junk to Merchant.
- Add a **Hide Tooltip in Combat** dropdown with Don't Hide, Always Hide, Hold Shift to Show, Hold Ctrl to Show, and Hold Alt to Show. Existing enabled settings become Hold Shift to Show.
- Rename **Hold Shift to Unlock Action Bars** to **Hold to Unlock Action Bars** and add Disabled, Hold Shift, Hold Ctrl, and Hold Alt choices.
- Move Improved Castbar, Swing Timer, Wand Timer, and Farm Mode to Interface.
- Show setting descriptions when hovering over dropdown rows and controls.
- Split the Minimap & World Map settings pane into Minimap and World Map sections.
- Standardize World Map option names and rename Reveal World Map to World Map Reveal while retaining saved choices.
- Standardize Minimap option names and replace Minimap Enlarged with a 100–250 Minimap Scale slider using ClassicAPI's stepper style. Carry the previous enlarged size forward. Slider range inspired by [paokkerkir's ShaguTweaks fork](https://github.com/paokkerkir/ShaguTweaks/commit/7282170c6f6a27f4e02c5798fb7bb7f8038155c1).
- Combine the two Big Health toggles into **Unit Frame Big Health** with Disabled, Target, Player, and Both. Preserve existing choices.
- Rename **Moveable Loot Frames** to **Movable Loot Frames** and carry over the saved setting.
- Apply Modern Class Colors artwork to standard name bars and remove Golden UI's custom NPC target name bar.
- Add Disabled, Name, and Health Bar choices to Unit Frame Class Colors. Previously enabled settings become Name.
- Rename White Unit Frame Numbers to Unit Frame White Numbers, move Modern Class Colors to Interface, and remove Player's Name No Class Color.
- Give Personal Resource Display independent bar sizes and a Personal Resource Display Class Color setting for its health bar.
- Add **Unit Frame Portrait Style** with Default, Animated, and Class Icons. Existing Class Portraits settings carry over to Class Icons.
- Give animated portraits a black circular background with a rounded model edge, and hide the 2D portrait while the model is active.
- Combine the action bar Gryphons settings into a dropdown with Default, Dragonflight, and Hidden.
- Detect SuperWoW automatically and show the ClassicAPI and SuperWoW versions under General → Client Mods.
- Remove the DragonflightUI-Reforged settings bridge.
- Add Minimap Darker Backdrops for the clock, timer, framerate, and latency readouts.
- Add Minimap Silver Border for the minimap and its readouts in the Default UI theme.
- Match extra action bar slot artwork to the native grid in Default UI, and recolor the ActionBarProfiles minimap rim without tinting the icon.
- Show item rarity borders on equipped bags in the stock bank, inspired by [Otari98's ShaguTweaks fork](https://github.com/Otari98/ShaguTweaks/commit/27a5272a11f9a64dece1a5f761e91c078003b4f5).
- Keep the Addon Button Panel at its regular minimap position while Farm Mode is active.
- Put Interface directly below General in the settings sidebar.

## 3.10.4 — 2026-12-05 — Interface recolor and map fixes

- Apply Golden UI's brown title-bar tint to the Macro window.
- Preserve the original bottom-corner background fills in ClassicAPI's AddOn Options window when either UI recolor is active.
- Keep the native player arrow inside the visible world map while zooming or panning with Magnify.

## 3.10.3 — 2026-12-03 — Loot Rolls and Interface QoL

- Hotfix Improved Roll Frames to queue rolls when all four slots are occupied and show the next active roll with its remaining time when a slot opens.
- Use the default game font and ClassicAPI's native countdown where available. Keep LazyPig's green-item roll shortcut working with Improved Roll Frames.
- Size the improved roll frame to 350 × 24 UI units, align its 20-unit Need, Greed, and Pass icons, and keep the larger item icon to the left of the bar.
- Use the selected UI recolor for improved roll frame borders. Keep the countdown fill in the item rarity color and use it for the icon border when Item Rarity Borders is enabled.
- Inset the countdown fill so it clears the rounded roll frame border.
- Add **Moveable Loot Frames** under Loot. Hold Ctrl+Shift+Alt to show all four positions and drag an outline to move the stack. Right-click an outline to reset the active layout.
- Match the improved roll item icon's drag outline to its full border and position, including on empty rows.
- Match the default loot roll frame borders and artwork to Golden UI or Darkened UI.
- Apply Item Rarity Borders to item icons in the default roll window and in both the default and RollFor loot windows.
- Apply Loot Quality to the outer border, portrait rim, and title of RollFor's classic loot window. Use the stock loot slot bevel for RollFor rarity borders and keep the optional glow and neutral coin artwork.
- Center the Addon Button Panel title above a divider that matches the UI theme and add a shortcut to ClassicAPI's AddOn List.
- Scroll through the Addon Button Panel's Release and Recollect list with the mouse wheel or scrollbar. Use ClassicAPI's AddOn List controls when available.
- Preserve the original colors of the At War icon and Artisan profession rank fill. Tint Artisan's rank bar border to match the selected UI recolor.
- Recolor the minimap rims for ActionBarProfiles, TrinketMenu, DucielPerf, and Outfitter while preserving their icon artwork.
- Preserve the Group Finder eye artwork and give its title bar the brown Golden UI shade.
- Keep the native world map player pulse aligned with the player marker and inside the viewport when zooming or panning with Magnify.

## 3.10.2 — 2026-12-03 — Minimap & World Map QoL additions and fixes

- Add **WorldMap Tweaks** with clickable green zone-crossing arrows and right-click navigation from supported cities and instances to their outdoor zones. It remembers the full or minimized layout after reload, including when WorldMap Window is off.
- Add **World Map Clean** for the full windowed map. It hides the right-click zoom hint and raises the zone title.
- Give each WorldMap Window layout its own Ctrl+Mousewheel scale. Ctrl+Middle Click restores the active layout's size and opacity. Keep the continent and zone dropdowns aligned and on-screen as the window moves or scales.
- Fix the minimized map's frame size after reload and keep the coordinate labels aligned with the footer in both layouts. Apply the active UI recolor to the minimized title bar.
- Add optional **Magnify** for cursor-centered zoom and drag-to-pan in both layouts. The option is greyed out while standalone Magnify is loaded.
- Add optional **Level Range** from LevelRange-Octo. Hover over a zone in the continent view for level, faction, dungeon, raid, and fishing information in either map layout. Its tooltip and `/lr` settings use the active UI border color. The option is greyed out while standalone LevelRange is loaded.
- Move the OctoBus transport controls to **WorldMap Transports**, with a toolbar button in the full map and a zeppelin icon in the minimized map. The option is greyed out when OctoBus is unavailable.
- Make **Minimap Clean** hide the Addon Button Panel and keep the drawer visible while the cursor is over it.

## 3.10.1 — 2026-11-29 — Action bar dragging

- Remove abilities, items, and macros from Action Bars 6 and 7 by dropping them outside the bars.
- Add **Hold Shift to Unlock Action Bars** to move action buttons temporarily while the game's action bar lock is on.
- Farm Mode hotfix: Keep Cities/Indoor/Instances' minimap terrain visible at partial opacity by applying transparency through the minimap mask.
- Loot History hotfix: Apply the Golden UI and Darkened UI palettes to the window border, title bar, and scrollbar.
- Addon Button Panel hotfix: Ctrl+Alt+Shift+right-click the launcher to reset its position.

## 3.10 — 2026-11-29 — Addon Button Panel and Farm Mode

- Add an optional minimap addon button drawer with persistent Release and Recollect controls. It follows the selected UI border and scans after addon loads or when opened.
- Shift+right-click the launcher to set dock side, launcher size, collected icon size, icons per row or column, and spacing. Ctrl+Shift+Alt plus left-drag moves the launcher.
- Add optional Farm Mode. Toggle it with `/farm` or `/farmmod` for a larger gathering minimap with saved position, size, and opacity. Lock it to prevent accidental drags. The player arrow stays opaque, and hovering a tracked node shows its name.

## 3.9.3 — 2026-11-22 — Focus frame and macro commands

- Leave `/equip`, `/use`, `/startattack`, and `/stopattack` to ClassicAPI or SuperCleveRoidMacros. Macro Tweaks still filters chat history and supplies missing `/focus` and `/clearfocus` aliases. See the [migration guide](Docs/EXTRAS_MERGE.md#macro-tweaks-in-393).
- Add an optional ClassicAPI Focus Frame under Unit Frames with a portrait, health, power, and click-to-target or clear. It follows the active UI border color and Modern Class Colors textures and can be moved with Movable Unit Frames.
- Show the standard boss skull in the Focus Frame's level slot.

## 3.9.2 — 2026-11-22 — Roll tracking and action bar fixes

- Match Improved Roll Frames to loot history by roll ID on ClassicAPI 1.23+ so repeated drops show the correct votes.
- Keep extra-bar macros bound to the intended macro when slots move. Drag a macro back onto the bar if the binding can no longer be identified after an edit or rename.
- Report a module's startup error and continue enabling the other modules.
- Apply No Toggle Auto-Attack to direct Attack, Auto Shot, and Shoot buttons on Action Bars 6 and 7.
- Refresh native reagent mappings only for changed slots, and batch item rarity refreshes by bag.
- Use unit-target events for class portraits and roster events for map party colors.
- Format Social Colors and Chat Levels in one pass over chat links.
- Add an optional Loot History Auto-Open setting for new bind-on-pickup rolls.

## 3.9.1 — 2026-11-22 — Extra action bar reagent counts

- Show reagent counts on Action Bars 6 and 7 when Reagent Counter is enabled, including for macros that resolve to a spell.
- Preserve NPC name reaction colors when Tooltip Details refreshes a unit tooltip.
- Keep conditional macros current on Action Bars 6 and 7 and reduce redundant bag and cooldown refreshes.
- Update a visible unit tooltip when the unit changes targets.
- Use ClassicAPI's combined group event to avoid repeated roster scans when available.

## 3.9 — 2026-11-18 — Action bar and tooltip improvements

- Fix a Darkened and Golden UI startup error when ClassicAPI's damage meter is enabled.
- Apply Proc & Reactive Spell Highlights and Range Color to Action Bars 6 and 7. Supported reactive spells can highlight before a stance change with newer ClassicAPI.
- Apply Social Colors and Chat Levels to player links already colored by the client.
- Show vendor totals for the exact item stack when ClassicAPI provides its identity.
- Place equipment comparisons on the side with more room and use mouse events for right-bar mouseover with supported ClassicAPI versions.

## 3.8.8 — 2026-11-13 — Extra action bars

- Add two optional 12-button bars with independent slots, native button styling, drag-and-drop transfers to the default bars, and entries in Key Bindings. Action Bar 6 is horizontal and Action Bar 7 is vertical. Both snap to matching native bars with Reduced Actionbar Size enabled.
- Move the Improved Castbar countdown to the right of the bar so it clears the spell name.

## 3.8.7 — 2026-11-08 — Unit frames and minimap buttons

- Add optional owner class colors for pet health bars, including targeted pets with identifiable owners.
- Add an option to remove the class-colored background behind your player name, including on the detached name frame.
- Apply Darkened and Golden UI tints to the Outfitter, TrinketMenu and Atlas-CFM minimap buttons.
- Preserve the Spellbook's original parchment and torn edges in Darkened and Golden UI.

## 3.8.6 — 2026-11-06 — Module fixes and native timers

- Prevent recursive merchant-click hooks when Buy Em All runs alongside another merchant addon.
- Keep the viewed world map unchanged when hovering the Turtle clock.
- Refresh reagent counts when conditional macros change spells, and apply Minimap Clean's hidden state to late addon buttons.
- Keep the dungeon-finder minimap button's size and position stable when dragging it with Enlarged Minimap enabled.
- Stop Sell Junk's completion check when sales stall, and refresh rarity borders/glows when previously uncached item data arrives.
- Use native ClassicAPI cooldown numbers when native countdowns are enabled, retaining the existing appearance and legacy fallback; remove unused static spell/debuff locale data.
- Use native target cast-bar animation and player countdown text where supported, and limit power/portrait styling updates to affected unit frames.
- Use native totem/control-alert timers where supported, and reduce repeated resource/map styling writes and chat-cache allocations.
- Keep swing-timer and cast-bar preview borders above their fills and match them to the selected UI theme.
- Remove AoE Loot and retire its saved setting. See the [migration guide](Docs/EXTRAS_MERGE.md#removed-later) for the replacement.

## 3.8.5 — 2026-11-06 — UI polish and initialization cleanup

- Replace the theme checkboxes with one **UI:** dropdown below Search: Default, Darkened or Golden, preserving existing choices.
- Add a version button beside Defaults in Advanced Options, opening a copyable Gitea project link.
- Match equipped-item comparison backgrounds to the source tooltip in Darkened UI.
- Preserve native mail, quest-log and NPC quest/gossip parchment colors and torn edges in both themes, including empty quest-log artwork. Restore Golden UI's darker NPC title strip.
- Keep item-rarity borders and formatted Golden titles consistent when windows update or are recolored again.
- Consolidate deferred initialization, batch duplicate delayed recolors and bound the texture-classification cache while preserving frame exclusions.

## 3.8.4 — 2026-11-06 — Action-bar proc highlights

- Add **Proc & Reactive Spell Highlights** (Action Bar, off): event-driven pale light-blue glows for supported spells and macros, with native pulsing animation where available. Central proc alerts remain with dedicated addons such as Proc Doc.

## 3.8.3 — 2026-11-05 — Personal Resource Display

- Replace **Standalone Player Frame** with **Personal Resource Display**: independent, movable and resizable copies of player health and power, leaving the original player frame intact. Existing health/power positions migrate.
- Add **Hide Player Frame Resources** to keep only the clean portrait and independently movable class-colored name. **Hide Player Name** now requires this option and also hides the raid group number. Resource hiding and the personal display can be used independently.
- Share healing predictions and Energy & Mana Tick timing with the copied bars, including resizing, and retain the active UI border palette.
- Show a small attached mana bar for druids using Personal Resource Display while shapeshifted.
- Remove **Hide Player Portrait** and retire its saved setting.
- Condense the changelog into release summaries, removing intermediate testing history.

## 3.8.2 — 2026-11-04 — Healing predictions and native API improvements

- Add **Healing Predictions** for player and target: incoming direct heals and upcoming HoT ticks, with Big Health/standalone support. Reuse compatible Puppeteer data when available; otherwise use an observed-heal estimator and vanilla HealComm. See [prediction details and limitations](Docs/HEALING_PREDICTION_REVIEW.md).
- Use native ClassicAPI range subscriptions for **Range Color**, with balanced button subscriptions and an older-version fallback.
- Improve **Energy & Mana Tick** handling of power changes, mana-costing casts and regeneration timing; use native spark animation when available.
- Use ClassicAPI's macro icons and command parsing, retaining compatibility for legacy custom hints and other macro addons.
- Use native equipment comparisons where available, including full item links, paired equipment slots and stat differences; keep comparisons stable during Bagshui tooltip refreshes.
- Route health/power number updates separately and use native duration timers for swing/wand displays where supported.
- Remove redundant cast tracking and consolidate movement/startup helpers. Add a shared regression-test runner. See the [cast tracking review](Docs/CAST_TRACKING_REVIEW.md).
- Prevent caster-bar icons showing through empty druid form slots. Clarify that Auto Stance enters forms; ClassicAPI Auto Cancel Form leaves them.

## 3.8.1 — 2026-11-04 — ClassicAPI baseline and legacy cleanup

- Require **ClassicAPI 1.18.10+**, with a startup check and update message for unsupported runtimes.
- Remove **Auto Dismount** and its unused support code in favor of ClassicAPI's settings; retain Auto Stance for entering required forms.
- Respect **Always Show Action Bars** for empty main/bonus-bar slots.
- Fix disappearing Big Health fills after health updates in standalone mode.
- Remove the unused debuff-timing library and legacy per-frame nameplate discovery; retain optional-mod and missing-data compatibility checks.

## 3.8 — 2026-11-04 — Player frames, movable bars and UI polish

- Add **Standalone Player Frame**, detaching the native portrait, name, health and power into movable pieces, with clean rounded artwork, a class-colored name and saved positions. Add **Hide Player Portrait** and standalone-only **Hide Player Name**.
- Split **Big Health** into independent player and target options, migrating existing settings. Standalone power sizing follows the player setting.
- Include action, pet, stance, XP and reputation bar movement in **Reduced Actionbar Size**. Ctrl+Shift+Alt dragging supports saved positions, reset and snapping to visible bars.
- Make cast-bar movement always available and remove its checkbox.
- Give **Loss of Control Alert** classic artwork and borders that follow the active UI mode.
- Preserve native quest/gossip parchment colors and torn edges in Golden/Darkened UI. Golden UI NPC name headers use opaque title artwork; player names retain class styling.
- Extend Modern Class Colors to name backgrounds. Leave TrinketMenu styling to TrinketMenu.
- Remove Debuff Timer and the three nameplate options to avoid overlapping dedicated addons. See [alternatives and migration notes](Docs/EXTRAS_MERGE.md#removed-later).

## 3.7.4 — 2026-11-03 — Advanced Options search

- Add case-insensitive search by option name, description, category and slider label, retaining unsaved changes while filtering.

## 3.7.3 — 2026-11-03 — Golden UI

- Add **Golden UI**, with configurable gold frame/border colors and brown title bars while retaining default text colors. Darkened UI takes precedence when both are selected.
- Share theme handling across native windows and supported addons, including aux/AuxCraft, Bagshui, Outfitter, VCB and RollFor. Preserve parchment, item icons, slot interiors and existing quality colors.
- Extend **Item Rarity Borders** to outgoing mail/TurtleMail attachments and both sides of trade windows, refreshing on item changes and clearing empty slots. **Loot Quality** remains specific to the loot window.
- Center Tooltip Details health text within its bar.

## 3.7.2 — 2026-11-02 — Loss of Control Alert, Totem Timers and movable cast bar

- Add **Loss of Control Alert** and **Totem Timers**, using ClassicAPI events with animation only while active. Both support modifier dragging and reset.
- Add **Movable Cast Bar** and independent movement for swing, wand and enemy cast bars, with saved positions.
- Link the [Extras migration guide](Docs/EXTRAS_MERGE.md) from the README.

## 3.7.1 — 2026-11-02 — Key-Down Casting removed

- Remove **Key-Down Casting** and its dependent **Alt Self-Cast** option in favor of ClassicAPI's native settings. Use `/console ActionButtonUseKeyDown 1` for key-down activation and the native SELFCAST modified click for self-casting.

## 3.7 — 2026-11-02 — Extras modules built in

- Merge Dusk's Extras action-bar, chat, loot, macro, merchant, map, tooltip and abbreviated-name modules, preserving their saved choices. Warn when the separate Extras addon remains enabled.
- Leave raid frames, bag helpers and auction Alt-Buy to dedicated addons. See [the module list](Docs/EXTRAS_MERGE.md).
- Improve XP text legibility with a shadow instead of an outline.

## 3.6 — 2026-11-02 — Map window, Transports button and Loot History

- Add **Loot History**, using ClassicAPI's stored group-roll results, and an OctoBus **Transports** button on the world map.
- Preserve map scale across reopening/reload and allow dragging from its title bar.

## 3.5 — 2026-11-01 — Swing Timer and Wand Timer

- Add classic-style main/off-hand swing timers, queued-attack colors and ranged/wand timing with Hunter wind-up indication, based on brues-code/pfUI.

## 3.4 — 2026-11-01 — Hide Pet Unit Frame and XP numbers

- Add **Hide Pet Unit Frame** and show current/required XP, percentage and rested bonus on hover.

## 3.3 — 2026-11-01 — World map colors and per-frame checks

- Correct class colors for packed world-map raid icons and battleground teammates.
- Limit map, target-of-target portrait and enlarged-minimap checks to relevant visibility/update intervals.

## 3.2 — 2026-11-01 — Performance

- Bound and expire the shared player cache, refresh sighting ages and avoid redundant GUID/guild lookups. See [cache details](Docs/PERFORMANCE.md).
- Throttle Range Color checks and retain Blizzard's native out-of-range hotkey coloring.

## 3.1 — 2026-10-31 — ClassicAPI review and tidy-up

- Prevent duplicate Debuff Timer countdown text with ClassicAPI's native countdown enabled.
- Refresh feature documentation, compatibility notes and repository ignore rules.

## 3.0 — 2026-10-30 — OEVG customization

- Add **Modern Class Colors** and modern health/power textures, including druid mana, plus independent **White Unit Frame Numbers**.
- Place health percentage left and current health right with matching name-font styling. Limit Big Health's resting glow to the portrait.
