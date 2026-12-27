local T = ShaguTweaks.T
local HookScript = ShaguTweaks.HookScript

local module = ShaguTweaks:register({
  title = T["World Map Transports"],
  description = T["Adds a Transports button to the world map and a zeppelin icon to the minimized map to toggle OctoBus transport timers."],
  unavailable = function()
    if IsAddOnLoaded("OctoBus") then return end
    if GetAddOnInfo("OctoBus") then return T["Enable OctoBus for this option."] end
    return T["Install OctoBus for this option."]
  end,
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = true,
})

local function UpdateTransportsButtons()
  if not module.transports then return end
  if WORLDMAP_WINDOWED == 1 then
    module.transports:Hide()
    module.minimizedTransports:Show()
  else
    module.minimizedTransports:Hide()
    module.transports:Show()
  end
end

local function CreateTransportsButtons()
  if module.transports or not OctoBusPanel or not (SlashCmdList and SlashCmdList["OCTOBUS"]) then return end
  if not WorldMapContinentDropDown or not WorldMapZoomOutButton then return end

  local button = CreateFrame("Button", "ShaguTweaksWorldMapTransports", WorldMapFrame, "UIPanelButtonTemplate")
  button:SetWidth(WorldMapZoomOutButton:GetWidth() or 110)
  button:SetHeight(WorldMapZoomOutButton:GetHeight() or 22)
  -- Mirror of the Zoom Out button, which sits 10 units into the zone
  -- dropdown's transparent right edge and 3 units higher.
  button:SetPoint("RIGHT", WorldMapContinentDropDown, "LEFT", 10, 3)
  button:SetText(T["Transports"])

  local smallButton = CreateFrame("Button", "ShaguTweaksMinimizedMapTransports", WorldMapFrame, "UIPanelCloseButton")
  -- Match the close button's height, with extra inset for the left border.
  smallButton:SetPoint("TOPLEFT", WorldMapPositioningGuide or WorldMapFrame, "TOPLEFT", 1, 4)
  smallButton:SetHitRectInsets(6, 8, 7, 7)
  smallButton:SetFrameStrata("FULLSCREEN_DIALOG")
  -- Cover the X with a strip sampled from the red fill of the same artwork.
  -- The template still draws the native border and button highlight.
  local fill = smallButton:CreateTexture(nil, "ARTWORK")
  fill:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
  fill:SetTexCoord(20.5 / 32, 21.5 / 32, 11 / 32, 23 / 32)
  fill:SetWidth(12)
  fill:SetHeight(12)
  fill:SetPoint("TOPLEFT", smallButton, "TOPLEFT", 8, -11)
  local icon = smallButton:CreateTexture(nil, "OVERLAY")
  icon:SetWidth(14)
  icon:SetHeight(14)
  icon:SetPoint("CENTER", smallButton, "CENTER", -1, 0)
  icon:SetTexture("Interface\\AddOns\\ShaguTweaks\\img\\WorldMapZeppelin.tga")

  -- OctoBus' window lives on the MEDIUM strata, behind the full-screen map.
  -- Lift it above the map while both are open (also when OctoBus opens it
  -- by itself at a dock), and give it its own strata back afterwards.
  local function RaisePanel()
    if not WorldMapFrame:IsShown() or not OctoBusPanel:IsShown() then return end
    if not module.panelStrata then
      module.panelStrata = OctoBusPanel:GetFrameStrata()
    end
    OctoBusPanel:SetFrameStrata("FULLSCREEN_DIALOG")
  end

  local function RestorePanel()
    if module.panelStrata then
      OctoBusPanel:SetFrameStrata(module.panelStrata)
      module.panelStrata = nil
    end
  end

  HookScript(WorldMapFrame, "OnShow", RaisePanel)
  HookScript(WorldMapFrame, "OnHide", RestorePanel)
  HookScript(OctoBusPanel, "OnShow", RaisePanel)

  local function ToggleTransports()
    -- OctoBus' "/ob" without arguments is the same toggle as its icon.
    SlashCmdList["OCTOBUS"]("")
    RaisePanel()
  end

  local function ShowTransportsTooltip()
    GameTooltip:SetOwner(this, "ANCHOR_BOTTOM")
    GameTooltip:SetText(T["Transports"])
    GameTooltip:AddLine(T["Shows or hides the OctoBus transport timers."], 1, 1, 1, 1)
    GameTooltip:Show()
  end
  local function HideTransportsTooltip() GameTooltip:Hide() end

  for _, control in ipairs({ button, smallButton }) do
    control:SetScript("OnClick", ToggleTransports)
    control:SetScript("OnEnter", ShowTransportsTooltip)
    control:SetScript("OnLeave", HideTransportsTooltip)
  end

  module.transports, module.minimizedTransports = button, smallButton
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", UpdateTransportsButtons)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", UpdateTransportsButtons)
  HookScript(WorldMapFrame, "OnShow", UpdateTransportsButtons)
  UpdateTransportsButtons()
end

module.enable = function(self)
  if self.init or not IsAddOnLoaded("OctoBus") then return end
  local init = CreateFrame("Frame")
  self.init = init
  init:RegisterEvent("PLAYER_ENTERING_WORLD")
  init:SetScript("OnEvent", function()
    init:UnregisterAllEvents()
    if not WorldMapFrame or Cartographer or METAMAP_TITLE or (pfUI and pfUI.map) then return end
    CreateTransportsButtons()
  end)
end
