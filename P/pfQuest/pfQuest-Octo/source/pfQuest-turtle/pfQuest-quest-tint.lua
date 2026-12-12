-- Turtle additions in the companion's quest data, excluding Shagu's base quest IDs.
-- Consecutive IDs are stored as inclusive start/end pairs.
local turtleQuestRanges = {
  807, 807, 820, 820, 3578, 3580, 20000, 20006, 39000, 39001,
  39977, 39979, 39982, 39984, 39986, 39989, 39991, 39999, 40001, 40006,
  40014, 40048, 40051, 40057, 40061, 40068, 40071, 40115, 40120, 40133,
  40136, 40153, 40155, 40214, 40216, 40272, 40274, 40749, 40752, 40830,
  40841, 40886, 40888, 40895, 40897, 40900, 40902, 40914, 40917, 41088,
  41090, 41115, 41117, 41123, 41126, 41838, 41840, 41970, 41972, 42101,
  42201, 42203, 42501, 42501,
  50000, 50000, 50002, 50006, 50227, 50227, 50230, 50230, 50305, 50305,
  50310, 50313, 50315, 50316, 50318, 50323, 50326, 50326, 50328, 50328,
  50330, 50332, 55000, 55023, 55025, 55032, 55035, 55051, 55055, 55056,
  55100, 55101, 55200, 55213, 55215, 55225, 55300, 55300, 60005, 60005,
  60007, 60013, 60020, 60020, 60030, 60036, 60040, 60042, 60050, 60050,
  60060, 60061, 60065, 60065, 60070, 60074, 60104, 60104, 60107, 60117,
  60119, 60122, 60124, 60125, 60130, 60135, 60137, 60143, 60145, 60145,
  60147, 60148, 60150, 60150, 60152, 60155, 60160, 60163, 70000, 70003,
  70010, 70010, 70020, 70034, 70040, 70040, 70049, 70058, 80100, 80110,
  80115, 80121, 80200, 80201, 80203, 80217, 80219, 80220, 80250, 80254,
  80256, 80256, 80258, 80258, 80260, 80265, 80289, 80292, 80300, 80315,
  80320, 80323, 80330, 80334, 80339, 80343, 80350, 80350, 80352, 80353,
  80360, 80360, 80366, 80366, 80369, 80384, 80386, 80386, 80388, 80388,
  80390, 80393, 80395, 80401, 80403, 80405, 80407, 80411, 80604, 80606,
  80700, 80711, 80720, 80730, 80735, 80736, 80738, 80740, 80745, 80745,
  80755, 80755, 140821, 140821, 700001, 700001, 1140820, 1140820,
}

local function IsTurtleQuest(id)
  id = tonumber(id)
  if not id then return false end
  local low, high = 1, table.getn(turtleQuestRanges) / 2
  while low <= high do
    local mid = math.floor((low + high) / 2)
    local finish = mid * 2
    if id < turtleQuestRanges[finish - 1] then
      high = mid - 1
    elseif id > turtleQuestRanges[finish] then
      low = mid + 1
    else
      return true
    end
  end
  return false
end

pfQuest.IsTurtleQuestID = IsTurtleQuest

local function IsEnabled()
  return pfQuest_config and pfQuest_config.tintTurtleQuests == "1"
end

local function UsePurple()
  return pfQuest_config and pfQuest_config.tintTurtlePurple == "1"
end

function pfMap:ColorQuestTooltipTitle(questID, title, active)
  if pfQuest_config and pfQuest_config.tintTurtleQuestTooltips == "1" and IsTurtleQuest(questID) then
    local tint
    if UsePurple() then
      tint = active and "|cffbb85ff" or "|cffd5b6ff"
    else
      tint = active and "|cff83ff70" or "|cffb3ffa8"
    end
    return tint .. title .. "|r"
  end
  return title
end

local availableIcon = pfQuestConfig.path .. "\\img\\available_c"
local turnInIcon = pfQuestConfig.path .. "\\img\\complete_c"
local greenOverlays = {
  [availableIcon] = "Interface\\AddOns\\pfQuest-turtle\\img\\available_c-green-overlay",
  [turnInIcon] = "Interface\\AddOns\\pfQuest-turtle\\img\\complete_c-green-overlay",
}
local purpleOverlays = {
  [availableIcon] = "Interface\\AddOns\\pfQuest-turtle\\img\\available_c-purple-overlay",
  [turnInIcon] = "Interface\\AddOns\\pfQuest-turtle\\img\\complete_c-purple-overlay",
}
local function PaintQuestIcon(frame)
  local texture = frame.texture
  local show = pfQuest_config and pfQuest_config.tintTurtleQuestIcons == "1"
    and (texture == availableIcon or texture == turnInIcon)
    and IsTurtleQuest(frame.questid) and frame.tex
  local tint = frame.pfQuestTurtleIconTint
  if not show then
    if tint then tint:Hide() end
    return
  end

  if not tint then
    tint = frame:CreateTexture(nil, "ARTWORK")
    -- Match the original icon's bounds through every inherited map scale.
    tint:SetAllPoints(frame.tex)
    frame.pfQuestTurtleIconTint = tint
  end
  local overlay = (UsePurple() and purpleOverlays or greenOverlays)[texture]
  if tint.sourceTexture ~= overlay then
    -- The overlay fades across the visible glyph, leaving the top yellow.
    tint:SetTexture(overlay)
    tint.sourceTexture = overlay
  end
  tint:Show()
end

local updateNode = pfMap.UpdateNode
function pfMap:UpdateNode(frame, node, color, obj, distance)
  updateNode(self, frame, node, color, obj, distance)
  PaintQuestIcon(frame)
end

local function SetTint(view, enabled)
  if not view then return end
  local tint = view.pfQuestTurtleTint
  if enabled and not tint then
    tint = view:CreateTexture(nil, "BACKGROUND")
    tint:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    tint:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
    tint:SetTexture("Interface\\Buttons\\WHITE8X8")
    view.pfQuestTurtleTint = tint
  end
  if tint then
    if enabled then
      local palette = UsePurple() and "purple" or "green"
      if tint.palette ~= palette then
        if palette == "purple" then
          tint:SetGradientAlpha("VERTICAL", 0.71, 0.51, 0.97, 0.40, 0.83, 0.70, 1, 0.10)
        else
          tint:SetGradientAlpha("VERTICAL", 0.61, 0.96, 0.54, 0.40, 0.78, 1, 0.72, 0.10)
        end
        tint.palette = palette
      end
      tint:Show()
    else
      tint:Hide()
    end
  end
end

local questViews = { "QuestDetailScrollFrame", "QuestProgressScrollFrame", "QuestRewardScrollFrame" }
local function FindUniqueOfferID(title)
  local ids = pfDatabase:GetIDByName(title, "quests")
  if not ids then return end
  local id = next(ids)
  if id and not next(ids, id) then return tonumber(id) end
end

local offerTitle, offerID

local function CurrentOfferView()
  for _, name in ipairs(questViews) do
    local frame = getglobal(name)
    if frame and frame:IsVisible() then return frame end
  end
end

-- Shared by the parchment tint and estimated rewards.
function pfQuest:GetQuestDialogID()
  if not CurrentOfferView() then return end
  local id = GetQuestID and tonumber(GetQuestID())
  if id and id > 0 then return id end

  local getInfo = C_QuestLog and C_QuestLog.GetQuestDialogInfo
  if type(getInfo) ~= "function" then return end
  local info = getInfo()
  id = info and info.panelType ~= 0 and tonumber(info.questID)
  if id and id > 0 then return id end
end

local function PaintOffer(id)
  local current = IsEnabled() and CurrentOfferView()
  for _, name in ipairs(questViews) do
    local view = getglobal(name)
    SetTint(view, current and view == current and IsTurtleQuest(id))
  end
end

local function RefreshOffer()
  if not IsEnabled() or not CurrentOfferView() then
    PaintOffer(nil)
    return
  end
  local id = pfQuest:GetQuestDialogID()
  if id then
    PaintOffer(id)
    return
  end

  -- The 1.12 quest dialog may expose only a title. Tint only a unique
  -- database match, and discard async answers after the dialog changes.
  local title = GetTitleText and GetTitleText()
  if not title or title == "" then PaintOffer(nil); return end
  if title ~= offerTitle then
    offerTitle, offerID = title, FindUniqueOfferID(title)
  end
  PaintOffer(offerID)
end

local function RefreshLog()
  local view = EQL3_QuestLogDetailScrollFrame or QuestLogDetailScrollFrame
  if not view then return end
  local id
  if IsEnabled() and view:IsVisible() and C_QuestLog and C_QuestLog.GetQuestIDForLogIndex then
    local index = GetQuestLogSelection()
    if index and index > 0 then id = C_QuestLog.GetQuestIDForLogIndex(index) end
  end
  SetTint(view, IsTurtleQuest(id))
end

local refresh = CreateFrame("Frame")
refresh:Hide()
refresh:SetScript("OnUpdate", function()
  refresh:Hide()
  RefreshOffer()
  RefreshLog()
end)
local function QueueRefresh()
  refresh:Show()
end

for _, eventName in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "QUEST_FINISHED", "QUEST_GREETING", "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD" }) do
  refresh:RegisterEvent(eventName)
end
refresh:SetScript("OnEvent", function()
  if event == "QUEST_FINISHED" or event == "QUEST_GREETING" then
    offerTitle, offerID = nil, nil
    PaintOffer(nil)
  end
  QueueRefresh()
end)

local updateDetails = QuestLog_UpdateQuestDetails
if updateDetails then
  QuestLog_UpdateQuestDetails = function(a1, a2)
    updateDetails(a1, a2)
    QueueRefresh()
  end
end

-- Tooltip titles read the current palette when the tooltip is built.
local previousIcons, previousParchment, previousPurple
local previousShow = pfQuestConfig:GetScript("OnShow")
pfQuestConfig:SetScript("OnShow", function()
  if previousShow then previousShow() end
  previousIcons = pfQuest_config.tintTurtleQuestIcons == "1"
  previousParchment = IsEnabled()
  previousPurple = UsePurple()
end)

local previousHide = pfQuestConfig:GetScript("OnHide")
pfQuestConfig:SetScript("OnHide", function()
  if previousHide then previousHide() end
  local purpleChanged = previousPurple ~= UsePurple()
  local icons = pfQuest_config.tintTurtleQuestIcons == "1"
  local parchment = IsEnabled()
  if icons ~= previousIcons or (icons and purpleChanged) then
    for pin in pairs(pfMap.highlightdb or {}) do PaintQuestIcon(pin) end
  end
  if parchment ~= previousParchment or (parchment and purpleChanged) then QueueRefresh() end
end)

table.insert(pfQuest_defconfig, {
  text = "Turtle Quests Tint",
  type = "header",
  page = "features",
})
table.insert(pfQuest_defconfig, {
  text = "Tint Turtle Quest Parchment",
  type = "checkbox",
  config = "tintTurtleQuests",
  default = "0",
  tooltip = "Tints Turtle quest details with the selected color. Original Vanilla quests keep their normal parchment.",
})
table.insert(pfQuest_defconfig, {
  text = "Tint Turtle Quest Icons",
  type = "checkbox",
  config = "tintTurtleQuestIcons",
  default = "0",
  tooltip = "Tints yellow Turtle quest exclamation and turn-in icons on the world map and minimap.",
})
table.insert(pfQuest_defconfig, {
  text = "Tint Turtle Quest Titles in Tooltips",
  type = "checkbox",
  config = "tintTurtleQuestTooltips",
  default = "0",
  tooltip = "Colors the entire Turtle quest title with the selected tint. Accepted quests use a stronger shade.",
})
table.insert(pfQuest_defconfig, {
  text = "OctoWoW Purple Tint",
  type = "checkbox",
  config = "tintTurtlePurple",
  default = "0",
  tooltip = "Use light purple for each enabled parchment, map icon, and tooltip title tint. Uncheck for light green.",
})
