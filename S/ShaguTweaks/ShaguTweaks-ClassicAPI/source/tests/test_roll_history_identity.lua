local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local api = env.ShaguTweaks.API
local createFrame = env.CreateFrame
env.CreateFrame = function(kind, name, parent)
  local frame = createFrame(kind, name, parent)
  frame.SetWidth = function(self, width) self.width = width end
  frame.SetHeight = function(self, height) self.height = height end
  frame.points = {}
  frame.SetPoint = function(self, ...)
    self.point = arg
    self.points[arg[1]] = arg
  end
  frame.SetBackdropBorderColor = function(self, ...) self.border = arg end
  frame.CreateTexture = function(self) return createFrame("Texture", nil, self) end
  frame.CreateFontString = function(self, _, _, font)
    local label = createFrame("FontString", nil, self)
    label.font = font
    return label
  end
  if kind == "StatusBar" then
    frame.SetMinMaxValues = function(self, _, maximum) self.duration, self.maximum = nil, maximum end
    frame.SetTimerDuration = function(self, duration, _, direction) self.duration, self.direction = duration, direction end
    frame.SetValue = function(self, value) self.value = value end
    frame.SetStatusBarColor = function(self, ...) self.fill = arg end
  end
  return frame
end
env.GetTime = function() return 100 end
local remaining = {}
env.GetLootRollTimeLeft = function(id) return remaining[id] or 45000 end
env.Enum = { StatusBarInterpolation = { Immediate = 0 }, StatusBarTimerDirection = { RemainingTime = 1 } }
env.C_DurationUtil = {
  CreateDuration = function()
    return { SetTimeFromEnd = function(self, ending, length) self.ending, self.length = ending, length end }
  end,
}
env.ITEM_QUALITY_COLORS = {
  [2] = { r = 0, g = 1, b = 0 }, [3] = { r = 0, g = .44, b = .87 }, [4] = { r = .64, g = .21, b = .93 },
}
local liveReads, liveVotes = 0, 0
env.GetLootRollItemInfo = function(id)
  assert(id)
  liveReads = liveReads + 1
  return "icon", "Repeated Item", 1, id == 200 and 3 or 2, true
end
env.RollOnLoot = function(id, choice)
  assert(id == 200 and choice == 1)
  liveVotes = liveVotes + 1
end
env.SlashCmdList = {}
env.NEED, env.GREED, env.PASS = "Need", "Greed", "Pass"
local tooltipLines = {}
local tooltipRoll
env.CursorUpdate = function() end
env.GameTooltip = {
  SetOwner = function() end,
  SetLootRollItem = function(_, id) tooltipRoll = id end,
  SetText = function() tooltipLines = {} end,
  AddLine = function(_, text) table.insert(tooltipLines, text) end,
  Show = function() end,
  Hide = function() end,
}

local history = { { id = 100, votes = { { "OldPlayer", 1 } } } }
api.GetLootHistoryNumItems = function() return table.getn(history) end
api.GetLootHistoryItem = function(index)
  local entry = history[index]
  if entry then return entry.id, entry.link or "item:123", table.getn(entry.votes), entry.done end
end
api.GetLootHistoryPlayerInfo = function(index, player)
  local vote = history[index].votes[player]
  return vote[1], "MAGE", vote[2], nil, false, vote[3]
end

local stock = env.CreateFrame("Frame", "GroupLootFrame1")
stock:Hide()
stock.GetChildren = function() end
local stockTimer = env.CreateFrame("StatusBar", "GroupLootFrame1Timer", stock)
stockTimer:SetScript("OnUpdate", function() end)
env.LazyPig = { GreenRoll = function() return stock:IsVisible() and stock.rollID end }
env.GroupLootFrame_OpenNewFrame = function(id)
  stock.rollID = id
  stock:Show()
end

env.Load(root .. "mods/improved-roll-frames.lua")
env.module:enable()
local roll = env.ShaguTweaks.roll
assert(not env.SlashCmdList.SHAGUTWEAKSROLLPREVIEW)
env.ShaguTweaks.UIBorder = { r = .8, g = .62, b = .32, a = 1 }
env.ShaguTweaks.ItemRarityEngine = { borders = true }
assert(not roll.frames[1]:IsVisible())
env.GroupLootFrame_OpenNewFrame(200, 60000)
local first = roll.frames[1]
local example = first
assert(example.width == 350 and example.height == 24 and example.backdrop.point[4] == 0)
assert(example.icon.width == 26.4 and example.icon.height == 26.4)
assert(example.icon.point[2] == example and example.icon.point[4] == -30)
assert(example.icon.backdrop.point[4] == 4 and example.icon.backdrop.stPreserveRarityColor)
local iconOutset = example.icon.backdrop.point[4]
assert(example.iconOutline.size == example.icon.width + 2 * iconOutset)
assert(example.iconOutline.left == example.icon.point[4] - iconOutset)
assert(example.iconOutline.bottom == (example.height - example.iconOutline.size) / 2)
for _, button in ipairs({ example.need, example.greed, example.pass }) do
  assert(button.width == 20 and button.height == 20 and button.point[2] == example)
end
assert(example.need.point[5] == -1 and example.greed.point[5] == -2 and example.pass.point[5] == 0)
assert(example.backdrop.border[1] == .8 and example.backdrop.border[3] == .32)
local topLeft, bottomRight = example.time.points.TOPLEFT, example.time.points.BOTTOMRIGHT
assert(topLeft[2] == example and topLeft[4] == 4 and topLeft[5] == -4)
assert(bottomRight[2] == example and bottomRight[4] == -4 and bottomRight[5] == 4)
assert(example.icon.backdrop.border[3] == .87 and example.time.bar.fill[3] == .87 and example.time.bar.fill[4] == .5)
assert(example.name.text.font == "GameFontHighlight" and example.need.count.font == "GameFontHighlight")
env.Invoke(example.icon, "OnEnter")
assert(tooltipRoll == 200)
assert(first:IsVisible() and first.rollID == 200 and first.need.count.text == "")
assert(not roll.frames[2]:IsVisible() and not roll.frames[3]:IsVisible())
assert(first.time.bar.duration.ending == 145 and first.time.bar.duration.length == 60)
assert(first.time.bar.direction == 1)
assert(env.LazyPig.GreenRoll() == 200 and stock.alpha == 0 and not stockTimer:GetScript("OnUpdate"))
assert(liveReads == 1)
env.Invoke(first.need, "OnClick")
assert(liveVotes == 1)
table.insert(history, 1, { id = 200, votes = { { "FirstPlayer", 2 }, { "Me", 1, true } } })
env.Invoke(roll, "OnEvent", "LOOT_HISTORY_FULL_UPDATE")
assert(first.need.count.text == "" and first.greed.count.text == 1)

env.ShaguTweaks.ItemRarityEngine.borders = false
env.GroupLootFrame_OpenNewFrame(300, 60000)
local second = roll.frames[2]
assert(not second.icon.backdrop.stPreserveRarityColor and second.icon.backdrop.border[3] == .32)
assert(second.time.bar.fill[2] == 1)
table.insert(history, 1, { id = 300, votes = { { "SecondPlayer", 1 } } })
env.Invoke(roll, "OnEvent", "LOOT_HISTORY_FULL_UPDATE")
assert(first.greed.count.text == 1 and second.need.count.text == 1 and second.greed.count.text == "")
env.Invoke(second.need, "OnEnter")
assert(tooltipLines[1] == "SecondPlayer" and tooltipLines[2] == nil)
table.insert(history[2].votes, { "AnotherPlayer", 2 })
env.Invoke(roll, "OnEvent", "LOOT_HISTORY_ROLL_CHANGED", 2)
assert(first.greed.count.text == 2 and second.need.count.text == 1)

table.remove(history, 1)
env.Invoke(roll, "OnEvent", "LOOT_HISTORY_FULL_UPDATE")
assert(second.need.count.text == "" and first.greed.count.text == 2)
env.Invoke(roll, "OnEvent", "CANCEL_LOOT_ROLL", 200)
assert(not first:IsVisible() and first.rollID == nil and first.greed.count.text == "")
env.Invoke(roll, "OnEvent", "CANCEL_LOOT_ROLL", 300)
assert(not second:IsVisible())

for id = 501, 508 do
  env.GroupLootFrame_OpenNewFrame(id, 60000)
end
env.GroupLootFrame_OpenNewFrame(507, 60000)
for slot = 1, 4 do
  assert(roll.frames[slot].rollID == 500 + slot and roll.frames[slot]:IsVisible())
end

-- An expired prompt and a canceled prompt must both be skipped in the queue.
remaining[505], remaining[507], remaining[508] = 0, 12000, 8000
env.Invoke(roll, "OnEvent", "CANCEL_LOOT_ROLL", 506)
assert(first.rollID == 501)
local function CancelRoll(id)
  -- The stock frames also receive this client event, including for LazyPig votes.
  if stock.rollID == id then stock:Hide() end
  env.Invoke(roll, "OnEvent", "CANCEL_LOOT_ROLL", id)
end
env.RollOnLoot = function(id, choice)
  assert(id == 501 and choice == 2 or id == 507 and choice == 0)
  CancelRoll(id)
end
env.Invoke(first.greed, "OnClick")
assert(first:IsVisible() and first.rollID == 507 and first.historyID == 507)
assert(first.time.bar.duration.ending == 112 and first.time.bar.duration.length == 60)
assert(env.LazyPig.GreenRoll() == 507)
env.Invoke(first.pass, "OnClick")
assert(first:IsVisible() and first.rollID == 508 and first.time.bar.duration.ending == 108)
CancelRoll(508)
assert(not first:IsVisible() and not first.rollID)

print("Improved roll frames: geometry, rarity, countdowns, LazyPig, roll identity, and overflow passed")
