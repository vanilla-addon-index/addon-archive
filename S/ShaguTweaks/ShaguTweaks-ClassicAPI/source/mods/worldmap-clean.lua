local T = ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["World Map Clean"],
  description = T["Hides the windowed world map zoom hint and moves zone titles higher."],
  requires = { T["World Map Window"] },
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = false,
})

local AREA_LABEL_LIFT = 16

local function IsWideWindow()
  return ShaguTweaks.WorldMapWindowActive and WORLDMAP_WINDOWED ~= 1
end

module.enable = function(self)
  if self.installed or not WorldMapFrame then return end
  self.installed = true

  local hint = WorldMapMagnifyingGlassButton
  if hint then
    -- The native map can show the hint again when it changes size.
    ShaguTweaks.HookScript(hint, "OnShow", function()
      if IsWideWindow() then hint:Hide() end
    end)
  end

  local originalY
  local function UpdateLayout()
    local active = IsWideWindow()
    if hint and active then hint:Hide() end

    local label = WorldMapFrameAreaLabel
    if not label or (not active and not originalY) then return end
    local point, relative, relativePoint, x, y = label:GetPoint(1)
    if not point then return end
    y = y or 0
    if originalY and math.abs(y - (originalY + AREA_LABEL_LIFT)) >= .001 then
      originalY = nil
    end
    local target = originalY or y
    originalY = active and target or nil
    if active then target = target + AREA_LABEL_LIFT end
    if math.abs(y - target) >= .001 then
      label:SetPoint(point, relative or label:GetParent(), relativePoint or point, x or 0, target)
    end
  end

  ShaguTweaks.HookScript(WorldMapFrame, "OnShow", UpdateLayout)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", UpdateLayout)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", UpdateLayout)
  ShaguTweaks.UpdateWorldMapCleanLayout = UpdateLayout
  UpdateLayout()
end
