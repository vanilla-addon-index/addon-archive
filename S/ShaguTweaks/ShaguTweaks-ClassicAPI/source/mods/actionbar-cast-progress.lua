local _G = ShaguTweaks.GetGlobalEnv()
local API, T = ShaguTweaks.API, ShaguTweaks.T
local events = {
  UNIT_SPELLCAST_START = "cast",
  UNIT_SPELLCAST_DELAYED = "cast",
  UNIT_SPELLCAST_CHANNEL_START = "channel",
  UNIT_SPELLCAST_CHANNEL_UPDATE = "channel",
  UNIT_SPELLCAST_STOP = "stopCast",
  UNIT_SPELLCAST_FAILED = "stop",
  UNIT_SPELLCAST_INTERRUPTED = "stop",
  UNIT_SPELLCAST_CHANNEL_STOP = "stopChannel",
}

local module = ShaguTweaks:register({
  title = T["Cast Progress"],
  description = T["Fills the spell icon from left to right while you cast."],
  expansions = { vanilla = true },
  category = T["Action Bar"],
  enabled = false,
})

local prefixes = {
  "ActionButton", "BonusActionButton", "MultiBarBottomLeftButton",
  "MultiBarBottomRightButton", "MultiBarLeftButton", "MultiBarRightButton",
}

module.enable = function(self)
  if self.listener then return end
  local shown, overlays = {}, {}
  local spellID, castKind, duration, fallback

  local function Clear()
    for button, overlay in pairs(shown) do
      overlay:Hide()
      shown[button] = nil
    end
    spellID, castKind, duration = nil, nil, nil
  end

  local function UpdateButton(button)
    local overlay = overlays[button]
    local id, icon
    if spellID and button:IsVisible() then
      if button.stExtraActionButton then
        if button.actionKind == "spell" then id, icon = button.actionID, button.icon end
      else
        local kind, actionID = API.GetActionInfo(ActionButton_GetPagedID(button))
        if kind == "spell" then
          id = actionID
        elseif kind == "macro" then
          local _, _, macroSpell = API.GetMacroSpell(actionID)
          id = macroSpell
        end
        if id == spellID then icon = _G[button:GetName() .. "Icon"] end
      end
    end

    if id ~= spellID or not icon then
      if shown[button] then overlay:Hide(); shown[button] = nil end
      return
    end
    if not overlay then
      overlay = CreateFrame("StatusBar", nil, button)
      overlay:SetAllPoints(icon)
      overlay:EnableMouse(false)
      overlay:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
      overlay:SetStatusBarColor(1, .83, .28, .32)
      overlays[button] = overlay
    end
    overlay:SetTimerDuration(duration, _G.Enum.StatusBarInterpolation.Immediate,
      _G.Enum.StatusBarTimerDirection.ElapsedTime)
    overlay:Show()
    shown[button] = overlay
  end

  local function UpdateButtons()
    for _, prefix in ipairs(prefixes) do
      for index = 1, 12 do
        local button = _G[prefix .. index]
        if button then UpdateButton(button) end
      end
    end
    if ShaguTweaks.ForEachExtraActionButton then ShaguTweaks.ForEachExtraActionButton(UpdateButton) end
  end

  local function Start(kind)
    local id, startTime, endTime
    if kind == "channel" then
      local _, _, _, _, startMS, endMS, _, _, channelID = API.GetChannelInfo("player")
      id, startTime, endTime = channelID, startMS, endMS
    else
      local _, _, _, _, startMS, endMS, _, _, _, castingID = API.GetCastInfo("player")
      id, startTime, endTime = castingID, startMS, endMS
    end
    if not id or not startTime or not endTime or endTime <= startTime then Clear(); return end
    duration, fallback = API.GetCastDuration("player", kind == "channel", startTime / 1000, endTime / 1000, fallback)
    if not duration then Clear(); return end
    spellID, castKind = id, kind
    UpdateButtons()
  end

  local listener = CreateFrame("Frame")
  self.listener = listener
  for name in pairs(events) do API.RegisterUnitEvent(listener, name, "player") end
  listener:RegisterEvent("PLAYER_ENTERING_WORLD")
  listener:RegisterEvent("UPDATE_MACROS")
  listener:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" then
      Clear()
    elseif event == "UPDATE_MACROS" then
      if spellID then UpdateButtons() end
    elseif arg1 == "player" then
      local kind = events[event]
      if kind == "cast" or kind == "channel" then
        Start(kind)
      elseif kind == "stop" or (kind == "stopCast" and castKind == "cast")
        or (kind == "stopChannel" and castKind == "channel") then
        Clear()
      end
    end
  end)
  ShaguTweaks.hooksecurefunc("ActionButton_Update", function()
    if spellID and this and not this.stExtraActionButton then UpdateButton(this) end
  end)
  ShaguTweaks.UpdateExtraActionCastProgress = function(button)
    if spellID then UpdateButton(button) end
  end
end
