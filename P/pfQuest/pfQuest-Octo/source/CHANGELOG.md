# Changelog

## 2026-12-11

- Add five verified OctoWoW quests and map pins for Ozzy, Mirelle Ashmoor, and the Pig.
- Link Closure’s reflection objectives and the Raw Black Truffle requirement for Oink, Oink!
- Match OctoWoW’s level-one Midsummer flame and crown quest requirements and apply the seasonal quest filter.
- Match OctoWoW’s Hexxer’s Ward quest and item names and point the objective to Jin’do in Zul’Gurub.
- Add Var’zhog’s objective pin to the Deadwind Pass map for The Mystery of Karazhan I.

## Initial combined Lua release — 2026-12-10

### Questing and interface

- Bundled pfQuest and pfQuest-turtle together for the English OctoWoW client.
- Added Turtle and OctoWoW quest coverage, item-start pins, repeatable quest markers, mutually exclusive offer filtering, and profession rank requirements.
- Added tabbed settings, configurable quest database links, a minimap refresh setting, exploration filters, and continent map controls.
- Added quest announcements, party quest progress and optional objective pins, nameplate objective icons, tree tracking, quest automation, and a rare-loot window.
- Added green and purple Turtle quest tints for parchment, quest icons, and tooltip titles. Accepted quest titles use a stronger shade when tinted.
- Integrated estimated XP in the quest log and quest-giver windows. Use the exact quest-dialog ID on compatible ClassicAPI versions, then fall back to a unique title match.

- Consolidated the in-game changelog into current release summaries.

### ClassicAPI and performance

- Read map dimensions and coordinates, flight masters, area triggers, race and class data, and inventory information from the client where supported by the Lua build.
- Use native item-load requests for server scans and loot details. Preserve existing character history when importing completed quests.
- Spread name indexing over frames and reduce repeated minimap, route, and tracker work.
- Wait for a pause in typing before searching the browser. Update fallback scrollbars on range changes and reuse item quality from the client cache.
- Release companion database patch tables after merging them into pfQuest.
- Reuse nameplate watcher and icon frames and provide opt-in startup and handler profiling via `/db perf`.
- Fix map and minimap tooltips lingering after a pin loses hover, hides, or is recycled.
