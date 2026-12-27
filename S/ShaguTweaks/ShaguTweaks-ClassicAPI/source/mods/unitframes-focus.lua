local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API

local module = ShaguTweaks:register({
  title = T["Focus Frame"],
  description = T["Shows your focus in a smaller copy of the default target frame. Left-click to target it or right-click to clear it."],
  expansions = { ["vanilla"] = true },
  category = T["Unit Frames"],
  enabled = nil,
})

-- Geometry of the default 1.12 target frame. The focus frame is that frame
-- drawn at a smaller scale.
local SCALE = .8
local statusTexture = "Interface\\TargetingFrame\\UI-StatusBar"
local frameTextures = {
  normal = "Interface\\TargetingFrame\\UI-TargetingFrame",
  elite = "Interface\\TargetingFrame\\UI-TargetingFrame-Elite",
  rare = "Interface\\TargetingFrame\\UI-TargetingFrame-Rare",
  rareelite = "Interface\\TargetingFrame\\UI-TargetingFrame-Rare-Elite",
}
frameTextures.worldboss = frameTextures.elite

local function CreateBar(frame, top)
  local bar = CreateFrame("StatusBar", nil, frame)
  bar:SetWidth(119)
  bar:SetHeight(12)
  bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -106, -top)
  bar:SetStatusBarTexture(statusTexture)
  bar.texturePath = statusTexture
  local background = bar:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints(bar)
  background:SetTexture(0, 0, 0, .5)
  bar.background = background
  return bar
end

local function ApplyBarArtwork(bar, modernTexture)
  local texture = modernTexture or statusTexture
  if bar.texturePath ~= texture then
    bar.texturePath = texture
    bar:SetStatusBarTexture(texture)
    bar.background:SetTexture(0, 0, 0, modernTexture and 1 or .5)
  end
end

local function UpdateBar(bar, value, maximum)
  value, maximum = value or 0, math.max(1, maximum or 0)
  local rangeChanged = bar.maximum ~= maximum
  if rangeChanged then
    bar.maximum = maximum
    bar:SetMinMaxValues(0, maximum)
  end
  if rangeChanged or bar.value ~= value then
    bar.value = value
    bar:SetValue(value)
  end
end

module.enable = function(self)
  if self.frame then return end

  local frame = CreateFrame("Button", "ShaguTweaksFocusFrame", UIParent)
  self.frame = frame
  frame:Hide()
  frame:SetScale(SCALE)
  frame:SetWidth(232)
  frame:SetHeight(100)
  frame:SetPoint("TOPLEFT", UIParent, "CENTER", 150 / SCALE, 140 / SCALE)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")

  local nameBackground = frame:CreateTexture(nil, "BACKGROUND")
  nameBackground:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-LevelBackground")
  nameBackground:SetWidth(119)
  nameBackground:SetHeight(19)
  nameBackground:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -106, -22)
  local portrait = frame:CreateTexture(nil, "BACKGROUND")
  portrait:SetWidth(64)
  portrait:SetHeight(64)
  portrait:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -42, -12)
  frame.unit, frame.portrait = "focus", portrait
  local health = CreateBar(frame, 41)
  local power = CreateBar(frame, 52)

  -- The artwork and text sit above the bars, as on the stock frame.
  local art = CreateFrame("Frame", nil, frame)
  art:SetAllPoints(frame)
  art:SetFrameLevel(health:GetFrameLevel() + 1)
  local border = art:CreateTexture(nil, "BORDER")
  border:SetTexture(frameTextures.normal)
  border:SetTexCoord(.09375, 1, 0, .78125)
  border:SetAllPoints(frame)
  frame.artwork = border
  local name = art:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  name:SetWidth(100)
  name:SetHeight(10)
  name:SetPoint("CENTER", frame, "CENTER", -50, 19)
  local level = art:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  level:SetPoint("CENTER", frame, "CENTER", 63, -16)
  local skull = art:CreateTexture(nil, "OVERLAY")
  skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
  skull:SetPoint("CENTER", level, "CENTER", 0, 0)
  skull:SetWidth(16)
  skull:SetHeight(16)
  skull:Hide()
  local healthText = health:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  healthText:SetPoint("CENTER", health, "CENTER", 0, 0)
  local unavailable = art:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  unavailable:SetPoint("CENTER", health, "BOTTOM", 0, 0)
  unavailable:SetText(T["Out of sight"])

  local guid, visible, focusName, healthPercent
  local function HideTooltip()
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
  end

  local function UpdatePortrait()
    SetPortraitTexture(portrait, "focus")
    if ShaguTweaks.ApplyUnitFramePortrait then ShaguTweaks.ApplyUnitFramePortrait(frame) end
  end

  local function UpdateIdentity()
    focusName = UnitName("focus") or focusName
    name:SetText(focusName or T["Focus"])
    border:SetTexture(frameTextures[UnitClassification("focus")] or frameTextures.normal)
    local classColor
    if ShaguTweaks_config and ShaguTweaks_config.unitFrameClassColors == "name" and UnitIsPlayer("focus") then
      local _, class = UnitClass("focus")
      classColor = (ShaguTweaks.ModernClassColors or RAID_CLASS_COLORS)[class]
    end
    if classColor then
      nameBackground:SetVertexColor(classColor.r, classColor.g, classColor.b, 1)
    elseif UnitSelectionColor then
      nameBackground:SetVertexColor(UnitSelectionColor("focus"))
    end
    local unitLevel = UnitLevel("focus")
    if (unitLevel and unitLevel < 0) or UnitClassification("focus") == "worldboss" then
      level:Hide()
      skull:Show()
    else
      skull:Hide()
      level:SetText(unitLevel or "")
      level:Show()
    end
    ApplyBarArtwork(health, ShaguTweaks.ModernClassColors and ShaguTweaks.ModernUnitFrameHealthTexture)

    local color
    local mode = ShaguTweaks_config.unitFrameClassColors
    if (mode == "name" or mode == "health") and UnitIsPlayer("focus") then
      local _, class = UnitClass("focus")
      local palette = ShaguTweaks.ModernClassColors or RAID_CLASS_COLORS
      color = palette and palette[class]
    end
    health:SetStatusBarColor(color and color.r or 0, color and color.g or 1, color and color.b or 0)
  end

  local function UpdateHealth()
    local value, maximum = UnitHealth("focus") or 0, UnitHealthMax("focus") or 0
    UpdateBar(health, value, maximum)
    local percent = maximum > 0 and math.floor(value * 100 / maximum + .5) or 0
    if healthPercent ~= percent then
      healthPercent = percent
      healthText:SetText(percent .. "%")
    end
  end

  local unitPower = type(_G.UnitPower) == "function" and type(_G.UnitPowerMax) == "function" and _G.UnitPower or UnitMana
  local unitPowerMax = unitPower == _G.UnitPower and _G.UnitPowerMax or UnitManaMax
  local function UpdatePower()
    local maximum = unitPowerMax("focus") or 0
    if maximum <= 0 then power:Hide(); return end
    local powerType, powerToken = UnitPowerType("focus")
    local modern = ShaguTweaks.ModernClassColors ~= nil
    if power.powerType ~= powerType or power.powerToken ~= powerToken or power.modern ~= modern then
      local texture, suffix
      if modern then texture, suffix = ShaguTweaks.GetModernPowerArtwork("focus", powerType, "Target") end
      ApplyBarArtwork(power, texture and texture .. suffix)
      if texture then
        power:SetStatusBarColor(1, 1, 1)
      else
        local color = PowerBarColor and (PowerBarColor[powerToken] or PowerBarColor[powerType])
        power:SetStatusBarColor(color and color.r or 0, color and color.g or .45, color and color.b or 1)
      end
      power.powerType, power.powerToken, power.modern = powerType, powerToken, modern
    end
    UpdateBar(power, unitPower("focus"), maximum)
    power:Show()
  end

  local function RefreshVisibility(force)
    if not guid then return end
    local sight = UnitIsVisible("focus")
    sight = sight == true or sight == 1
    if sight == visible and not force then return end
    visible = sight
    if sight then
      unavailable:Hide()
      health:Show()
      UpdateIdentity()
      UpdatePortrait()
      UpdateHealth()
      UpdatePower()
    else
      HideTooltip()
      focusName = UnitName("focus") or focusName
      name:SetText(focusName or T["Focus"])
      portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
      if ShaguTweaks.ApplyUnitFramePortrait then ShaguTweaks.ApplyUnitFramePortrait(frame, true) end
      level:Hide(); skull:Hide(); health:Hide(); power:Hide()
      unavailable:Show()
    end
  end

  local events = CreateFrame("Frame")
  local sightEvents = CreateFrame("Frame")
  sightEvents:SetScript("OnEvent", function()
    if arg1 == guid then RefreshVisibility() end
  end)

  local function UpdateFocus()
    local current = API.UnitGUID("focus")
    if guid ~= current then
      HideTooltip()
      if guid then sightEvents:UnregisterGUIDEvent("UNIT_VISIBILITY_CHANGED") end
      guid, visible, focusName = current, nil, nil
      if guid then sightEvents:RegisterGUIDEvent("UNIT_VISIBILITY_CHANGED", guid) end
    end
    if not guid then frame:Hide(); return end
    -- Follow UI Palette like the stock unit-frame artwork does.
    local color = ShaguTweaks.UIBorder
    if ShaguTweaks.UIBorderOverride and border.SetDesaturated then border:SetDesaturated(true) end
    border:SetVertexColor(color and color.r or 1, color and color.g or 1, color and color.b or 1, 1)
    RefreshVisibility(true)
    frame:Show()
  end

  frame:SetScript("OnClick", function()
    if not guid or API.AreMoveModifiersDown() then return end
    if arg1 == "RightButton" then API.ClearFocus()
    elseif visible then TargetUnit("focus") end
  end)
  frame:SetScript("OnEnter", function()
    if not visible then return end
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetUnit("focus")
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", HideTooltip)
  frame:SetScript("OnHide", HideTooltip)

  local handlers = {
    UNIT_HEALTH = UpdateHealth, UNIT_MAXHEALTH = UpdateHealth,
    UNIT_NAME_UPDATE = UpdateIdentity, UNIT_LEVEL = UpdateIdentity,
    UNIT_CLASSIFICATION_CHANGED = UpdateIdentity,
    UNIT_PORTRAIT_UPDATE = UpdatePortrait, UNIT_MODEL_CHANGED = UpdatePortrait,
    UNIT_DISPLAYPOWER = UpdatePower,
    UNIT_POWER_UPDATE = UpdatePower, UNIT_MAXPOWER = UpdatePower,
  }
  for eventName in pairs(handlers) do
    API.RegisterUnitEvent(events, eventName, "focus")
  end
  events:RegisterEvent("PLAYER_FOCUS_CHANGED")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:SetScript("OnEvent", function()
    if event == "PLAYER_FOCUS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
      UpdateFocus()
    elseif visible and arg1 == "focus" then
      handlers[event]()
    end
  end)
  UpdateFocus()
end
