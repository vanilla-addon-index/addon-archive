local T = ShaguTweaks.T

local WIDTH, HEIGHT = 46, 17
local BUFF_LIFT = 10

local function GetProvider()
  local threat = ShaguDPS and ShaguDPS.threat
  return threat and threat.Register and threat
end

local module = ShaguTweaks:register({
  title = T["Target Threat Percent"],
  description = T["Shows how close you are to pulling aggro above the target's name, from green through yellow to red at 100%. Works on elites and bosses in a party or raid. Uses ShaguDPS threat data."],
  expansions = { ["vanilla"] = true },
  category = T["Unit Frames"],
  enabled = nil,
  unavailable = function()
    if GetProvider() then return end
    if IsAddOnLoaded("ShaguDPS") then return T["Update ShaguDPS to 4.6.5 or newer for this option."] end
    if GetAddOnInfo("ShaguDPS") then return T["Enable ShaguDPS for this option."] end
    return T["Install ShaguDPS for this option."]
  end,
})

local function CreateTag()
  local tag = CreateFrame("Frame", "ShaguTweaksTargetThreat", TargetFrame)
  tag:SetWidth(WIDTH)
  tag:SetHeight(HEIGHT)
  tag:SetPoint("BOTTOM", TargetFrame, "TOP", -50, -21)
  tag:SetFrameLevel(TargetFrame:GetFrameLevel() + 4)
  tag:SetBackdrop({
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 }
  })

  tag.fill = tag:CreateTexture(nil, "BACKGROUND")
  tag.fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
  tag.fill:SetPoint("TOPLEFT", tag, "TOPLEFT", 3, -3)
  tag.fill:SetPoint("BOTTOMRIGHT", tag, "BOTTOMRIGHT", -3, 3)

  tag.text = tag:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  tag.text:SetPoint("CENTER", tag, "CENTER", 0, 0)

  tag:Hide()
  if ShaguTweaks.DarkenFrame then ShaguTweaks.DarkenFrame(tag) end
  return tag
end

module.enable = function(self)
  local provider = GetProvider()
  if self.tag or not provider then return end

  local tag = CreateTag()
  self.tag = tag
  if ShaguTweaks.LiftTargetBuffs then ShaguTweaks.LiftTargetBuffs(BUFF_LIFT) end

  local shown
  provider:Register(function(percent)
    local value = percent and math.floor(percent + .5)
    if value == shown then return end
    shown = value
    if not value then
      tag:Hide()
      return
    end
    local level = math.min(value, 100) / 50
    tag.fill:SetVertexColor(math.min(1, level) * .9, math.min(1, 2 - level) * .75, 0)
    tag.text:SetText(value .. "%")
    tag:Show()
  end)
end
