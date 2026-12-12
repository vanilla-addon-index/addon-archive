-- Older base addons do not expose the changelog yet.
if not pfQuestChangelog then return end
-- Current combined release summary.
pfQuestChangelog:Register("pfQuest-turtle", {
{ date = "2026-12-11", notes = {
  "Add Turtle and OctoWoW quest data, party progress, announcements, loot lists and nameplate objectives.",
  "Offer light green and OctoWoW Purple tints for Turtle quest parchment, icons, and tooltip titles.",
  "Release database patch tables after merging them to reduce retained Lua memory.",
  "Add five verified OctoWoW quests and map pins for Ozzy, Mirelle Ashmoor, and the Pig.",
  "Match OctoWoW's level-one Midsummer flame and crown quest requirements.",
  "Update The Hexxer's Ward quest and point its objective to Jin'do in Zul'Gurub.",
  "Show Var'zhog on the Deadwind Pass map for The Mystery of Karazhan I.",
  "Estimate quest XP and use the exact ClassicAPI dialog ID when available.",
} },
})
