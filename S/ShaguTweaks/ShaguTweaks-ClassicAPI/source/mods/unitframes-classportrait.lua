local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API or {}

local addonpath
local tocs = { "", "-master", "-tbc", "-wotlk" }
for _, name in pairs(tocs) do
  local current = string.format("ShaguTweaks%s", name)
  local _, title = GetAddOnInfo(current)
  if title then
    addonpath = "Interface\\AddOns\\" .. current
    break
  end
end

local artPath = (addonpath or "Interface\\AddOns\\ShaguTweaks") .. "\\img\\"
local CLASS_PORTRAIT_TEXTURE = artPath .. "UI-Classes-Circles"

local CLASS_ICON_TCOORDS = {
  ["WARRIOR"] = { 0, 0.25, 0, 0.25 },
  ["MAGE"] = { 0.25, 0.49609375, 0, 0.25 },
  ["ROGUE"] = { 0.49609375, 0.7421875, 0, 0.25 },
  ["DRUID"] = { 0.7421875, 0.98828125, 0, 0.25 },
  ["HUNTER"] = { 0, 0.25, 0.25, 0.5 },
  ["SHAMAN"] = { 0.25, 0.49609375, 0.25, 0.5 },
  ["PRIEST"] = { 0.49609375, 0.7421875, 0.25, 0.5 },
  ["WARLOCK"] = { 0.7421875, 0.98828125, 0.25, 0.5 },
  ["PALADIN"] = { 0, 0.25, 0.5, 0.75 },
  ["DEATHKNIGHT"] = { 0.25, .5, 0.5, .75 },
}

local module = ShaguTweaks:register({
  title = T["Unit Frame Portrait Style"],
  description = T["Choose the standard 2D portrait, an animated 3D portrait, or class icons for player units."],
  expansions = { ["vanilla"] = true },
  category = T["Unit Frames"],
  enabled = true,
  key = "unitFramePortraitStyle",
  labels = { T["Default"], T["Animated"], T["Class Icons"] },
  values = { "default", "animated", "class" },
  default = "default",
})

local function UpdateClassPortrait(frame, restoreNative)
  if not frame or not frame.unit or not frame.portrait then return end

  -- detect unit class or remove for non-player units
  local _, class = UnitClass(frame.unit)
  class = UnitIsPlayer(frame.unit) and class or nil

  -- Reapply after Blizzard's UnitFrame_Update: that function can replace the
  -- portrait texture even when the new target has the same class.
  if class then
    local iconCoords = CLASS_ICON_TCOORDS[class]
    if iconCoords then
      local wanted = CLASS_PORTRAIT_TEXTURE
      if frame.portrait:GetTexture() ~= wanted then frame.portrait:SetTexture(wanted) end
      local l, t, l2, b, r, t2, r2, b2 = frame.portrait:GetTexCoord()
      if l ~= iconCoords[1] or t ~= iconCoords[3] or l2 ~= iconCoords[1]
        or b ~= iconCoords[4] or r ~= iconCoords[2] or t2 ~= iconCoords[3]
        or r2 ~= iconCoords[2] or b2 ~= iconCoords[4] then
        frame.portrait:SetTexCoord(unpack(iconCoords))
      end
    end
  else
    if restoreNative and type(SetPortraitTexture) == "function" and UnitExists(frame.unit) then
      SetPortraitTexture(frame.portrait, frame.unit)
    end
    local l, t, l2, b, r, t2, r2, b2 = frame.portrait:GetTexCoord()
    if l ~= 0 or t ~= 0 or l2 ~= 0 or b ~= 1 or r ~= 1 or t2 ~= 0 or r2 ~= 1 or b2 ~= 1 then
      frame.portrait:SetTexCoord(0, 1, 0, 1)
    end
  end
end

-- Adapted from pfUI's PlayerModel portrait and deferred camera refresh (MIT).
local function UseNativePortrait(model)
  model:SetScript("OnUpdate", nil)
  model:Hide()
  model.background:Hide()
  model.edgeOverlay:Hide()
  model.identity = nil
  local restore = model.restorePortrait
  model.restorePortrait = nil
  if restore then model.portrait:Show() end
end

local function CanAnimate(unit)
  return UnitExists(unit) and UnitIsVisible(unit) and UnitIsConnected(unit)
end

-- PortraitEdgeFade.tga is laid out against these viewport proportions.
local viewportScale = .75 -- fraction of the native portrait diameter
local edgePadding = .1 -- fraction of the viewport half-size
local topInset = 1 -- keep stray model pixels underneath the upper rim

local function AnchorPortraitModel(model)
  local portrait = model.portrait
  local parent = portrait:GetParent()
  if model:GetParent() ~= parent then model:SetParent(parent) end
  if model.background:GetParent() ~= parent then model.background:SetParent(parent) end
  local level = parent:GetFrameLevel()
  model:SetFrameLevel(level)
  model.background:ClearAllPoints()
  model.background:SetAllPoints(portrait)
  local scale = model.clipped and .90 or viewportScale
  local halfSize = math.min(portrait:GetWidth(), portrait:GetHeight()) / 2 * scale
  local inset = model.clipped and 0 or topInset
  model:ClearAllPoints()
  model:SetPoint("TOPLEFT", portrait, "CENTER", -halfSize, halfSize - inset)
  model:SetPoint("BOTTOMRIGHT", portrait, "CENTER", halfSize, -halfSize)
  if model.clipped then return end

  model.edgeOverlay:SetFrameLevel(level + 1)
  -- Overdraw covers pixel snapping. Add the top inset back to keep the fade centered.
  local padding = halfSize * edgePadding
  model.edgeOverlay:ClearAllPoints()
  model.edgeOverlay:SetPoint("TOPLEFT", model, "TOPLEFT", -padding, padding + topInset)
  model.edgeOverlay:SetPoint("BOTTOMRIGHT", model, "BOTTOMRIGHT", padding, -padding)
end

local function LoadPortraitModel()
  local model = this
  model:SetScript("OnUpdate", nil)
  if not CanAnimate(model.unit) or model:SetUnit(model.unit) == false then
    UseNativePortrait(model)
    return
  end
  if model.SetPortraitZoom then
    model:SetPortraitZoom(1)
    if model.SetCamDistanceScale then model:SetCamDistanceScale(.98) end
  else
    model:SetCamera(0)
  end
  if model.restorePortrait == nil then
    -- Nil means the native portrait still owns its own visibility.
    model.restorePortrait = model.portrait:IsShown() and true or false
  end
  model.portrait:Hide()
  model.background:Show()
  -- ClassicAPI keeps the clip across SetUnit calls. Register once after binding.
  if model.clipped == nil then
    model.clipped = model.SetPortraitClip and model:SetPortraitClip(true) or false
    if model.clipped then AnchorPortraitModel(model) end
  end
  if not model.clipped then model.edgeOverlay:Show() end
end

local function UpdateAnimatedPortrait(frame, force, unavailable)
  if not frame or not frame.unit or not frame.portrait then return end
  local unit, portrait = frame.unit, frame.portrait
  local model = frame.ShaguTweaksPortraitModel
  if unavailable or not CanAnimate(unit) then
    if model then UseNativePortrait(model) end
    return
  end
  local identity = API.UnitGUID and API.UnitGUID(unit) or UnitName(unit)
  if not model then
    local parent = portrait:GetParent()
    model = CreateFrame("PlayerModel", nil, parent)
    if frame ~= PlayerFrame and frame ~= TargetFrame then model.clipped = false end
    model.portrait = portrait
    model:EnableMouse(false)
    -- The native portrait mask already has the alpha shape of the stock disc.
    model.background = parent:CreateTexture(nil, "BACKGROUND")
    model.background:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    model.background:SetVertexColor(0, 0, 0, 1)
    model.background:Hide()
    -- Draw above the model, fading the viewport into the round background.
    model.edgeOverlay = CreateFrame("Frame", nil, model)
    model.edgeOverlay:EnableMouse(false)
    model.edgeOverlay:Hide()
    local fade = model.edgeOverlay:CreateTexture(nil, "OVERLAY")
    fade:SetTexture(artPath .. "PortraitEdgeFade.tga")
    fade:SetAllPoints(model.edgeOverlay)
    AnchorPortraitModel(model)
    ShaguTweaks.hooksecurefunc(portrait, "SetParent", function() AnchorPortraitModel(model) end)
    ShaguTweaks.hooksecurefunc(portrait, "Show", function()
      if model.restorePortrait ~= nil then
        model.restorePortrait = true
        portrait:Hide()
      end
    end)
    frame.ShaguTweaksPortraitModel = model
  else
    if model.restorePortrait ~= nil and portrait:IsShown() then portrait:Hide() end
    if not force and identity and model.identity == identity and model.unit == unit then return end
  end
  model.unit, model.identity = unit, identity
  model:SetScript("OnUpdate", LoadPortraitModel)
  model:Show()
end

module.enable = function(self)
  local style = ShaguTweaks_config.unitFramePortraitStyle
  if style ~= "class" and style ~= "animated" then return end
  local animated = style == "animated"
  local UpdatePortraits = animated and UpdateAnimatedPortrait or UpdateClassPortrait
  ShaguTweaks.ApplyUnitFramePortrait = function(frame, unavailable)
    if animated then UpdateAnimatedPortrait(frame, true, unavailable)
    elseif unavailable then frame.portrait:SetTexCoord(0, 1, 0, 1)
    else UpdateClassPortrait(frame) end
  end
  local nativeFrames
  if animated then
    nativeFrames = {}
    for _, name in ipairs({ "PlayerFrame", "TargetFrame", "PetFrame", "TargetofTargetFrame",
      "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4" }) do
      if _G[name] then nativeFrames[_G[name]] = true end
    end
  end
  -- UnitFrame_Update can also be used by third-party unit frames.
  ShaguTweaks.hooksecurefunc("UnitFrame_Update", function(frame)
    frame = type(frame) == "table" and frame.unit and frame or this
    if not nativeFrames or nativeFrames[frame] then UpdatePortraits(frame) end
  end)

  -- handle portrait update events
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("UNIT_PORTRAIT_UPDATE")
  if animated then
    events:RegisterEvent("UNIT_MODEL_CHANGED")
    events:RegisterEvent("UNIT_PET")
  end
  API.RegisterUnitEvent(events, "UNIT_TARGET", "target")
  events:RegisterEvent("PLAYER_TARGET_CHANGED")
  local function RefreshFrame(frame)
    if not frame or not frame.unit then return end
    if event == "PLAYER_ENTERING_WORLD" or frame.unit == arg1
      or (arg1 and UnitIsUnit(frame.unit, arg1)) then UpdatePortraits(frame, animated) end
  end
  events:SetScript("OnEvent", function()
    if event == "UNIT_TARGET" or event == "PLAYER_TARGET_CHANGED" then
      if animated and event == "PLAYER_TARGET_CHANGED" then UpdatePortraits(TargetFrame, true) end
      if event == "PLAYER_TARGET_CHANGED" or arg1 == "target" then
        UpdatePortraits(TargetofTargetFrame, true)
      end
      return
    end
    if animated and event == "UNIT_PET" then
      if arg1 == "player" then UpdatePortraits(PetFrame, true) end
      return
    end
    RefreshFrame(PlayerFrame)
    RefreshFrame(TargetFrame)
    RefreshFrame(PartyMemberFrame1)
    RefreshFrame(PartyMemberFrame2)
    RefreshFrame(PartyMemberFrame3)
    RefreshFrame(PartyMemberFrame4)
    if animated then RefreshFrame(PetFrame) end
    RefreshFrame(TargetofTargetFrame)
  end)

  -- The stock target-of-target update can repaint the portrait after
  -- UNIT_TARGET; reapply the class icon when its name changes.
  if type(TargetofTarget_OnUpdate) == "function" then
    local originalTargetofTargetOnUpdate = TargetofTarget_OnUpdate
    TargetofTarget_OnUpdate = function(elapsed)
      local before = CURRENT_TARGETTARGET
      originalTargetofTargetOnUpdate(elapsed)
      if CURRENT_TARGETTARGET ~= before then UpdatePortraits(TargetofTargetFrame) end
    end
  end
end
