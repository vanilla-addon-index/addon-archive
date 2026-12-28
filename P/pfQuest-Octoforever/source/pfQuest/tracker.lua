setfenv(1, pfQuestEnv) -- multi api compat
local compat = pfQuestCompat

-- Performance: cache frequently-used globals
local pairs = pairs
local min, max = math.min, math.max
local getn, sort = table.getn, table.sort
local GetTime = GetTime

local fontsize = 12
local panelheight = 16
local entryheight = 20

-- The server and bundled database can use visually identical punctuation
-- with different byte sequences (for example straight versus curly
-- apostrophes). Use a display-independent key so one active quest cannot
-- occupy two tracker rows through its live and database titles.
local function TrackerTitleKey(title)
  -- Lua's %w classification depends on the client's character locale. A byte
  -- of a UTF-8 apostrophe can be treated as a letter in single-byte locales,
  -- so replace whole punctuation sequences before stripping other separators.
  title = string.gsub(title or "", "\226\128[\152\153]", "'")
  title = string.gsub(title, "\202\188", "'")
  title = string.gsub(title, "\239\188\135", "'")
  return string.lower(string.gsub(title, "[^%w]", ""))
end

-- Numeric native quest IDs distinguish independent quests with the same title.
local function ButtonKey(title, questid)
  if tracker.mode == "QUEST_TRACKING" then return questid end
  return TrackerTitleKey(title)
end

local function HideTooltip()
  GameTooltip:Hide()
end

local function ShowTooltip()
  if this.tooltip then
    GameTooltip:ClearLines()
    GameTooltip_SetDefaultAnchor(GameTooltip, this)
    if this.text then
      GameTooltip:SetText(this.text:GetText())
      GameTooltip:SetText(this.text:GetText(), this.text:GetTextColor())
    else
      GameTooltip:SetText("|cff33ffccpf|cffffffffQuest")
    end

    if this.node and this.node.questid then
      if
        pfDB["quests"]
        and pfDB["quests"]["loc"]
        and pfDB["quests"]["loc"][this.node.questid]
        and pfDB["quests"]["loc"][this.node.questid]["O"]
      then
        GameTooltip:AddLine(pfDatabase:FormatQuestText(pfDB["quests"]["loc"][this.node.questid]["O"]), 1, 1, 1, 1)
        GameTooltip:AddLine(" ")
      end

      if tracker.mode == "QUEST_TRACKING" then
        local objectives = C_QuestLog.GetQuestObjectives(this.questid) or {}
        for _, objective in ipairs(objectives) do
          local r, g, b = 1, 0, 0
          if objective.finished then
            r, g, b = 0, 1, 0
          elseif objective.numRequired and objective.numRequired > 0 then
            r, g, b = pfMap.tooltip:GetColor(objective.numFulfilled or 0, objective.numRequired)
          end
          GameTooltip:AddLine(" - " .. (objective.text or ""), r, g, b)
        end
        if #objectives > 0 then GameTooltip:AddLine(" ") end
      end
    end

    GameTooltip:AddLine(this.tooltip, 1, 1, 1)
    GameTooltip:Show()
  end
end

local expand_states = {}
local manual_expand_states = {}

-- Ported from pfQuest-2: level-first remains the default, with an optional
-- nearest-objective order selected from the tracker header.
local function GetQuestSortMode()
  return pfQuest_config["trackerquestsort"] == "distance" and "distance" or "level"
end

local function IsLevelSortAscending()
  return pfQuest_config["trackerquestsortreverse"] == "1"
end

local function IsTrackerCurrentZoneOnly()
  return pfQuest_config["trackercurrentzone"] == "1"
end

local DIST_FAR = 99999999

local function UpdateZoneButton()
  if not tracker or not tracker.btnzone then return end
  if tracker.mode == "QUEST_TRACKING" then
    tracker.btnzone:Show()
    if IsTrackerCurrentZoneOnly() then
      tracker.btnzone.label:SetTextColor(0.2, 1, 0.8, 1)
      tracker.btnzone.tooltip = "Current Zone Filter: On\n|cff33ffcc<Click>|r Show All Quests"
    else
      tracker.btnzone.label:SetTextColor(0.9, 0.9, 0.9, 1)
      tracker.btnzone.tooltip = "Current Zone Filter: Off\n|cff33ffcc<Click>|r Only Show Current Zone Quests"
    end
  else
    tracker.btnzone:Hide()
  end
end

local function GetCurrentZoneQuestSet()
  local matched = {}
  local map = pfMap and ((pfMap.GetPlayerMapID and pfMap:GetPlayerMapID())
    or (pfMap.GetMapID and pfMap:GetMapID(GetCurrentMapContinent(), GetCurrentMapZone())))
  if map and pfMap and pfMap.nodes and pfMap.nodes.PFQUEST and pfMap.nodes.PFQUEST[map] then
    for _, node in pairs(pfMap.nodes.PFQUEST[map]) do
      for _, meta in pairs(node) do
        if meta.questid then
          matched[meta.questid] = true
        end
      end
    end
  end
  if map and pfMap and pfMap.currentZoneTracker and pfMap.currentZoneTracker[map] then
    for questid in pairs(pfMap.currentZoneTracker[map]) do
      matched[questid] = true
    end
  end
  local zoneNames = {}
  local function addZoneName(z)
    if type(z) == "string" and z ~= "" then
      zoneNames[string.lower(z)] = true
    end
  end
  if GetRealZoneText then addZoneName(GetRealZoneText()) end
  if GetZoneText then addZoneName(GetZoneText()) end
  if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
    local uiMapID = C_Map.GetBestMapForUnit("player")
    local info = uiMapID and C_Map.GetMapInfo(uiMapID)
    if info and info.name then addZoneName(info.name) end
  end
  if C_QuestLog and C_QuestLog.GetInfo and C_QuestLog.GetNumQuestLogEntries then
    local shown = C_QuestLog.GetNumQuestLogEntries() or 0
    local currentHeader
    local index = 0
    while true do
      index = index + 1
      local info = C_QuestLog.GetInfo(index)
      if not info then
        if index > shown then break end
      elseif info.isHeader then
        currentHeader = info.title and string.lower(info.title) or nil
      elseif info.questID and info.questID > 0 and currentHeader and zoneNames[currentHeader] then
        matched[info.questID] = true
      end
    end
  end
  return matched
end

local function UpdateSortButton()
  if not tracker or not tracker.btnsort then return end
  if tracker.mode == "QUEST_TRACKING" then
    tracker.btnsort:Show()
    if GetQuestSortMode() == "distance" then
      tracker.btnsort.label:SetText("N")
      tracker.btnsort.tooltip = "Quest Sort: Nearest First\n|cff33ffcc<Click>|r Sort By Level"
    else
      tracker.btnsort.label:SetText("L")
      local direction = IsLevelSortAscending() and "Low to High" or "High to Low"
      tracker.btnsort.tooltip = "Quest Sort: Level (" .. direction
        .. ")\n|cff33ffcc<Click>|r Sort By Nearest\n|cff33ffcc<Right-Click>|r Reverse Level Order"
    end
  else
    tracker.btnsort:Hide()
  end
end

local function UpdateQuestDistances()
  if tracker.mode ~= "QUEST_TRACKING" or GetQuestSortMode() ~= "distance" then return end

  local changed, nearestByTitle, nearestByID = nil, {}, {}
  local xplayer, yplayer = GetPlayerMapPosition("player")
  if xplayer ~= 0 or yplayer ~= 0 then
    for _, point in ipairs(tracker.questPoints or {}) do
      local x, y = (xplayer * 100 - point.x) * 1.5, yplayer * 100 - point.y
      local distance = ceil(math.sqrt(x * x + y * y) * 100) / 100
      if not nearestByTitle[point.title] or distance < nearestByTitle[point.title] then
        nearestByTitle[point.title] = distance
      end
      if point.questid and (not nearestByID[point.questid] or distance < nearestByID[point.questid]) then
        nearestByID[point.questid] = distance
      end
    end
  end

  -- Older maps and third-party pins can have no tracker point. Retain route
  -- points as a fallback, but never let route display settings decide the
  -- nearest order for ordinary active quest objectives.
  for _, data in ipairs((pfQuest.route and pfQuest.route.coords) or {}) do
    local pin, distance = data[3], data[4]
    if pin and pin.node and distance then
      for title, node in pairs(pin.node) do
        if not nearestByTitle[title] then
          nearestByTitle[title] = distance
        end
        if node.questid and not nearestByID[node.questid] then
          nearestByID[node.questid] = distance
        end
      end
    end
  end

  for _, button in pairs(tracker.buttons) do
    if not button.empty then
      local distance = nearestByID[button.questid] or (not button.questid and nearestByTitle[button.title])
      if button.distance ~= distance then
        button.distance = distance
        changed = true
      end
    elseif button.distance then
      button.distance = nil
    end
  end
  if changed then
    tracker.needsSort = true
    -- Distance mode is live: request a deferred layout after movement changes
    -- the nearest objective, rather than waiting for the next map refresh.
    tracker:ScheduleLayout()
  end
end

tracker = CreateFrame("Frame", "pfQuestMapTracker", UIParent)
tracker:Hide()
tracker:SetPoint("LEFT", UIParent, "LEFT", 0, 0)
tracker:SetWidth(200)
tracker:SetMovable(true)
tracker:EnableMouse(true)
tracker:SetClampedToScreen(true)

-- Map rendering registers every active quest coordinate. This intentionally
-- differs from route.coords: a tracker sort must include objectives even when
-- their route line, arrow, cluster, or endpoint display is disabled.
function tracker.RegisterQuestPoint(title, node, x, y)
  if tracker.mode == "QUEST_TRACKING" and node.addon ~= "PFQUEST" then return end
  local id = tracker.buttonByKey[ButtonKey(title, node.questid)]
  local button = id and tracker.buttons[id]
  if not button or button.empty then return end

  tracker.questPoints = tracker.questPoints or {}
  table.insert(tracker.questPoints, {
    title = title,
    questid = button.questid or node.questid,
    x = x,
    y = y,
  })
end

tracker:RegisterEvent("PLAYER_ENTERING_WORLD")

tracker:SetScript("OnMouseDown", function()
  if not pfQuest_config.lock then
    this:StartMoving()
  end
end)

tracker:SetScript("OnMouseUp", function()
  this:StopMovingOrSizing()
  local anchor, x, y = pfUI.api.ConvertFrameAnchor(this, pfUI.api.GetBestAnchor(this))
  this:ClearAllPoints()
  this:SetPoint(anchor, x, y)

  -- save position
  pfQuest_config.trackerpos = { anchor, x, y }
end)

tracker:SetScript("OnUpdate", function()
  -- Native objective reads can emit more quest-log events. Keep those events
  -- read-only and coalesce row refreshes outside their dispatch stack.
  if (this.contentTick or 0) <= GetTime() then
    this.contentTick = GetTime() + 0.2
    if this.logPending then
      this.logPending = nil
      tracker.SyncQuestRows()
    end
    for _, button in pairs(this.buttons or {}) do
      if button.contentPending then
        button.contentPending = nil
        tracker.ButtonEvent(button)
      end
    end
  end
  -- Objective updates can change an entry's height. Reflow the complete list
  -- once the QUEST_LOG_UPDATE burst settles so entries never retain old offsets.
  if this.layoutAt and this.layoutAt <= GetTime() then
    this.layoutAt = nil
    this:DoLayout()
  end

  if WorldMapFrame:IsShown() then
    if this.strata ~= "FULLSCREEN_DIALOG" then
      this:SetFrameStrata("FULLSCREEN_DIALOG")
      this.strata = "FULLSCREEN_DIALOG"
    end
  else
    if this.strata ~= "BACKGROUND" then
      this:SetFrameStrata("BACKGROUND")
      this.strata = "BACKGROUND"
    end
  end

  local alpha = this.backdrop:GetAlpha()
  local content = tracker.buttons[1] and not tracker.buttons[1].empty and true or nil
  local goal = (content and not MouseIsOver(this)) and 0 or not content and not MouseIsOver(this) and 0.5 or 1
  if ceil(alpha * 10) ~= ceil(goal * 10) then
    this.backdrop:SetAlpha(alpha + ((goal - alpha) > 0 and 0.1 or (goal - alpha) < 0 and -0.1 or 0))
  end

  if pfQuestCompat.QuestWatchFrame:IsShown() then
    pfQuestCompat.QuestWatchFrame:Hide()
  end

  if tracker.mode == "QUEST_TRACKING" and GetQuestSortMode() == "distance" then
    if not this.distanceTick or this.distanceTick < GetTime() then
      this.distanceTick = GetTime() + 0.2
      UpdateQuestDistances()
    end
  else
    this.distanceTick = nil
  end
end)

-- Section collapse/expand emits QUEST_LOG_UPDATE. Refresh on that event
-- instead of scanning the full quest log from the map tracker's OnUpdate.
tracker:RegisterEvent("QUEST_LOG_UPDATE")
tracker:RegisterEvent("QUEST_ACCEPTED")
tracker:RegisterEvent("QUEST_REMOVED")
tracker:RegisterEvent("ZONE_CHANGED_NEW_AREA")
tracker:SetScript("OnEvent", function()
  if event == "PLAYER_ENTERING_WORLD" then
    -- update font sizes according to config
    fontsize = tonumber(pfQuest_config["trackerfontsize"]) or 12
    entryheight = ceil(fontsize * 1.6)

    -- restore tracker state
    if pfQuest_config["showtracker"] and pfQuest_config["showtracker"] == "0" then
      this:Hide()
    else
      this:Show()
    end
    this.logPending = true
    UpdateSortButton()
    UpdateZoneButton()
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    if IsTrackerCurrentZoneOnly() then
      this:ScheduleLayout()
    end
  elseif event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" or event == "QUEST_LOG_UPDATE" then
    if event == "QUEST_ACCEPTED" and type(arg1) == "number" then
      this.acceptedIDs[arg1] = true
    elseif event == "QUEST_REMOVED" then
      this.acceptedIDs[arg1] = nil
    end
    this.logPending = true
    this:ScheduleLayout()
  end
end)

tracker:SetScript("OnShow", function()
  pfQuest_config["showtracker"] = "1"

  -- load tracker position if exists
  if pfQuest_config.trackerpos then
    this:ClearAllPoints()
    this:SetPoint(unpack(pfQuest_config.trackerpos))
  end
end)

tracker:SetScript("OnHide", function()
  pfQuest_config["showtracker"] = "0"
end)

tracker.buttons = {}
tracker.buttonByKey = {}
tracker.logByID = {}
tracker.acceptedIDs = {}
tracker.mode = "QUEST_TRACKING"

tracker.backdrop = CreateFrame("Frame", nil, tracker)
tracker.backdrop:SetAllPoints(tracker)
tracker.backdrop.bg = tracker.backdrop:CreateTexture(nil, "BACKGROUND")
tracker.backdrop.bg:SetTexture(0, 0, 0, 0.2)
tracker.backdrop.bg:SetAllPoints()

do -- button panel
  tracker.panel = CreateFrame("Frame", nil, tracker.backdrop)
  tracker.panel:SetPoint("TOPLEFT", 0, 0)
  tracker.panel:SetPoint("TOPRIGHT", 0, 0)
  tracker.panel:SetHeight(panelheight)

  local anchors = {}
  local buttons = {}
  local function CreateButton(icon, anchor, tooltip, func)
    anchors[anchor] = anchors[anchor] and anchors[anchor] + 1 or 0
    local pos = 1 + (panelheight + 1) * anchors[anchor]
    pos = anchor == "TOPLEFT" and pos or pos * -1
    local func = func

    local b = CreateFrame("Button", nil, tracker.panel)
    b.tooltip = tooltip
    b.icon = b:CreateTexture(nil, "BACKGROUND")
    b.icon:SetAllPoints()
    b.icon:SetTexture(pfQuestConfig.path .. "\\img\\tracker_" .. icon)
    if table.getn(buttons) == 0 then
      b.icon:SetVertexColor(0.2, 1, 0.8)
    end

    b:SetPoint(anchor, pos, -1)
    b:SetWidth(panelheight - 2)
    b:SetHeight(panelheight - 2)

    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", HideTooltip)

    if anchor == "TOPLEFT" then
      table.insert(buttons, b)
      b:SetScript("OnClick", function()
        if func then
          func()
        end
        for id, button in pairs(buttons) do
          button.icon:SetVertexColor(1, 1, 1)
        end
        this.icon:SetVertexColor(0.2, 1, 0.8)
      end)
    else
      b:SetScript("OnClick", func)
    end

    return b
  end

  tracker.btnquest = CreateButton("quests", "TOPLEFT", pfQuest_Loc["Show Current Quests"], function()
    tracker.mode = "QUEST_TRACKING"
    UpdateSortButton()
    UpdateZoneButton()
    pfMap:UpdateNodes()
  end)

  tracker.btndatabase = CreateButton("database", "TOPLEFT", pfQuest_Loc["Show Database Results"], function()
    tracker.mode = "DATABASE_TRACKING"
    UpdateSortButton()
    UpdateZoneButton()
    pfMap:UpdateNodes()
  end)

  tracker.btngiver = CreateButton("giver", "TOPLEFT", pfQuest_Loc["Show Quest Givers"], function()
    tracker.mode = "GIVER_TRACKING"
    UpdateSortButton()
    UpdateZoneButton()
    pfMap:UpdateNodes()
  end)

  tracker.btnzone = CreateFrame("Button", nil, tracker.panel)
  tracker.btnzone:SetPoint("TOPRIGHT", -86, -1)
  tracker.btnzone:SetWidth(panelheight - 2)
  tracker.btnzone:SetHeight(panelheight - 2)
  tracker.btnzone.tooltip = "Current Zone Filter"
  tracker.btnzone.bg = tracker.btnzone:CreateTexture(nil, "BACKGROUND")
  tracker.btnzone.bg:SetAllPoints()
  tracker.btnzone.bg:SetTexture(0, 0, 0, 0)
  tracker.btnzone.label = tracker.btnzone:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  tracker.btnzone.label:SetAllPoints()
  tracker.btnzone.label:SetFont(pfUI.font_default, 11)
  tracker.btnzone.label:SetText("Z")
  tracker.btnzone.label:SetTextColor(0.9, 0.9, 0.9, 1)
  tracker.btnzone:SetScript("OnEnter", ShowTooltip)
  tracker.btnzone:SetScript("OnLeave", HideTooltip)
  tracker.btnzone:SetScript("OnClick", function()
    pfQuest_config["trackercurrentzone"] = IsTrackerCurrentZoneOnly() and "0" or "1"
    UpdateZoneButton()
    tracker:DoLayout()
    if MouseIsOver(this) then
      ShowTooltip()
    end
  end)

  tracker.btnsort = CreateFrame("Button", nil, tracker.panel)
  tracker.btnsort:SetPoint("TOPRIGHT", -69, -1)
  tracker.btnsort:SetWidth(panelheight - 2)
  tracker.btnsort:SetHeight(panelheight - 2)
  tracker.btnsort.tooltip = "Quest Sort"
  tracker.btnsort.bg = tracker.btnsort:CreateTexture(nil, "BACKGROUND")
  tracker.btnsort.bg:SetAllPoints()
  tracker.btnsort.bg:SetTexture(0, 0, 0, 0)
  tracker.btnsort.label = tracker.btnsort:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  tracker.btnsort.label:SetAllPoints()
  tracker.btnsort.label:SetFont(pfUI.font_default, 11)
  tracker.btnsort.label:SetTextColor(0.9, 0.9, 0.9, 1)
  tracker.btnsort:SetScript("OnEnter", ShowTooltip)
  tracker.btnsort:SetScript("OnLeave", HideTooltip)
  tracker.btnsort:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  tracker.btnsort:SetScript("OnClick", function()
    if arg1 == "RightButton" and GetQuestSortMode() == "level" then
      pfQuest_config["trackerquestsortreverse"] = IsLevelSortAscending() and "0" or "1"
      UpdateSortButton()
      tracker.needsSort = true
      tracker:DoLayout()
      return
    end

    pfQuest_config["trackerquestsort"] = GetQuestSortMode() == "distance" and "level" or "distance"
    UpdateSortButton()
    tracker.needsSort = true
    -- Nearest-first is an explicit action: calculate the current map's
    -- route distances now instead of waiting for the route's movement tick.
    if pfQuest.route and pfQuest.route.UpdateDistances then
      pfQuest.route:UpdateDistances()
    end
    UpdateQuestDistances()
    tracker.distanceTick = GetTime() + 0.2
    tracker:DoLayout()
  end)

  tracker.btnclose = CreateButton("close", "TOPRIGHT", pfQuest_Loc["Close Tracker"], function()
    DEFAULT_CHAT_FRAME:AddMessage(
      pfQuest_Loc["|cff33ffccpf|cffffffffQuest: Tracker is now hidden. Type `/db tracker` to show."]
    )
    tracker:Hide()
  end)

  tracker.btnsettings = CreateButton("settings", "TOPRIGHT", pfQuest_Loc["Open Settings"], function()
    if pfQuestConfig then
      pfQuestConfig:Show()
    end
  end)

  tracker.btnclean = CreateButton("clean", "TOPRIGHT", pfQuest_Loc["Clean Database Results"], function()
    pfMap:DeleteNode("PFDB")
    pfMap:UpdateNodes()
  end)

  tracker.btnsearch = CreateButton("search", "TOPRIGHT", pfQuest_Loc["Open Database Browser"], function()
    if pfBrowser then
      pfBrowser:Show()
    end
  end)
end

function tracker.ButtonEnter()
  pfMap.highlight = (tracker.mode ~= "QUEST_TRACKING" or not this.node.dummy) and this.title or nil
  tracker.ButtonUpdate(this)
  ShowTooltip()
end

function tracker.ButtonLeave()
  pfMap.highlight = nil
  tracker.ButtonUpdate(this)
  HideTooltip()
end

function tracker.ButtonUpdate(button)
  local button = button or this
  local alpha = tonumber((pfQuest_config["trackeralpha"] or 0.2)) or 0.2

  if not button.alpha or button.alpha ~= alpha then
    button.bg:SetTexture(0, 0, 0, alpha)
    button.bg:SetAlpha(alpha)
    button.alpha = alpha
  end

  if pfMap.highlight and pfMap.highlight == button.title then
    if not button.highlight then
      button.bg:SetTexture(1, 1, 1, math.max(0.2, alpha))
      button.bg:SetAlpha(math.max(0.5, alpha))
      button.highlight = true
    end
  elseif button.highlight then
    button.bg:SetTexture(0, 0, 0, alpha)
    button.bg:SetAlpha(alpha)
    button.highlight = nil
  end
end

function tracker.ButtonClick()
  if arg1 == "RightButton" then
    if tracker.mode == "QUEST_TRACKING" then
      pfQuestOpenQuest(this.questid)
      return
    end
    for questid, data in pairs(pfQuest.questlog) do
      if data.title == this.title then
        -- show questlog
        pfQuestOpenQuest(C_QuestLog.GetQuestIDForLogIndex(data.qlogid))
        break
      end
    end
  elseif IsShiftKeyDown() then
    if tracker.mode == "QUEST_TRACKING" and this.node.dummy then return end
    -- mark as done if node is quest and not in questlog
    if tracker.mode ~= "QUEST_TRACKING" and this.node.questid and not this.node.qlogid then
      -- mark as done in history
      pfQuest_history[this.node.questid] = { time(), UnitLevel("player") }
      UIErrorsFrame:AddMessage(
        string.format("The Quest |cffffcc00[%s]|r (id:%s) is now marked as done.", this.title, this.node.questid),
        1,
        1,
        1
      )
    end

    pfMap:DeleteNode(this.node.addon, this.title)
    pfMap:UpdateNodes()

    pfQuest.updateQuestGivers = true
  elseif IsControlKeyDown() and not WorldMapFrame:IsShown() then
    -- show world map
    pfQuestOpenWorldMap()
  elseif IsControlKeyDown() and pfQuest_config["spawncolors"] == "0" then
    if tracker.mode == "QUEST_TRACKING" and this.node.dummy then return end
    -- switch color
    pfQuest_colors[this.title] = { pfMap.str2rgb(this.title .. GetTime()) }
    pfMap:RefreshPinColor(this.title)
    pfMap:UpdateNodes()
  elseif expand_states[this.questid or this.title] == 0 then
    expand_states[this.questid or this.title] = 1
    manual_expand_states[this.questid or this.title] = true
    tracker.ButtonEvent(this)
  elseif expand_states[this.questid or this.title] == 1 then
    expand_states[this.questid or this.title] = 0
    manual_expand_states[this.questid or this.title] = true
    tracker.ButtonEvent(this)
  end
end

local function trackersort(a, b)
  if a.empty then
    return false
  elseif b.empty then
    return true
  elseif (a.tracked and 1 or -1) ~= (b.tracked and 1 or -1) then
    return (a.tracked and 1 or -1) > (b.tracked and 1 or -1)
  elseif tracker.mode == "QUEST_TRACKING" and GetQuestSortMode() == "distance"
      and (a.distance or DIST_FAR) ~= (b.distance or DIST_FAR) then
    return (a.distance or DIST_FAR) < (b.distance or DIST_FAR)
  elseif (a.level or -1) ~= (b.level or -1) then
    if tracker.mode == "QUEST_TRACKING" and IsLevelSortAscending() then
      return (a.level or -1) < (b.level or -1)
    end
    return (a.level or -1) > (b.level or -1)
  elseif tracker.mode == "QUEST_TRACKING" and (a.distance or DIST_FAR) ~= (b.distance or DIST_FAR) then
    return (a.distance or DIST_FAR) < (b.distance or DIST_FAR)
  elseif (a.perc or -1) ~= (b.perc or -1) then
    return (a.perc or -1) > (b.perc or -1)
  elseif (a.title or "") ~= (b.title or "") then
    return (a.title or "") < (b.title or "")
  else
    return false
  end
end

function tracker.ButtonEvent(self)
  local self = self or this
  local title = self.title
  local node = self.node
  local id = self.id
  local qid = self.questid

  self:SetHeight(0)

  -- we got an event on a hidden button
  if not title then
    return
  end
  if self.empty then
    return
  end

  self:SetHeight(entryheight)

  -- initialize and hide all objectives
  self.objectives = self.objectives or {}
  for id, obj in pairs(self.objectives) do
    obj:Hide()
  end

  -- update button icon
  if node.texture then
    self.icon:SetTexture(node.texture)

    local r, g, b = unpack(node.vertex or { 0, 0, 0 })
    if r > 0 or g > 0 or b > 0 then
      self.icon:SetVertexColor(unpack(node.vertex))
    else
      self.icon:SetVertexColor(1, 1, 1, 1)
    end
  elseif pfQuest_config["spawncolors"] == "1" then
    self.icon:SetTexture(pfQuestConfig.path .. "\\img\\available_c")
    self.icon:SetVertexColor(1, 1, 1, 1)
  else
    self.icon:SetTexture(pfQuestConfig.path .. "\\img\\node")
    self.icon:SetVertexColor(pfMap.str2rgb(title))
  end

  if tracker.mode == "QUEST_TRACKING" then
    local info = tracker.logByID[qid]
    if not info then return end
    local level = info.level
    local objectives = C_QuestLog.GetQuestObjectives(qid) or {}
    local complete = C_QuestLog.IsComplete(qid)
    local color = pfQuestCompat.GetDifficultyColor(level)
    local cur, max = 0, 0
    for _, objective in ipairs(objectives) do
      local goal = math.max(1, objective.numRequired or 0)
      max = max + goal
      cur = cur + (objective.finished and goal or math.min(goal, objective.numFulfilled or 0))
    end
    if complete then
      self.icon:SetTexture(pfQuestConfig.path .. "\\img\\complete_c")
      self.icon:SetVertexColor(1, 1, 1, 1)
      cur, max = 1, 1
    end
    max = math.max(1, max)
    local percent = cur / max * 100
    if expand_states[qid] == nil then
      expand_states[qid] = pfQuest_config["trackerexpand"] == "1" and 1 or 0
    end
    if expand_states[qid] == 1 or (percent > 0 and percent < 100) then
      self:SetHeight(entryheight + #objectives * fontsize)
      for i, objective in ipairs(objectives) do
        if not self.objectives[i] then
          self.objectives[i] = self:CreateFontString(nil, "HIGH", "GameFontNormal")
          self.objectives[i]:SetFont(pfUI.font_default, fontsize)
          self.objectives[i]:SetJustifyH("LEFT")
          self.objectives[i]:SetPoint("TOPLEFT", 20, -fontsize * i - 6)
          self.objectives[i]:SetPoint("TOPRIGHT", -10, -fontsize * i - 6)
        end

        local goal = objective.numRequired or 0
        if objective.finished then
          self.objectives[i]:SetTextColor(0, 1, 0)
        elseif goal > 0 then
          self.objectives[i]:SetTextColor(pfMap.tooltip:GetColor(objective.numFulfilled or 0, goal))
        else
          self.objectives[i]:SetTextColor(0.8, 0.8, 0.8)
        end
        self.objectives[i]:SetText("|cffffffff- " .. (objective.text or ""))
        self.objectives[i]:Show()
      end
    end

    local r, g, b = pfMap.tooltip:GetColor(cur, max)
    local colorperc = string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
    local tag = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(qid)
    local suffix = ""
    if tag and Enum and Enum.QuestTag then
      if tag.tagID == Enum.QuestTag.Dungeon then suffix = "D"
      elseif tag.tagID == Enum.QuestTag.Group then suffix = "+" end
    end
    local showlevel = pfQuest_config["trackerlevel"] == "1" and "[" .. (level or "??") .. suffix .. "] "
      or ""

    self.tracked = C_QuestLog.GetQuestWatchType(qid) ~= nil
    -- The tracker sort uses the numeric quest level. Keep it on the quest
    -- button just as giver entries do, otherwise level-first compares every
    -- quest as an unset value.
    self.level = tonumber(level)
    self.perc = percent
    self.text:SetText(
      string.format("%s%s |cffaaaaaa(%s%s%%|cffaaaaaa)|r", showlevel, title or "", colorperc or "", ceil(percent))
    )
    self.text:SetTextColor(color.r, color.g, color.b)
    self.tooltip =
      pfQuest_Loc["|cff33ffcc<Click>|r Unfold/Fold Objectives\n|cff33ffcc<Right-Click>|r Show In QuestLog\n|cff33ffcc<Ctrl-Click>|r Show Map / Toggle Color\n|cff33ffcc<Shift-Click>|r Hide Nodes"]
  elseif tracker.mode == "GIVER_TRACKING" then
    local level = node.qlvl or node.level or UnitLevel("player")
    local color = pfQuestCompat.GetDifficultyColor(level)

    -- red quests
    if node.qmin and node.qmin > UnitLevel("player") then
      color = { r = 1, g = 0, b = 0 }
    end

    -- detect daily quests
    if node.qmin and node.qlvl and math.abs(node.qmin - node.qlvl) >= 30 then
      level, color = 0, { r = 0.2, g = 0.8, b = 1 }
    end

    local showlevel = pfQuest_config["trackerlevel"] == "1" and "[" .. (level or "??") .. "] " or ""
    self.text:SetTextColor(color.r, color.g, color.b)
    self.text:SetText(showlevel .. title)
    self.level = tonumber(level)
    self.tooltip =
      pfQuest_Loc["|cff33ffcc<Ctrl-Click>|r Show Map / Toggle Color\n|cff33ffcc<Shift-Click>|r Mark As Done"]
  elseif tracker.mode == "DATABASE_TRACKING" then
    self.text:SetText(title)
    self.text:SetTextColor(1, 1, 1, 1)
    self.text:SetTextColor(pfMap.str2rgb(title))
    self.tooltip = pfQuest_Loc["|cff33ffcc<Ctrl-Click>|r Show Map / Toggle Color\n|cff33ffcc<Shift-Click>|r Hide Nodes"]
  end

  -- Mark for sort instead of sorting immediately (deferred)
  tracker.needsSort = true
  tracker:ScheduleLayout()
  if not self.zoneHidden then
    self:Show()
  end
end

-- Separate function for layout (only called when needed)
-- Apply tracker presentation once, outside quest-event dispatch. Rows retain
-- their bindings; changing appearance never reloads quest or map data.
function tracker.ApplyAppearance(changes)
  if changes.trackerfontsize then
    local requested = tonumber(pfQuest_config.trackerfontsize)
    fontsize = requested and requested > 0 and requested or 12
    entryheight = ceil(fontsize * 1.6)
  end
  if changes.trackerexpand then
    local expanded = pfQuest_config.trackerexpand == "1" and 1 or 0
    for title in pairs(expand_states) do
      if not manual_expand_states[title] then expand_states[title] = expanded end
    end
  end
  if changes.trackercurrentzone then
    UpdateZoneButton()
  end
  local refreshContent = changes.trackerfontsize or changes.trackerlevel or changes.trackerexpand
  for _, button in pairs(tracker.buttons or {}) do
    if not button.empty and button.title then
      if changes.trackerfontsize then
        button.text:SetFont(pfUI.font_default, fontsize)
        for index, objective in pairs(button.objectives or {}) do
          objective:SetFont(pfUI.font_default, fontsize)
          objective:ClearAllPoints()
          objective:SetPoint("TOPLEFT", button, "TOPLEFT", 20, -fontsize * index - 6)
          objective:SetPoint("TOPRIGHT", button, "TOPRIGHT", -10, -fontsize * index - 6)
        end
      end
      if refreshContent then
        button.contentPending = nil
        tracker.ButtonEvent(button)
      end
      tracker.ButtonUpdate(button)
    end
  end
  tracker.DoLayout()
end

function tracker.DoLayout()
  -- Sort all tracker entries if needed
  if tracker.needsSort then
    sort(tracker.buttons, trackersort)
    tracker.needsSort = nil

    -- Sorting moves frame objects between numeric slots. Rebuild the reverse
    -- lookup so later updates address the frame that now owns each title.
    for title in pairs(tracker.buttonByKey) do
      tracker.buttonByKey[title] = nil
    end
    for id = 1, getn(tracker.buttons) do
      local button = tracker.buttons[id]
      if button and not button.empty and button.title then
        tracker.buttonByKey[ButtonKey(button.title, button.questid)] = id
      end
    end
  end

  -- resize window and align buttons
  local height = panelheight
  local width = 140
  local filterByZone = tracker.mode == "QUEST_TRACKING" and IsTrackerCurrentZoneOnly()
  local zoneQuests = filterByZone and GetCurrentZoneQuestSet() or nil

  for bid = 1, getn(tracker.buttons) do
    local button = tracker.buttons[bid]
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", 0, -height)
    button:SetPoint("TOPLEFT", tracker, "TOPLEFT", 0, -height)
    local visible = not button.empty
    if visible and filterByZone then
      local inZone = (button.questid and zoneQuests[button.questid])
        or (button.node and not button.node.dummy)
      if not inZone then
        visible = false
      end
    end
    button.zoneHidden = not visible
    if visible then
      button:Show()
      height = height + button:GetHeight()

      -- Cache GetStringWidth result (avoid calling twice)
      local textWidth = button.text:GetStringWidth()
      if textWidth > width then
        width = textWidth
      end

      for id, objective in pairs(button.objectives) do
        if objective:IsShown() then
          local objWidth = objective:GetStringWidth()
          if objWidth > width then
            width = objWidth
          end
        end
      end
    else
      button:Hide()
    end
  end

  width = min(width, 300) + 30
  tracker:SetWidth(width)

  -- Long titles and objectives wrap at the width cap. Stack every entry by
  -- its measured string heights so wrapped lines never overlap the next row.
  height = panelheight
  for bid = 1, getn(tracker.buttons) do
    local button = tracker.buttons[bid]
    if not button.empty and not button.zoneHidden then
      button:ClearAllPoints()
      button:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", 0, -height)
      button:SetPoint("TOPLEFT", tracker, "TOPLEFT", 0, -height)
      local y = 4 + max(fontsize, button.text:GetStringHeight() or fontsize) + 2
      local shown = false
      for index = 1, getn(button.objectives or {}) do
        local objective = button.objectives[index]
        if objective:IsShown() then
          shown = true
          objective:ClearAllPoints()
          objective:SetPoint("TOPLEFT", button, "TOPLEFT", 20, -y)
          objective:SetPoint("TOPRIGHT", button, "TOPRIGHT", -10, -y)
          y = y + max(fontsize, objective:GetStringHeight() or fontsize)
        end
      end
      if button:GetHeight() > 0 then
        button:SetHeight(shown and (y + 2) or max(entryheight, y + 2))
      end
      height = height + button:GetHeight()
    end
  end
  tracker:SetHeight(height)
end

function tracker:ScheduleLayout()
  self.layoutAt = GetTime() + 0.05
end

function tracker.ButtonAdd(title, node)
  if not title or not node then
    return
  end

  local questid = node.questid
  if tracker.mode == "QUEST_TRACKING" then
    local entry = questid and tracker.logByID[questid]
    if node.addon ~= "PFQUEST" or not entry then return end
    title = entry.title
  elseif tracker.mode == "GIVER_TRACKING" then -- skip everything that isn't a questgiver
    if node.addon ~= "PFQUEST" then
      return
    end
    -- break on already taken quests
    if not pfQuest.questlog or pfQuest.questlog[questid] then
      return
    end
    -- every layer above 2 is not a questgiver
    if not node.layer or node.layer > 2 then
      return
    end
  elseif tracker.mode == "DATABASE_TRACKING" then -- skip everything that isn't db query
    if node.addon ~= "PFDB" then
      return
    end
  end

  local id

  -- O(1) duplicate check via reverse map (replaces linear scan of tracker.buttons)
  local key = ButtonKey(title, questid)
  local existing = tracker.buttonByKey[key]
  if existing then
    local button = tracker.buttons[existing]
    if tracker.mode == "QUEST_TRACKING" and button.node and button.node.dummy and not node.dummy then
      id = existing
    elseif tracker.mode == "QUEST_TRACKING" and node.dummy and button.node and not button.node.dummy then
      return
    elseif node.dummy or not node.texture then
      id = existing -- node icon takes slot
    elseif node.cluster and (not button.node or button.node.texture) then
      id = existing -- cluster icon, acceptable
    else
      return -- no icon update needed
    end
  end

  if not id then
    -- use maxcount + 1 as default id
    id = table.getn(tracker.buttons) + 1

    -- detect a reusable button
    for bid, button in ipairs(tracker.buttons) do
      if button.empty then
        id = bid
        break
      end
    end
  end

  if tracker.mode ~= "QUEST_TRACKING" and id > 25 then
    return
  end

  -- create one if required
  if not tracker.buttons[id] then
    tracker.buttons[id] = CreateFrame("Button", "pfQuestMapButton" .. id, tracker)
    tracker.buttons[id]:SetHeight(entryheight)

    tracker.buttons[id].bg = tracker.buttons[id]:CreateTexture(nil, "BACKGROUND")
    tracker.buttons[id].bg:SetTexture(1, 1, 1, 0.2)
    tracker.buttons[id].bg:SetAllPoints()
    tracker.buttons[id].bg:SetAlpha(0)

    tracker.buttons[id].text = tracker.buttons[id]:CreateFontString("pfQuestIDButton", "HIGH", "GameFontNormal")
    tracker.buttons[id].text:SetFont(pfUI.font_default, fontsize)
    tracker.buttons[id].text:SetJustifyH("LEFT")
    tracker.buttons[id].text:SetPoint("TOPLEFT", 16, -4)
    tracker.buttons[id].text:SetPoint("TOPRIGHT", -10, -4)

    tracker.buttons[id].icon = tracker.buttons[id]:CreateTexture(nil, "BORDER")
    tracker.buttons[id].icon:SetPoint("TOPLEFT", 2, -4)
    tracker.buttons[id].icon:SetWidth(12)
    tracker.buttons[id].icon:SetHeight(12)

    tracker.buttons[id]:RegisterEvent("QUEST_WATCH_UPDATE")
    tracker.buttons[id]:RegisterEvent("QUEST_LOG_UPDATE")
    tracker.buttons[id]:RegisterEvent("QUEST_FINISHED")

    tracker.buttons[id]:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    tracker.buttons[id]:SetScript("OnEnter", tracker.ButtonEnter)
    tracker.buttons[id]:SetScript("OnLeave", tracker.ButtonLeave)
    tracker.buttons[id]:SetScript("OnEvent", function() this.contentPending = true end)
    tracker.buttons[id]:SetScript("OnClick", tracker.ButtonClick)
  end

  -- set required data
  tracker.buttons[id].empty = nil
  tracker.buttons[id].title = title
  tracker.buttons[id].node = node
  tracker.buttons[id].questid = questid

  -- keep reverse map in sync
  tracker.buttonByKey[key] = id

  -- reload button data
  tracker.ButtonEvent(tracker.buttons[id])
  tracker.ButtonUpdate(tracker.buttons[id])
end

function tracker.Reset()
  tracker:SetHeight(panelheight)
  tracker.questPoints = {}
  for id, button in pairs(tracker.buttons) do
    button.questid = nil
    button.level = nil
    button.title = nil
    button.perc = nil
    button.empty = true
    button.zoneHidden = nil
    button:SetHeight(0)
    button:Hide()
  end
  -- reverse map is only valid while buttons hold titles; clear on full reset
  for k in pairs(tracker.buttonByKey) do
    tracker.buttonByKey[k] = nil
  end

  tracker.SyncQuestRows()
end

function tracker.SyncQuestRows()
  if tracker.mode ~= "QUEST_TRACKING" then return end
  local entries = {}
  for _, info in NativeQuestLogEntries() do entries[info.questID] = info end
  -- A client filter can temporarily omit previously enumerated rows entirely.
  -- Retain one only while the native membership query confirms its quest ID.
  for questid, info in pairs(tracker.logByID) do
    if not entries[questid] and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(questid) then
      entries[questid] = info
    end
  end
  for questid in pairs(tracker.acceptedIDs) do
    if entries[questid] then
      tracker.acceptedIDs[questid] = nil
    elseif C_QuestLog.IsOnQuest(questid) then
      local title = C_QuestLog.GetTitleForQuestID(questid)
      if title then
        entries[questid] = {questID = questid, title = title, level = C_QuestLog.GetQuestDifficultyLevel(questid)}
        tracker.acceptedIDs[questid] = nil
      end
    end
  end
  tracker.logByID = entries
  for _, button in ipairs(tracker.buttons) do
    if not button.empty and not entries[button.questid] then
      if button.questid then tracker.buttonByKey[button.questid] = nil end
      button.empty, button.title = true, nil
      button:Hide()
      tracker.needsSort = true
    end
  end
  for questid, info in pairs(entries) do
    local id = tracker.buttonByKey[questid]
    if not id then
      tracker.ButtonAdd(info.title, {dummy = true, addon = "PFQUEST", questid = questid,
        texture = pfQuestConfig.path .. "\\img\\complete"})
    else
      local button = tracker.buttons[id]
      button.title = info.title
      button.contentPending = true
    end
  end
  tracker:ScheduleLayout()
end

-- make global available
pfQuest.tracker = tracker
