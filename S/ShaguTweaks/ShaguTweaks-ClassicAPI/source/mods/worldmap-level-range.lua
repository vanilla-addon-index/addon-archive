-- Adapted from LevelRange-Octo by Dusk-92, based on LevelRange by Bull3t.
-- See LICENSES/LevelRange-Octo.txt and THIRD_PARTY_NOTICES.md.
local T = ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["Level Range"],
  description = T["Shows zone levels, faction, dungeons, raids and fishing requirements on continent maps. Use /lr for options."],
  unavailable = function()
    if IsAddOnLoaded("LevelRange-Octo") or IsAddOnLoaded("LevelRange") or IsAddOnLoaded("LevelRange-Turtle") then
      return T["Disabled while standalone LevelRange is loaded."]
    end
  end,
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = false,
})

local optionKeys = { "toggle", "instances", "raids", "pvp", "fishing" }
local settingsBackdrop = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function ApplyBorder(frame)
  local border = ShaguTweaks.UIBorder or TOOLTIP_DEFAULT_COLOR
  if border then frame:SetBackdropBorderColor(border.r, border.g, border.b, 1) end
end

local function AddActivities(tooltip, heading, activities)
  if not activities then return end
  tooltip:AddLine(" ")
  tooltip:AddLine(heading, 1, 1, 1)
  for i = 1, table.getn(activities), 2 do
    tooltip:AddDoubleLine(activities[i], activities[i + 1], 1, 1, 1, .8, .6, 0)
  end
end

local function MapPosition(frame, cursorX, cursorY)
  local left, top = frame:GetLeft(), frame:GetTop()
  if not left or not top then return end
  local width, height, scale = frame:GetWidth(), frame:GetHeight(), frame:GetEffectiveScale()
  if width <= 0 or height <= 0 or scale <= 0 then return end
  local x = (cursorX / scale - left) / width
  local y = (top - cursorY / scale) / height
  if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

module.enable = function(self)
  if self.installed or self.unavailable() or not WorldMapButton or not WorldMapFrame
    or Cartographer or METAMAP_TITLE or (pfUI and pfUI.map) then return end
  self.installed = true

  local L, ranges, fishing, instances, raids, aliases = ShaguTweaks.LoadLevelRangeData()
  local faction
  local options = ShaguTweaks_config.LevelRangeOptions or {}
  ShaguTweaks_config.LevelRangeOptions = options
  local map, button = WorldMapFrame, WorldMapButton
  -- Native fullscreen hides UIParent. Keep the tooltip with the map, as
  -- standalone LevelRange does, so it stays visible in either layout.
  local tooltip = CreateFrame("GameTooltip", "ShaguTweaksLevelRangeTooltip", map, "GameTooltipTemplate")
  tooltip:Hide()
  local lastArea, lastContinent, lastAnchor
  local elapsed = 0

  local function HideTooltip()
    if tooltip:IsShown() then tooltip:Hide() end
    lastArea, lastContinent, lastAnchor = nil, nil, nil
  end

  local function UpdateTooltip()
    local continent = GetCurrentMapContinent()
    if options.toggle == false or not continent or continent <= 0 or GetCurrentMapZone() ~= 0 then
      HideTooltip()
      return
    end
    local anchor = button.zoomViewport or button
    local cursorX, cursorY = GetCursorPosition()
    if anchor ~= button and not MapPosition(anchor, cursorX, cursorY) then
      HideTooltip()
      return
    end
    local x, y = MapPosition(button, cursorX, cursorY)
    if not x then HideTooltip(); return end
    local area = UpdateMapHighlight(x, y)
    if lastArea == area and lastContinent == continent and lastAnchor == anchor then return end
    lastArea, lastContinent, lastAnchor = area, continent, anchor
    local name = area and string.gsub(area, "^%s*(.-)%s*$", "%1")
    local key = aliases[name] or name
    local range = ranges[key]
    if not range then tooltip:Hide(); return end

    tooltip:SetOwner(map, "ANCHOR_NONE")
    tooltip:SetText(key, 1, 1, 1)
    tooltip:AddLine(string.format(L.LEVELS, range[1], range[2]), .8, .6, 0)
    if options.fishing ~= false and fishing[key] then
      tooltip:AddLine(string.format(L.FLEVEL, fishing[key]), .8, .6, 0)
    end
    if options.pvp ~= false then
      faction = faction or UnitFactionGroup("player")
      if range[3] == "Contested" then
        tooltip:AddLine(L.CONTESTED, .8, .6, .4)
      elseif range[3] == faction then
        tooltip:AddLine(L.FRIENDLY, .2, .9, .2)
      elseif faction then
        tooltip:AddLine(L.HOSTILE, .9, .2, .2)
      end
    end
    if options.instances ~= false then AddActivities(tooltip, L.INSTANCESTEXT, instances[key]) end
    if options.raids ~= false then AddActivities(tooltip, L.RAIDSTEXT, raids[key]) end
    tooltip:ClearAllPoints()
    if FlightMapFrame then
      tooltip:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -8, 8)
    else
      tooltip:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", 8, 8)
    end
    tooltip:SetFrameStrata("TOOLTIP")
    tooltip:Show()
    ApplyBorder(tooltip)
  end

  -- Use the current canvas geometry even if switching layouts restarts the
  -- native button's update script or leaves its cached highlight behind.
  local update = CreateFrame("Frame", nil, map)
  update:SetScript("OnUpdate", function()
    elapsed = elapsed + arg1
    if elapsed < .1 then return end
    elapsed = 0
    UpdateTooltip()
  end)
  ShaguTweaks.HookScript(map, "OnHide", HideTooltip)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Update", HideTooltip)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", HideTooltip)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", HideTooltip)

  local panel, checkboxes
  local function RefreshOptions()
    if not panel or not panel:IsShown() then return end
    ApplyBorder(panel)
    for i, key in ipairs(optionKeys) do
      local check = checkboxes[i]
      check:SetChecked(options[key] ~= false)
      if i == 1 or options.toggle ~= false then check:Enable() else check:Disable() end
    end
  end

  local function ToggleOption(key)
    options[key] = options[key] == false
    HideTooltip()
    RefreshOptions()
  end

  local function ToggleOptions()
    if panel and panel:IsShown() then panel:Hide(); return end
    if not panel then
      panel = CreateFrame("Frame", "ShaguTweaksLevelRangeOptions", UIParent)
      panel:Hide()
      panel:SetFrameStrata("FULLSCREEN_DIALOG")
      panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
      panel:SetWidth(340)
      panel:SetHeight(220)
      panel:EnableMouse(1)
      panel:SetBackdrop(settingsBackdrop)
      panel:SetBackdropColor(.05, .05, .05, .95)
      panel:SetScript("OnShow", RefreshOptions)
      table.insert(UISpecialFrames, panel:GetName())

      local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      title:SetPoint("TOP", panel, "TOP", 0, -14)
      title:SetText(L.OPTIONS_TITLE)

      checkboxes = {}
      for i, key in ipairs(optionKeys) do
        local name = "ShaguTweaksLevelRangeOption" .. i
        local check = CreateFrame("CheckButton", name, panel, "OptionsCheckButtonTemplate")
        check:SetPoint("TOPLEFT", panel, "TOPLEFT", i == 1 and 18 or 35, -(32 + (i - 1) * 27))
        getglobal(name .. "Text"):SetText(L.OPTIONS[i])
        check.option = key
        check:SetScript("OnClick", function() ToggleOption(this.option) end)
        checkboxes[i] = check
      end

      local close = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
      close:SetPoint("BOTTOM", panel, "BOTTOM", 0, 12)
      close:SetWidth(90)
      close:SetHeight(22)
      close:SetText(L.OPTIONS_CLOSE)
      close:SetScript("OnClick", function() panel:Hide() end)
    end
    panel:Show()
  end

  SLASH_SHAGUTWEAKSLEVELRANGE1 = "/lr"
  SLASH_SHAGUTWEAKSLEVELRANGE2 = "/levelrange"
  SlashCmdList.SHAGUTWEAKSLEVELRANGE = function(text)
    local _, _, command = string.find(string.lower(text or ""), "^%s*(%S+)")
    if not command then ToggleOptions(); return end
    for _, key in ipairs(optionKeys) do
      if command == key then ToggleOption(key); return end
    end
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00" .. module.title .. ":|r /lr [toggle|instances|raids|pvp|fishing]")
  end
end
