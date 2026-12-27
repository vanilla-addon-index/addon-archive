-- Adapted from TokensWorth/ShaguTweaks-mods (MIT, original copyright GryllsAddons).

local T = ShaguTweaks.T
local API = ShaguTweaks.API

local module = ShaguTweaks:register({
  title = T["Hide Tooltip in Combat"],
  description = T["Choose whether combat hides tooltips and whether holding a key shows them."],
  expansions = { ["vanilla"] = true, ["tbc"] = nil },
  category = T["Tooltip"],
  enabled = true,
  key = "combatTooltip",
  labels = { T["Don't Hide"], T["Always Hide"], T["Hold Shift to Show"], T["Hold Ctrl to Show"], T["Hold Alt to Show"] },
  values = { "no", "always", "shift", "ctrl", "alt" },
  default = "no",
})

local revealChecks = {
  always = function() return false end,
  shift = API.IsShiftKeyDown, ctrl = API.IsControlKeyDown, alt = API.IsAltKeyDown,
}

module.enable = function(self)
  local mode = ShaguTweaks_config.combatTooltip
  local IsRevealKeyDown = revealChecks[mode]
  if not IsRevealKeyDown then return end
  if ShaguTweaks.HideCombatTooltipInstalled then return end
  ShaguTweaks.HideCombatTooltipInstalled = true

  local controller = CreateFrame("Frame", nil, UIParent)
  local inCombat = UnitAffectingCombat("player") and true or false
  local revealKeyDown = IsRevealKeyDown()
  local guardActive = false

  local function Apply()
    if not inCombat then
      if GameTooltip:GetAlpha() ~= 1 then
        GameTooltip:SetAlpha(1)
      end
      return
    end

    local alpha = revealKeyDown and 1 or 0
    if GameTooltip:GetAlpha() ~= alpha then
      GameTooltip:SetAlpha(alpha)
    end
  end

  local function GuardTick()
    if not revealKeyDown then Apply() end
  end

  local function StartGuard()
    if guardActive or not inCombat or not GameTooltip:IsShown() then return end

    guardActive = true
    controller:SetScript("OnUpdate", GuardTick)
  end

  local function StopGuard()
    if not guardActive then return end

    guardActive = false
    controller:SetScript("OnUpdate", nil)
  end

  local function RefreshRevealKey()
    revealKeyDown = IsRevealKeyDown()

    if inCombat and GameTooltip:IsShown() then
      Apply()
      StartGuard()
    end
  end

  local function EnterCombat()
    inCombat = true
    revealKeyDown = IsRevealKeyDown()

    if GameTooltip:IsShown() then
      Apply()
      StartGuard()
    end
  end

  local function LeaveCombat()
    inCombat = false
    StopGuard()
    Apply()
  end

  -- Switching hovered objects can refill a tooltip that is already shown.
  -- Suppress it as soon as the content changes, then guard against native
  -- alpha resets that do not fire a tooltip content event.
  local function SuppressTooltip()
    if inCombat and not revealKeyDown then Apply() end
  end

  if GameTooltip.HasScript and GameTooltip.HookScript then
    for _, script in ipairs({ "OnTooltipSetUnit", "OnTooltipSetItem", "OnTooltipSetSpell" }) do
      if GameTooltip:HasScript(script) then
        GameTooltip:HookScript(script, SuppressTooltip)
      end
    end
  end

  local oldOnShow = GameTooltip:GetScript("OnShow")
  GameTooltip:SetScript("OnShow", function()
    if oldOnShow then oldOnShow() end

    if inCombat then
      revealKeyDown = IsRevealKeyDown()
      Apply()
      StartGuard()
    else
      Apply()
    end
  end)

  local oldOnHide = GameTooltip:GetScript("OnHide")
  GameTooltip:SetScript("OnHide", function()
    if oldOnHide then oldOnHide() end
    StopGuard()
  end)

  controller:RegisterEvent("PLAYER_ENTERING_WORLD")
  controller:RegisterEvent("PLAYER_REGEN_DISABLED")
  controller:RegisterEvent("PLAYER_REGEN_ENABLED")

  if mode ~= "always" then
    controller:RegisterEvent("MODIFIER_STATE_CHANGED")
  end

  controller:SetScript("OnEvent", function()
    if event == "PLAYER_REGEN_DISABLED" then
      EnterCombat()
    elseif event == "PLAYER_REGEN_ENABLED" then
      LeaveCombat()
    elseif event == "MODIFIER_STATE_CHANGED" then
      RefreshRevealKey()
    elseif event == "PLAYER_ENTERING_WORLD" then
      if UnitAffectingCombat("player") then
        EnterCombat()
      else
        LeaveCombat()
      end
    end
  end)

  if inCombat then
    EnterCombat()
  else
    LeaveCombat()
  end
end
