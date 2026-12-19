-- OctoQuestRewards integration. Rewards use raw server database values when known.
local A = {}
pfQuestEstimatedRewards = A

-- Raw RewXP from octowow.st/db, independent of its displayed Gains field.
local octoRewards = { [41153] = { 3, 250 }, [41677] = { 32, 2150 } }

function A:Estimate(id, level, playerLevel, maxLevelMoney, websiteGains)
  if not id or id <= 0 or not playerLevel or playerLevel >= 60 then return end
  local verified = octoRewards[id]
  local baseXP
  if verified then
    level, baseXP = verified[1], verified[2]
  elseif pfQuest.IsTurtleQuestID(id) then
    -- The old money conversion used copper / 0.6. On the sampled Octo
    -- custom quests it overstates XP tenfold, so use copper / 6 here.
    if type(maxLevelMoney) == "number" and maxLevelMoney > 0 then
      baseXP = maxLevelMoney / 6
    elseif type(websiteGains) == "number" and websiteGains > 0 then
      baseXP = websiteGains / 10
    end
  else
    baseXP, level = self:GetVanillaXP(id, level)
  end
  if not baseXP or not level then return end
  if level < 1 then level = playerLevel end
  local difference = playerLevel - level
  local factor = 1
  if difference >= 10 then
    factor = 0.1
  elseif difference > 5 then
    factor = (10 - difference) / 5
  end
  return math.ceil(baseXP * factor - 0.000001)
end

local function LogIdentity(index)
  if not index or index < 1 then return end
  local title, level, _, header = pfQuestCompat.GetQuestLogTitle(index)
  if not title or header then return end
  local id = C_QuestLog and C_QuestLog.GetQuestIDForLogIndex and C_QuestLog.GetQuestIDForLogIndex(index)
  if not id or id <= 0 then
    local ids = pfDatabase:GetQuestIDs(index, true)
    id = ids and ids[1]
  end
  return id, level, title
end

local function FindUniqueOfferID(title)
  local ids = pfDatabase:GetIDByName(title, "quests")
  if not ids then return end
  local id = next(ids)
  if id and not next(ids, id) then return tonumber(id) end
end

local offerTitle, offerID
local requestedQuests = {}
local function ResolveOffer(title)
  if title ~= offerTitle then offerTitle, offerID = title, FindUniqueOfferID(title) end
  return offerID
end

function A:GetXP(kind)
  if not pfQuest_config or pfQuest_config.estimatedQuestRewards ~= "1"
    or (IsAddOnLoaded and IsAddOnLoaded("OctoQuestRewards")) then return end
  local id, level
  if kind == "log" then
    id, level = LogIdentity(GetQuestLogSelection())
  else
    id = pfQuest:GetQuestDialogID()
    if not id then
      local title = GetTitleText and GetTitleText()
      if not title or title == "" then return end
      id = ResolveOffer(title)
    end
  end
  if not id then return end
  local isCustom = pfQuest.IsTurtleQuestID(id) and not octoRewards[id]
  local details
  if (not level or isCustom) and C_QuestLog and C_QuestLog.GetQuestDetails then
    details = C_QuestLog.GetQuestDetails(id)
    level = level or (details and details.level)
    if not details and isCustom and C_QuestLog.RequestLoadQuestByID and (requestedQuests[id] or 0) <= GetTime() then
      requestedQuests[id] = GetTime() + 10
      C_QuestLog.RequestLoadQuestByID(id)
    end
  end
  local quest = pfDB.quests.data[id]
  level = level or (quest and tonumber(quest.lvl))
  local legacy = isCustom and PfExtend_QuestRewards and PfExtend_QuestRewards[id]
  return self:Estimate(id, level, UnitLevel("player"),
    details and details.rewardMoneyAtMaxLevel, legacy and legacy.xp)
end

local driver = CreateFrame("Frame")
driver:Hide()
function A.Schedule() driver:Show() end
driver:SetScript("OnUpdate", function()
  driver:Hide()
  A.RenderAll()
end)
for _, name in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED",
    "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_LOGIN" }) do
  driver:RegisterEvent(name)
end
local eventUtils = C_EventUtils or EventUtil
if eventUtils and eventUtils.IsEventValid and eventUtils.IsEventValid("QUEST_DATA_LOAD_RESULT") then
  driver:RegisterEvent("QUEST_DATA_LOAD_RESULT")
end
driver:SetScript("OnEvent", function()
  if event == "PLAYER_LOGIN" then
    A.SetupUI()
    driver:UnregisterEvent("PLAYER_LOGIN")
  elseif event == "QUEST_FINISHED" then
    offerTitle, offerID = nil, nil
  elseif event == "QUEST_DATA_LOAD_RESULT" then
    local id = tonumber(arg1)
    if not id or not requestedQuests[id] then return end
    if arg2 ~= 1 and arg2 ~= true then return end
    requestedQuests[id] = nil
  end
  A.Schedule()
end)

local updateDetails = QuestLog_UpdateQuestDetails
if updateDetails then
  QuestLog_UpdateQuestDetails = function(a1, a2)
    updateDetails(a1, a2)
    A.Schedule()
  end
end

local previousHide = pfQuestConfig:GetScript("OnHide")
pfQuestConfig:SetScript("OnHide", function()
  if previousHide then previousHide() end
  A.Schedule()
end)

table.insert(pfQuest_defconfig, { text = "Quest Rewards", type = "header", page = "features" })
table.insert(pfQuest_defconfig, {
  text = "Estimated Quest Rewards",
  type = "checkbox",
  config = "estimatedQuestRewards",
  default = "0",
  tooltip = "Shows estimated XP in the quest log and quest giver window. Unverified Turtle quests use a corrected estimate when reward data is available.",
})
