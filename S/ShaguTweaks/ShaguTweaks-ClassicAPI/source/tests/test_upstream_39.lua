local root = (arg[1] or ".") .. "/"
local modules = {}
ShaguTweaks = {
  T = setmetatable({}, { __index = function(_, key) return key end }),
  GetUnitData = function() return "MAGE" end,
  GetPlayerCache = function() return { Tester = { level = 42 } } end,
}
function ShaguTweaks:register(module) modules[module.title] = module; return module end
GetBuildInfo = function() return nil, nil, nil, 11200 end
dofile(root .. "helpers.lua")

gsub = string.gsub
FRIENDS_LEVEL_TEMPLATE = "%s %d"
NUM_CHAT_WINDOWS = 1
RAID_CLASS_COLORS = { MAGE = { r = .2, g = .4, b = .6 } }
GetDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
local chatOutput
ChatFrame1 = { AddMessage = function(_, text) chatOutput = text end }
local function NewFrame()
  local frame = { scripts = {}, events = {}, shown = true }
  function frame:SetScript(name, fn) self.scripts[name] = fn end
  function frame:GetScript(name) return self.scripts[name] end
  function frame:HookScript(name, fn) self.scripts[name] = fn end
  function frame:RegisterEvent(name) self.events[name] = true end
  function frame:EnableMouse(value) self.mouse = value end
  function frame:SetAllPoints() end
  function frame:SetPoint(_, relative) self.pointTarget = relative end
  function frame:SetFrameStrata() end
  function frame:IsShown() return self.shown end
  function frame:Show()
    local changed = not self.shown
    self.shown = true
    if changed and self.scripts.OnShow then self.scripts.OnShow() end
  end
  function frame:Hide()
    local changed = self.shown
    self.shown = false
    if changed and self.scripts.OnHide then self.scripts.OnHide() end
  end
  return frame
end
CreateFrame = function() this = NewFrame(); return this end
dofile(root .. "mods/social-colors.lua")
dofile(root .. "mods/chat-levels.lua")
local hook = ChatFrame1.AddMessage
local passes = 0
local formatLinks = ShaguTweaks.FormatChatPlayerLinks
ShaguTweaks.FormatChatPlayerLinks = function(text, formatLink, context)
  passes = passes + 1
  return formatLinks(text, formatLink, context)
end
modules["Chat Levels"]:enable()
this.scripts.OnEvent()
assert(ChatFrame1.AddMessage == hook)
local link = "|Hplayer:Tester:9|h[|cff00ff00Tester|r]|h"
ChatFrame1:AddMessage(link .. ": hello")
local colored = link .. " |cffffff0042|r: hello"
assert(chatOutput == colored and passes == 1, chatOutput)
local linked = "|Hplayer:Other:7|h[Other]|h"
ShaguTweaks.API = {GetCurrentChatEvent = function() return "CHAT_MSG_PARTY", linked, "Tester" end}
ChatFrame1:AddMessage(link .. ": " .. linked)
assert(chatOutput == link .. " |cffffff0042|r: |Hplayer:Other:7|h[|cff336699Other|r]|h")
ShaguTweaks.API = nil
ChatFrame1:AddMessage(colored)
assert(chatOutput == colored, "Level and color must not duplicate")
ChatFrame1:AddMessage("|Hplayer:Tester:9|h[Custom label]|h")
assert(chatOutput == "|Hplayer:Tester:9|h[Custom label]|h")
ChatFrame1:AddMessage("[|cffaabbcc|Hplayer:Tester:9|hTester|h|r]|r: hello")
assert(string.find(chatOutput, "|h|r]|r |cffffff0042|r: hello", 1, true))
ShaguTweaks_config = { ["Social Colors"] = 0 }
ChatFrame1:AddMessage(link .. ": hello")
assert(chatOutput == link .. " |cffffff0042|r: hello")
ShaguTweaks_config = nil
Prat = {}
local previousPasses = passes
ChatFrame1:AddMessage(link .. ": hello")
assert(chatOutput == link .. ": hello" and passes == previousPasses)
Prat = nil

local prices, stack, itemID = {}, { held = 8 }, 21
local tooltip = NewFrame()
GameTooltip = tooltip
MerchantFrame = { IsShown = function() return false end }
SetTooltipMoney = function(_, amount) table.insert(prices, amount) end
C_Item = { GetStackCount = function(guid) return stack[guid] or 0 end }
ShaguTweaks.API = {
  tooltipsetitem = true, GetItemSellPriceByID = function(id) return id end,
  GetInventoryItemID = function() return 21 end,
  GetTooltipItemID = function() return itemID end,
  GetQuestItemID = function() return 5 end,
  GetContainerItemID = function() return 21 end,
  GetContainerItemStackCount = function() return 3 end,
}
GetInventoryItemCount = function() return 2 end
GetQuestItemInfo = function() return "Reward", "Texture", 4 end
function tooltip:SetInventoryItem()
  self.scripts.OnTooltipSetItem(self, "held")
  return "native"
end
function tooltip:SetBagItem() return self:SetInventoryItem("player", 1) end
function tooltip:SetQuestItem() self.scripts.OnTooltipSetItem(self, nil) end
dofile(root .. "mods/vendor-values.lua")
modules["Vendor Values"]:enable()
assert(tooltip:SetInventoryItem("player", 1) == "native" and prices[1] == 168)
tooltip:SetBagItem(0, 1)
assert(prices[2] == 168 and prices[3] == nil, "Nested fills should add one total")
tooltip:SetQuestItem("reward", 1)
assert(prices[3] == 20, "Quest rows should use their own count without a GUID")

local timers, allocated = {}, {}
local physicallyOver
MouseIsOver = function() return physicallyOver end
GetMouseFoci = function() return {} end
C_Timer = { NewTimer = function(seconds, callback)
  assert(seconds == 2)
  local timer = { callback = callback }
  function timer:Cancel() self.cancelled = true end
  table.insert(timers, timer)
  return timer
end }
CreateFrame = function()
  local frame = NewFrame()
  function frame:SetMouseClickEnabled(value) self.clicks = value end
  function frame:SetMouseMotionEnabled(value) self.motion = value end
  function frame:SetPropagateMouseMotion(value) self.propagate = value end
  function frame:IsMouseMotionFocus() return self.hovered end
  table.insert(allocated, frame)
  return frame
end
dofile(root .. "mods/actionbar-mouseover-common.lua")
local bar = NewFrame()
local first, last = NewFrame(), NewFrame()
GetActionBarToggles = function() return nil, nil, 1, nil end
ShaguTweaks.CreateMouseoverActionBar(bar, "SHOW_MULTI_ACTIONBAR_3", first, last, 3)
local controller, hotspot = allocated[1], allocated[2]
assert(hotspot.motion and hotspot.propagate and hotspot.clicks == false)
assert(hotspot.pointTarget == last)
assert(not controller.scripts.OnUpdate and timers[1])
controller.scripts.OnEvent()
assert(controller.hideTimer == timers[1] and not timers[1].cancelled)
hotspot.hovered = true
physicallyOver = true
hotspot.scripts.OnEnter()
assert(timers[1].cancelled)
timers[2].callback()
assert(bar:IsShown() and timers[3])
-- No OnLeave was sent and the hotspot still claims motion focus.
physicallyOver = false
timers[3].callback()
assert(not bar:IsShown() and hotspot.motion)
bar:Show()
assert(not bar:IsShown() and not controller.hideTimer)
physicallyOver = true
hotspot.scripts.OnEnter()
assert(bar:IsShown() and controller.hideTimer)
hotspot.hovered = false
physicallyOver = false
hotspot.scripts.OnLeave()
controller.hideTimer.callback()
assert(not bar:IsShown() and hotspot.motion)
hotspot.hovered = true
hotspot.scripts.OnEnter()
assert(bar:IsShown() and controller.hideTimer)
hotspot.hovered = false
hotspot.scripts.OnLeave()
local lastTimer = controller.hideTimer
SHOW_MULTI_ACTIONBAR_3 = "0"
controller.scripts.OnEvent()
assert(lastTimer.cancelled and not hotspot.motion and not hotspot:IsShown())
print("Chat link colors and levels, exact vendor stack totals, and event-driven mouseover passed")
