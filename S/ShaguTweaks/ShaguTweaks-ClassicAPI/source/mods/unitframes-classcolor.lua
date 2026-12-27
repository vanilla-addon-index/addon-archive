local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local hooksecurefunc = hooksecurefunc or ShaguTweaks.hooksecurefunc

local FALLBACK_CLASS_COLOR = { r = .5, g = .5, b = .5, a = 1 }
local MODERN_HEALTH_TEXTURE = "Interface\\AddOns\\ShaguTweaks\\img\\BlizzardRetailBar"

local module = ShaguTweaks:register({
  title = T["Unit Frame Class Colors"],
  description = T["Choose whether to class-color the names or health bars of player, target and party unit frames."],
  expansions = { ["vanilla"] = true },
  category = T["Unit Frames"],
  enabled = true,
  key = "unitFrameClassColors",
  labels = { T["Disabled"], T["Name"], T["Health Bar"] },
  values = { "disabled", "name", "health" },
  default = "disabled",
})

local function GetUnitClassColor(unit)
  local _, class = UnitClass(unit)
  local palette = ShaguTweaks.ModernClassColors or RAID_CLASS_COLORS
  return palette[class] or FALLBACK_CLASS_COLOR
end

local petColors = ShaguTweaks:register({
  title = T["Pets Use Owner Class Color"],
  description = T["Colors pet health bars by their owners' classes, including targeted pets whose owners can be identified."],
  expansions = { ["vanilla"] = true },
  category = T["Unit Frames"],
})

petColors.enable = function()
  local refresh = {}
  local function AddPetBar(bar, pet, owner)
    if not bar then return end
    local setColor = bar.SetStatusBarColor
    local function Apply()
      if not UnitExists(pet) or not UnitExists(owner) then return end
      local color = GetUnitClassColor(owner)
      setColor(bar, color.r, color.g, color.b, 1)
    end
    refresh[owner] = Apply
    ShaguTweaks.hooksecurefunc(bar, "SetStatusBarColor", Apply)
    Apply()
  end
  AddPetBar(PetFrameHealthBar, "pet", "player")
  for id = 1, MAX_PARTY_MEMBERS do
    AddPetBar(_G["PartyMemberFrame" .. id .. "PetFrameHealthBar"], "partypet" .. id, "party" .. id)
  end

  local function GetTargetOwner()
    if not UnitExists("target") then return end
    if UnitIsUnit("target", "pet") then return "player" end
    for id = 1, MAX_PARTY_MEMBERS do
      if UnitIsUnit("target", "partypet" .. id) then return "party" .. id end
    end
    local api = ShaguTweaks.API
    if api and api.UnitTokenFromGUID and _G.UnitIsPet and _G.UnitOwnerGUID and _G.UnitIsPet("target") then
      local guid = _G.UnitOwnerGUID("target")
      local owner = guid and api.UnitTokenFromGUID(guid)
      if owner and UnitIsPlayer(owner) then return owner end
    end
  end

  local function RefreshTarget() end
  if TargetFrameHealthBar then
    local bar = TargetFrameHealthBar
    local setColor = bar.SetStatusBarColor
    local r, g, b, a = bar:GetStatusBarColor()
    local targetColor
    RefreshTarget = function()
      local owner = GetTargetOwner()
      local previous = targetColor
      targetColor = owner and GetUnitClassColor(owner)
      if targetColor then
        setColor(bar, targetColor.r, targetColor.g, targetColor.b, 1)
      elseif previous then
        setColor(bar, r, g, b, a or 1)
      end
    end
    -- Big Health installs its setter hook later. Calls through the captured
    -- setter still reach this hook, so the owner color wins over reaction blue.
    ShaguTweaks.hooksecurefunc(bar, "SetStatusBarColor", function(_, red, green, blue, alpha)
      r, g, b, a = red, green, blue, alpha
      if targetColor then setColor(bar, targetColor.r, targetColor.g, targetColor.b, 1) end
    end)
    ShaguTweaks.hooksecurefunc("TargetFrame_CheckFaction", RefreshTarget)
    RefreshTarget()
  end

  local events = CreateFrame("Frame")
  events:RegisterEvent("UNIT_PET")
  events:RegisterEvent("PARTY_MEMBERS_CHANGED")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:SetScript("OnEvent", function()
    if event == "UNIT_PET" then
      local apply = refresh[arg1]
      if apply then apply() end
    else
      for _, apply in pairs(refresh) do apply() end
    end
    RefreshTarget()
  end)
end

local function SetTextColorIfChanged(fontString, r, g, b, a)
  local cr, cg, cb, ca = fontString:GetTextColor()
  if cr ~= r or cg ~= g or cb ~= b or ca ~= a then
    fontString:SetTextColor(r, g, b, a)
  end
end

local function SetVertexColorIfChanged(texture, r, g, b, a)
  local cr, cg, cb, ca = texture:GetVertexColor()
  if cr ~= r or cg ~= g or cb ~= b or ca ~= a then
    texture:SetVertexColor(r, g, b, a)
  end
end

local function UpdatePartyColors()
  for id = 1, MAX_PARTY_MEMBERS do
    local name = _G["PartyMemberFrame" .. id .. "Name"]
    if name then
      local color = GetUnitClassColor("party" .. id)
      SetTextColorIfChanged(name, color.r, color.g, color.b, 1)
    end
  end
end

local function TrackClassHealthBar(bar, unit)
  if not bar then return end
  local setColor = bar.SetStatusBarColor
  local r, g, b, a = bar:GetStatusBarColor()
  local color
  ShaguTweaks.hooksecurefunc(bar, "SetStatusBarColor", function(_, red, green, blue, alpha)
    r, g, b, a = red, green, blue, alpha
    if color then setColor(bar, color.r, color.g, color.b, 1) end
  end)
  return function()
    local previous = color
    color = (unit == "player" or UnitIsPlayer(unit)) and GetUnitClassColor(unit)
    if color ~= previous then bar:SetStatusBarColor(r, g, b, a or 1) end
  end
end

local function EnableHealthBarColors()
  local player = TrackClassHealthBar(PlayerFrameHealthBar, "player")
  local target = TrackClassHealthBar(TargetFrameHealthBar, "target")
  local party = {}
  for id = 1, MAX_PARTY_MEMBERS do
    local refresh = TrackClassHealthBar(_G["PartyMemberFrame" .. id .. "HealthBar"], "party" .. id)
    if refresh then table.insert(party, refresh) end
  end
  local function RefreshParty()
    for _, refresh in ipairs(party) do refresh() end
  end
  if target then hooksecurefunc("TargetFrame_CheckFaction", target) end
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("PARTY_MEMBERS_CHANGED")
  events:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" then
      if player then player() end
      if target then target() end
    end
    RefreshParty()
  end)
  if player then player() end
  if target then target() end
  RefreshParty()
end

module.enable = function(self)
  local mode = ShaguTweaks_config.unitFrameClassColors
  if mode == "health" then EnableHealthBarColors() end
  if mode ~= "name" then return end
  local bigHealth = ShaguTweaks_config and ShaguTweaks_config.unitFrameBigHealth
  local targetHasBigHealth = bigHealth == "target" or bigHealth == "both"
  local function UpdateTargetClassColor()
    if not TargetFrameNameBackground then return end

    local reaction = UnitReaction("target", "player")
    if UnitIsPlayer("target") then
      local color = GetUnitClassColor("target")
      SetVertexColorIfChanged(TargetFrameNameBackground,
        color.r, color.g, color.b, 1)
      TargetFrameNameBackground:Show()
    elseif reaction and reaction > 4 and (not ShaguTweaks.ModernClassColors or targetHasBigHealth) then
      TargetFrameNameBackground:Hide()
    else
      TargetFrameNameBackground:Show()
    end
  end

  -- Let Blizzard and other addons finish their target-faction handling first,
  -- then apply the class-color background instead of replacing the global.
  hooksecurefunc("TargetFrame_CheckFaction", UpdateTargetClassColor)

  local playerColor = GetUnitClassColor("player")

  -- add name background to player frame
  PlayerFrameNameBackground = PlayerFrame:CreateTexture(nil, "BACKGROUND")
  PlayerFrameNameBackground:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-LevelBackground")
  PlayerFrameNameBackground:SetWidth(119)
  PlayerFrameNameBackground:SetHeight(19)
  PlayerFrameNameBackground:SetPoint("TOPLEFT", 106, -22)
  PlayerFrameNameBackground:SetVertexColor(playerColor.r, playerColor.g, playerColor.b, 1)

  local wait = CreateFrame("Frame")
  wait:RegisterEvent("PLAYER_ENTERING_WORLD")
  wait:SetScript("OnEvent", function()
    local color = GetUnitClassColor("player")
    SetVertexColorIfChanged(PlayerFrameNameBackground,
      color.r, color.g, color.b, 1)
    this:UnregisterAllEvents()

    -- make sure to keep name background above frame shadow
    PlayerFrameNameBackground:SetDrawLayer("BORDER")
    TargetFrameNameBackground:SetDrawLayer("BORDER")
  end)

  -- add font outline
  local font, size = PlayerFrame.name:GetFont()
  PlayerFrame.name:SetFont(font, size, "NONE")
  TargetFrame.name:SetFont(font, size, "NONE")

  -- Update party name colors after the stock member refresh instead of
  -- replacing PartyMemberFrame_UpdateMember. Cached color writes avoid doing
  -- extra rendering work when the class did not change.
  hooksecurefunc("PartyMemberFrame_UpdateMember", UpdatePartyColors)

  UpdateTargetClassColor()
  UpdatePartyColors()
end


-- Retail resource artwork contains its own colors, including light-blue mana.
-- A white tint preserves those native colors and gradients.
local MODERN_POWER_TEXTURES = {
  [0] = "Interface\\AddOns\\ShaguTweaks\\img\\ModernPowerMana",
  [1] = "Interface\\AddOns\\ShaguTweaks\\img\\ModernPowerRage",
  [2] = "Interface\\AddOns\\ShaguTweaks\\img\\ModernPowerFocus",
  [3] = "Interface\\AddOns\\ShaguTweaks\\img\\ModernPowerEnergy",
}
local DEFAULT_BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"

local function GetModernPowerArtwork(unit, powerType, family)
  local texture = MODERN_POWER_TEXTURES[powerType]
  if not texture then return end
  if powerType == 0 then
    -- Vanilla mana slots are rectangular, including the smaller frames.
    return texture, "Class"
  end
  if family == "Player" then
    if powerType == 3 then
      local _, class = UnitClass(unit)
      if class == "ROGUE" or class == "DRUID" then return texture, "Class" end
    end
    return texture, ""
  end
  return texture, family
end

ShaguTweaks.GetModernPowerArtwork = GetModernPowerArtwork
ShaguTweaks.ModernUnitFrameHealthTexture = MODERN_HEALTH_TEXTURE

local function SetupModernPowerBars()
  local bars = {}

  local function ApplyPowerStyle(bar)
    local state = bars[bar]
    if not state then return end
    local unit = bar.unit or state.unit
    if not ShaguTweaks.ModernClassColors or not UnitExists(unit) then
      if state.background:IsShown() then state.background:Hide() end
      return
    end
    -- The druid's secondary bar stays mana while the primary bar is rage/energy.
    local powerType = state.powerType
    if powerType == nil then powerType = UnitPowerType(unit) end
    local texture, suffix = GetModernPowerArtwork(unit, powerType, state.family)
    if texture then
      if state.styleTexture ~= texture or state.styleSuffix ~= suffix then
        state.styleTexture, state.styleSuffix = texture, suffix
        state.wantedTexture = texture .. suffix
      end
      local wanted = state.wantedTexture
      local current = bar:GetStatusBarTexture()
      if not current or current:GetTexture() ~= wanted then bar:SetStatusBarTexture(wanted) end
      if not state.background:IsShown() then state.background:Show() end
      -- Call the method captured before our hook to avoid recursive updates.
      local r, g, b, a = bar:GetStatusBarColor()
      if not r or math.abs(r - 1) > .0001 or math.abs(g - 1) > .0001
        or math.abs(b - 1) > .0001 or not a or math.abs(a - 1) > .0001 then
        state.setColor(bar, 1, 1, 1, 1)
      end
    else
      -- Unknown/custom power types retain their original texture and tint.
      local current = bar:GetStatusBarTexture()
      if not current or current:GetTexture() ~= state.originalTexture then
        bar:SetStatusBarTexture(state.originalTexture)
      end
      if state.background:IsShown() then state.background:Hide() end
    end
  end

  local definitions = {
    {"PlayerFrameManaBar", "player", "Player"},
    {"PlayerFrameAlternatePowerBar", "player", "Player", 0},
    {"TargetFrameManaBar", "target", "Target"},
    {"PetFrameManaBar", "pet", "Small"},
    {"TargetofTargetManaBar", "targettarget", "Small"},
  }
  for id = 1, MAX_PARTY_MEMBERS do
    table.insert(definitions, {"PartyMemberFrame" .. id .. "ManaBar", "party" .. id, "Party"})
  end
  for _, definition in ipairs(definitions) do
    local bar = _G[definition[1]]
    if bar then
      local texture = bar:GetStatusBarTexture()
      -- Opaque black behind the native alpha edges prevents the old frame's
      -- colored backing from changing the retail gradient's apparent color.
      local background = bar:CreateTexture(nil, "BACKGROUND")
      background:SetAllPoints(bar)
      background:SetTexture(0, 0, 0)
      background:Hide()
      bars[bar] = {
        unit = definition[2],
        family = definition[3],
        powerType = definition[4],
        background = background,
        setColor = bar.SetStatusBarColor,
        originalTexture = (texture and texture:GetTexture()) or DEFAULT_BAR_TEXTURE,
      }
      hooksecurefunc(bar, "SetStatusBarColor", function() ApplyPowerStyle(bar) end)
    end
  end

  local function RefreshPowerBars()
    for bar in pairs(bars) do ApplyPowerStyle(bar) end
  end
  -- Vanilla refreshes power type here. Appending preserves the normal frame
  -- updates, including shapeshifts and targets with a different power type.
  hooksecurefunc("UnitFrame_UpdateManaType", function(frame)
    -- Clients use either an explicit unit frame or the legacy `this` context.
    if type(frame) ~= "table" then frame = this end
    if not frame then return end
    if bars[frame] then ApplyPowerStyle(frame); return end
    if frame.manabar and bars[frame.manabar] then ApplyPowerStyle(frame.manabar); return end
    if not frame.unit then return end
    for bar, state in pairs(bars) do
      if (bar.unit or state.unit) == frame.unit then ApplyPowerStyle(bar) end
    end
  end)
  RefreshPowerBars()
  return RefreshPowerBars
end

local modern = ShaguTweaks:register({
  title = "Modern Class Colors",
  description = T["Use modern class colors and retail bar textures in unit frames and tooltips. Choose Name or Health Bar in Unit Frame Class Colors to apply the palette to unit frames."],
  expansions = { ["vanilla"] = true },
  category = T["Interface"],
  enabled = nil,
})

modern.enable = function(self)
  if self.installed then return end
  self.installed = true
  ShaguTweaks.ModernClassColors = {
    DRUID = {r=1, g=0.49, b=0.04},
    HUNTER = {r=0.67, g=0.83, b=0.45},
    MAGE = {r=0.25, g=0.78, b=0.92},
    PALADIN = {r=0.96, g=0.55, b=0.73},
    PRIEST = {r=1, g=1, b=1},
    ROGUE = {r=1, g=0.96, b=0.41},
    SHAMAN = {r=0, g=0.44, b=0.87},
    WARLOCK = {r=0.53, g=0.53, b=0.93},
    WARRIOR = {r=0.78, g=0.61, b=0.43},
  }
  local RefreshPowerBars = SetupModernPowerBars()
  -- Refresh after every module has initialized, regardless of enable order.
  local deferred = CreateFrame("Frame")
  deferred:SetScript("OnUpdate", function()
    this:SetScript("OnUpdate", nil)
    this:Hide()
    RefreshPowerBars()
    for _, prefix in ipairs({"PlayerFrame", "TargetFrame", "PetFrame", "TargetofTarget", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4"}) do
      local bar = _G[prefix .. "HealthBar"]
      if bar then
        local r, g, b, a = bar:GetStatusBarColor()
        bar:SetStatusBarTexture(MODERN_HEALTH_TEXTURE)
        local red, green, blue, alpha = bar:GetStatusBarColor()
        if r ~= red or g ~= green or b ~= blue or a ~= alpha then
          bar:SetStatusBarColor(r, g, b, a or 1)
        end
      end
    end
    local bigHealth = ShaguTweaks_config and ShaguTweaks_config.unitFrameBigHealth
    if TargetFrameNameBackground and bigHealth ~= "target" and bigHealth ~= "both" then
      TargetFrameNameBackground:SetTexture(MODERN_HEALTH_TEXTURE)
      TargetFrameNameBackground:SetTexCoord(0, 1, 0, 1)
    end
    if PlayerFrameNameBackground then
      if bigHealth ~= "player" and bigHealth ~= "both" then
        PlayerFrameNameBackground:SetTexture(MODERN_HEALTH_TEXTURE)
        PlayerFrameNameBackground:SetTexCoord(0, 1, 0, 1)
      end
      local color = GetUnitClassColor("player")
      PlayerFrameNameBackground:SetVertexColor(color.r, color.g, color.b, 1)
    end
    if TargetFrame_CheckFaction and UnitExists("target") then TargetFrame_CheckFaction() end
    if ShaguTweaks_config and ShaguTweaks_config.unitFrameClassColors == "name" then
      UpdatePartyColors()
    end
    -- Big Health reads its tint from the name background.
    if PlayerFrameNameBackground and PlayerFrameHealthBar then
      local r, g, b, a = PlayerFrameHealthBar:GetStatusBarColor()
      PlayerFrameHealthBar:SetStatusBarColor(r, g, b, a)
    end
  end)
end
