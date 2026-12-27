local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API

-- These legacy wrappers are kept only as a reader for SuperWoW's GUID-keyed
-- libcast cache. Real unit-token cast discovery is ClassicAPI-only below.
local SuperWoWCastingInfo = ShaguTweaks.UnitCastingInfo
local SuperWoWChannelInfo = ShaguTweaks.UnitChannelInfo

local module = ShaguTweaks:register({
  title = T["Enemy Castbars"],
  description = T["Shows an enemy castbar on target unit frame. Hold <Ctrl>, <Shift> and <Alt> to move it; right-click to reset."],
  expansions = { ["vanilla"] = true },
  category = T["Unit Frames"],
  enabled = true,
})

local scaleSlider = { key = "targetcastbar.scale", label = T["Enemy Castbars Scale"], min = 50, max = 200, step = 5, default = 100 }
ShaguTweaks:register({
  title = T["Enemy Castbars Scale"],
  description = T["Sets the size of the enemy castbar in percent. 100 is the default size."],
  expansions = { ["vanilla"] = true },
  category = T["Unit Frames"],
  slider = scaleSlider,
  config = { [scaleSlider.key] = scaleSlider.default },
})

local scale = 1
local above, below = 15, 5
local function ReadScale()
  local overwrites = ShaguTweaks_config and ShaguTweaks_config.overwrites
  local value = tonumber(overwrites and overwrites[scaleSlider.key])
  if not value or value ~= value then value = scaleSlider.default end
  return math.max(scaleSlider.min, math.min(scaleSlider.max, value)) / 100
end

local castbar = CreateFrame("StatusBar", "ShaguTargetCastbar", TargetFrame)
castbar:SetPoint("BOTTOM", TargetFrame, "BOTTOM", -12, -4)
castbar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
castbar:SetStatusBarColor(1, .8, 0, 1)
castbar:SetWidth(140)
castbar:SetHeight(10)
castbar:Hide()

castbar.texture = CreateFrame("Frame", nil, castbar)

castbar.texture.icon = castbar.texture:CreateTexture(nil, "BACKGROUND")
castbar.texture.icon:SetPoint("CENTER", 0, 0)
castbar.texture:SetBackdrop({
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 8, edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 }
})

castbar.bg = castbar:CreateTexture(nil, "BACKGROUND")
castbar.bg:SetTexture("Interface\\TARGETINGFRAME\\UI-StatusBar")
castbar.bg:SetVertexColor(.1, .1, 0, .8)
castbar.bg:SetAllPoints(true)

local function QuerySuperWoW(guid, channelSpellID, hasChannel)
  if not guid then return end

  local cached = ShaguTweaks.libcast.db[guid]
  if not cached then return end

  if cached.channel then
    if not hasChannel or cached.spellID ~= channelSpellID then return end

    local channel, nameSubtext, text, texture, startTime, endTime, isTradeSkill = SuperWoWChannelInfo(guid)
    if channel then
      return channel, nameSubtext, text, texture, startTime, endTime, isTradeSkill, true
    end
    return
  end

  local cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill = SuperWoWCastingInfo(guid)
  if cast then
    return cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill, false
  end
end

local function QueryCast(unit)
  if not unit then return end

  -- ClassicAPI is authoritative for real unit tokens and provides exact
  -- engine/server timing. A nil result for an existing unit means that exact
  -- GUID is not casting; never fall back to the legacy name-keyed database.
  local cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill = API.GetCastInfo(unit)
  if cast then
    return cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill, false
  end

  local channel, notInterruptible, channelSpellID, hasChannel
  channel, nameSubtext, text, texture, startTime, endTime, isTradeSkill,
    notInterruptible, channelSpellID, hasChannel = API.GetChannelInfo(unit)
  if channel then
    return channel, nameSubtext, text, texture, startTime, endTime, isTradeSkill, true
  end

  -- SuperWoW remains an optional GUID-keyed complement for remote casts.
  -- Channels additionally require ClassicAPI's authoritative live state and
  -- matching spellID, preventing a stale cached channel from becoming a ghost bar.
  if ShaguTweaks.superwow_active and not UnitIsUnit(unit, "player") then
    local guid = API.UnitGUID and API.UnitGUID(unit)
    if guid then
      local a, b, c, d, e, f, g, h = QuerySuperWoW(guid, channelSpellID, hasChannel)
      if a then return a, b, c, d, e, f, g, h end
    end
  end
end

local POSITION_KEY = "TargetCastBarPosition"

local stockGroups

local function ClearAuraGroups(x, y)
  local centerX, bottom = TargetFrame:GetCenter(), TargetFrame:GetBottom()
  if not centerX or not bottom then return y end
  local left = centerX + x - (castbar:GetWidth() / 2 + 25) * scale
  local right = centerX + x + (castbar:GetWidth() / 2 + 5) * scale
  local moved
  repeat
    moved = false
    for _, buttons in ipairs(ShaguTweaks.TargetAuraGroups or stockGroups) do
      for _, button in ipairs(buttons) do
        if not button:IsShown() then break end
        local buttonLeft, buttonBottom = button:GetLeft(), button:GetBottom()
        if buttonLeft and buttonBottom and buttonLeft < right and buttonLeft + button:GetWidth() > left then
          local low = buttonBottom - bottom
          local clear = low - above * scale
          if y > clear and y - below * scale < low + button:GetHeight() then
            y = clear
            moved = true
          end
        end
      end
    end
  until not moved
  return y
end

-- Offset of the bar from the bottom of the target frame: the saved spot, or
-- the default that moves below the target of target and the buff rows. The
-- default keeps the top of the bar in place at any scale.
local function GetOffsets()
  local pos = ShaguTweaks_config and ShaguTweaks_config[POSITION_KEY]
  if pos and pos[1] and pos[2] then return pos[1], pos[2] end

  local top = 15 - above * scale
  local targetOfTarget = TargetofTargetFrame and TargetofTargetFrame:IsShown()
  if ShaguTweaks.TargetAuraGroups then
    return -12, ClearAuraGroups(-12, top + (targetOfTarget and -24 or -4))
  end
  local debuff11 = TargetFrameDebuff11 and TargetFrameDebuff11:IsShown()
  local debuff7 = TargetFrameDebuff7 and TargetFrameDebuff7:IsShown()
  local buff1 = TargetFrameBuff1 and TargetFrameBuff1:IsShown()

  local y = -4
  if targetOfTarget then
    y = -24
    if debuff11 then
      y = -45
      if buff1 then
        y = -65
      end
    end
  elseif debuff7 then
    y = -24
  end

  return -12, ClearAuraGroups(-12, top + y)
end

local function UpdatePosition()
  local x, y = GetOffsets()

  -- Buff/debuff rows usually remain unchanged for the whole cast. Keep checking
  -- their cheap visibility state while animating, but only touch the frame
  -- anchors when the required position actually changes.
  if castbar.positionY == y and castbar.positionX == x then return end
  castbar.positionX = x
  castbar.positionY = y
  castbar:ClearAllPoints()
  castbar:SetPoint("BOTTOM", TargetFrame, "BOTTOM", x / scale, y / scale)
end

local function HideCast()
  if castbar.expiry then castbar.expiry:Cancel(); castbar.expiry = nil end
  castbar:SetMinMaxValues(0, 1)
  castbar.startTime = nil
  castbar.endTime = nil
  castbar:Hide()
end

local function ExpireCast()
  castbar.expiry = nil
  HideCast()
end

local function RefreshCast()
  if not UnitExists("target") then
    HideCast()
    return
  end

  local cast, nameSubtext, text, texture, startTime, endTime, isTradeSkill, isChannel = QueryCast("target")
  if not cast or not startTime or not endTime or endTime <= startTime then
    HideCast()
    return
  end

  castbar.startTime = startTime / 1000
  castbar.endTime = endTime / 1000
  if castbar.endTime <= GetTime() then HideCast(); return end

  local max = castbar.endTime - castbar.startTime
  castbar:SetMinMaxValues(0, max)
  castbar.text:SetText(cast)

  if texture then
    castbar.texture.icon:SetTexture(texture)
    castbar.texture.icon:Show()
  else
    castbar.texture.icon:Hide()
  end

  UpdatePosition()
  ShaguTweaks.ThemeCastbar(castbar, castbar.texture)
  castbar:Show()
  if castbar.expiry then castbar.expiry:Cancel() end
  local duration
  duration, castbar.fallbackDuration = API.GetCastDuration("target", isChannel,
    castbar.startTime, castbar.endTime, castbar.fallbackDuration)
  castbar:SetTimerDuration(duration, _G.Enum.StatusBarInterpolation.Immediate,
    isChannel and _G.Enum.StatusBarTimerDirection.RemainingTime or _G.Enum.StatusBarTimerDirection.ElapsedTime)
  castbar.expiry = _G.C_Timer.NewTimer(math.max(0, castbar.endTime - GetTime()), ExpireCast)
end

-- Hold Ctrl+Shift+Alt to show a marker where the bar goes and drag it; the
-- offset from the target frame is saved, so the bar follows the frame when it
-- is moved. Right-click the marker to go back to the automatic position.
-- The marker lives on UIParent because the bar itself hides with the target frame.
local mover

local function PlaceMover()
  local x, y = GetOffsets()
  mover:SetScale(scale * TargetFrame:GetEffectiveScale() / UIParent:GetEffectiveScale())
  mover:ClearAllPoints()
  mover:SetPoint("BOTTOM", TargetFrame, "BOTTOM", x / scale, y / scale)
end

local function SaveMoverPosition()
  local mx, my = mover:GetCenter()
  local tx, ty = TargetFrame:GetCenter()
  local bottom, targetBottom = mover:GetBottom(), TargetFrame:GetBottom()
  if not (mx and tx and bottom and targetBottom) then return end

  local ms, ts = mover:GetEffectiveScale(), TargetFrame:GetEffectiveScale()
  ShaguTweaks_config = ShaguTweaks_config or {}
  ShaguTweaks_config[POSITION_KEY] = { (mx * ms - tx * ts) / ts, (bottom * ms - targetBottom * ts) / ts }
end

-- Same look as the castbar in the selected style: full, in the cast bar's
-- gold, with an icon at the left.
local function CreateMover()
  local width, height = castbar:GetWidth(), castbar:GetHeight()

  mover = CreateFrame("StatusBar", "ShaguTweaksTargetCastBarMover", UIParent)
  mover:SetFrameStrata("DIALOG")
  mover:SetWidth(width)
  mover:SetHeight(height)
  mover:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  mover:SetStatusBarColor(1, .8, 0)
  mover:SetMinMaxValues(0, 1)
  mover:SetValue(1)
  mover:SetMovable(true)
  mover:SetClampedToScreen(true)
  mover:EnableMouse(true)
  mover:Hide()

  mover.bg = mover:CreateTexture(nil, "BACKGROUND")
  mover.bg:SetAllPoints(mover)
  mover.bg:SetTexture(0, 0, 0, .5)

  ShaguTweaks.StyleCastbar(mover)
  mover.spark = ShaguTweaks.CreateCastbarSpark(mover)
  mover.spark:SetPoint("CENTER", mover, "RIGHT", 0, mover.sparkY)

  mover.text = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  ShaguTweaks.PlaceCastbarText(mover.text, mover, 2)
  local font, size = mover.text:GetFont()
  if font and size then mover.text:SetFont(font, size - 2, "THINOUTLINE") end
  mover.text:SetText(T["Enemy Castbar"])

  mover.icon = CreateFrame("Frame", nil, mover)
  mover.icon:SetBackdrop({
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 12,
    insets = { left = 2, right = 2, top = 2, bottom = 2 }
  })
  mover.icon.texture = mover.icon:CreateTexture(nil, "BACKGROUND")
  mover.icon.texture:SetPoint("CENTER", 0, 0)
  ShaguTweaks.PlaceCastbarIcon(mover.icon, mover.icon.texture, mover, 20, 2)
  mover.icon.texture:SetTexture("Interface\\Icons\\Spell_Shadow_ShadowBolt")
  mover.icon.texture:SetTexCoord(.08, .92, .08, .92)

  mover:SetScript("OnMouseDown", function()
    if arg1 == "LeftButton" then
      this.moving = true
      this:StartMoving()
    end
  end)
  mover:SetScript("OnMouseUp", function()
    this.moving = nil
    this:StopMovingOrSizing()
    if arg1 == "RightButton" then
      if ShaguTweaks_config then ShaguTweaks_config[POSITION_KEY] = nil end
    else
      SaveMoverPosition()
    end
    castbar.positionX = nil
    UpdatePosition()
    PlaceMover()
  end)
end

local function SetPreview(on)
  if (mover and mover:IsShown() and true or false) == on then return end
  if on then
    if not mover then CreateMover() end
    ShaguTweaks.ThemeCastbar(mover, mover.icon)
    PlaceMover()
    mover:Show()
  elseif mover then
    mover.moving = nil
    mover:StopMovingOrSizing()
    mover:Hide()
  end
end

local ModifiersDown = ShaguTweaks.API.AreMoveModifiersDown

module.enable = function(self)
  local castEvents = {
    "UNIT_SPELLCAST_START",
    "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_CHANNEL_UPDATE",
  }

  scale = ReadScale()
  castbar:SetScale(scale)
  if not ShaguTweaks.UsesTooltipBorder() then above, below = 17, 3 end
  ShaguTweaks.StyleCastbar(castbar)
  ShaguTweaks.PlaceCastbarIcon(castbar.texture, castbar.texture.icon, castbar, 20, 2)
  castbar.spark = ShaguTweaks.CreateCastbarSpark(castbar)
  castbar.spark:SetPoint("CENTER", castbar:GetStatusBarTexture(), "RIGHT", 0, castbar.sparkY)
  castbar.text = castbar:CreateFontString(nil, "OVERLAY", "GameFontWhite")
  local font, size = castbar.text:GetFont()
  castbar.text:SetFont(font, size - 2, "THINOUTLINE")
  ShaguTweaks.PlaceCastbarText(castbar.text, castbar, 2)

  stockGroups = { {}, {} }
  for index = 1, 5 do table.insert(stockGroups[1], _G["TargetFrameBuff" .. index]) end
  for index = 1, 16 do table.insert(stockGroups[2], _G["TargetFrameDebuff" .. index]) end

  local listener = CreateFrame("Frame")
  listener:RegisterEvent("PLAYER_TARGET_CHANGED")
  listener:RegisterEvent("MODIFIER_STATE_CHANGED")

  for index = 1, table.getn(castEvents) do
    API.RegisterUnitEvent(listener, castEvents[index], "target", "player")
  end

  -- Layout changes are event-driven on the native animation path. Defer the
  -- aura pass so native/third-party buff rows finish laying themselves out.
  local positionQueued
  local function MarkerShown() return mover and mover:IsShown() and not mover.moving end
  local function RunPositionUpdate()
    positionQueued = nil
    UpdatePosition()
    if MarkerShown() then PlaceMover() end
  end
  local function QueuePositionUpdate()
    if positionQueued or not (castbar:IsShown() or MarkerShown()) then return end
    positionQueued = true
    API.Defer(RunPositionUpdate)
  end
  API.RegisterUnitEvent(listener, "UNIT_AURA", "target")
  ShaguTweaks.OnTargetAurasChanged = QueuePositionUpdate
  if TargetofTargetFrame then
    ShaguTweaks.HookScript(TargetofTargetFrame, "OnShow", QueuePositionUpdate)
    ShaguTweaks.HookScript(TargetofTargetFrame, "OnHide", QueuePositionUpdate)
  end

  listener:SetScript("OnEvent", function()
    if event == "MODIFIER_STATE_CHANGED" then
      SetPreview(ModifiersDown())
      return
    end

    if event == "PLAYER_TARGET_CHANGED" then
      RefreshCast()
      return
    end
    if event == "UNIT_AURA" then QueuePositionUpdate(); return end

    -- ClassicAPI fans remote cast events out to every unit token currently
    -- resolving to the caster, including "target" when appropriate.
    if arg1 == "target" or (arg1 == "player" and UnitIsUnit("target", "player")) then
      RefreshCast()
    end
  end)

  ShaguTweaks.libcast.OnRemoteChanged = function(guid)
    if guid == API.UnitGUID("target") then RefreshCast() end
  end
  RefreshCast()
end
