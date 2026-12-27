local _G = ShaguTweaks.GetGlobalEnv()
local API, T = ShaguTweaks.API, ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["Farm Mode"],
  description = T["Toggle a large, movable gathering minimap with /farm or /farmmod."],
  expansions = { vanilla = true },
  category = T["Interface"],
  enabled = false,
})

local function Clamp(value, low, high)
  return math.max(low, math.min(value, high))
end

local function RefreshZoom(map, zoom)
  local maxZoom = map:GetZoomLevels() - 1
  zoom = Clamp(zoom, 0, maxZoom)
  local adjacent = zoom < maxZoom and zoom + 1 or zoom - 1
  if adjacent >= 0 then map:SetZoom(adjacent) end
  map:SetZoom(zoom)
end

local minimapControls = {
  "MinimapBorder", "MinimapZoomIn", "MinimapZoomOut", "MinimapToggleButton",
  "MinimapZoneTextButton", "MinimapBorderTop", "GameTimeFrame",
  "LFTMinimapButton",
  "MinimapClock", "MinimapTimer", "ShaguTweaksMinimapFPS", "ShaguTweaksMinimapLatency",
}

local roundMask = "Textures\\MinimapMask"
local squareMask = "Interface\\BUTTONS\\WHITE8X8"
local opacityMaskPath = "Interface\\AddOns\\ShaguTweaks\\img\\farm-minimap\\%s-%02d.tga"

local function SavePoints(frame)
  local points = {}
  for index = 1, frame:GetNumPoints() do points[index] = { frame:GetPoint(index) } end
  return points
end

local function ApplyPoints(frame, points, defaultRelative)
  frame:ClearAllPoints()
  for _, point in ipairs(points) do
    frame:SetPoint(point[1], point[2] or defaultRelative, point[3], point[4], point[5])
  end
end

local function ReanchorAddonPanel(panel, anchor)
  -- Finish any in-progress drag in the old anchor's coordinate space.
  local finishDrag = panel:GetScript("OnDragStop")
  if finishDrag then finishDrag() end
  local parent = panel:GetParent()
  local level = panel:GetFrameLevel()
  local points = SavePoints(panel)
  for _, point in ipairs(points) do
    if point[2] == parent then point[2] = anchor end
  end
  panel:SetParent(anchor)
  panel:SetFrameLevel(level)
  ApplyPoints(panel, points, anchor)
end

local function KeepArrowOpaque(map, frame)
  for _, child in ipairs({ map:GetChildren() }) do
    if child:IsObjectType("Model") then
      local model = child:GetModel()
      if type(model) == "string" and string.find(string.lower(model), "interface\\minimap\\minimaparrow", 1, true) then
        local state = {
          model = child, alpha = child:GetAlpha(), points = SavePoints(child),
          strata = child:GetFrameStrata(), level = child:GetFrameLevel(),
        }
        -- Use the native, rotating model above the map so it has its own alpha.
        child:SetParent(frame)
        child:SetFrameStrata(frame:GetFrameStrata())
        child:SetFrameLevel(map:GetFrameLevel() + 1)
        ApplyPoints(child, state.points, map)
        if not state.points[1] then child:SetPoint("CENTER", map, "CENTER", 0, 0) end
        child:SetAlpha(1)
        return state
      end
    end
  end
end

module.enable = function(self)
  if self.installed or not Minimap or not MinimapCluster then return end
  self.installed = true
  local map = Minimap
  local frame, active, moving, panelAnchor
  ShaguTweaks_config.FarmModeMap = ShaguTweaks_config.FarmModeMap or {}
  local config = ShaguTweaks_config.FarmModeMap
  local size = Clamp(tonumber(config.size) or 300, 140, 600)
  local opacityStep = Clamp(math.floor((tonumber(config.opacity) or .8) * 10 + .5), 1, 10)

  local function ApplyOpacity()
    if opacityStep == 10 then
      map:SetMaskTexture(active.mask)
    else
      map:SetMaskTexture(string.format(opacityMaskPath, active.maskShape, opacityStep))
    end
  end

  local function StopMoving()
    if not moving then return end
    moving = nil
    frame:StopMovingOrSizing()
    frame:SetUserPlaced(false)
    local x, y = frame:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if x and parentX then
      config.x, config.y = x - parentX, y - parentY
      frame:ClearAllPoints()
      frame:SetPoint("CENTER", UIParent, "CENTER", config.x, config.y)
    end
  end

  local function Restore()
    if not active then return end
    local stock = active
    active = nil
    StopMoving()
    map:SetScript("OnDragStart", stock.dragStart)
    map:SetScript("OnDragStop", stock.dragStop)
    map:SetScript("OnMouseWheel", stock.wheel)
    map:EnableMouseWheel(stock.wheelEnabled and true or false)
    if stock.registeredDrag then map:RegisterForDrag() end
    map:ClearAllPoints()
    map:SetParent(stock.parent)
    map:SetScale(stock.scale)
    map:SetMaskTexture(stock.mask)
    map:SetAlpha(stock.alpha)
    map:SetFrameStrata(stock.strata)
    map:SetFrameLevel(stock.level)
    map:SetWidth(stock.width); map:SetHeight(stock.height)
    ApplyPoints(map, stock.points)
    if stock.panel then ReanchorAddonPanel(stock.panel, map) end
    if stock.arrow then
      local state = stock.arrow
      local arrow = state.model
      arrow:SetParent(map)
      arrow:SetFrameStrata(state.strata)
      arrow:SetFrameLevel(state.level)
      arrow:SetAlpha(state.alpha)
      ApplyPoints(arrow, state.points)
    end
    for _, control in ipairs(stock.controls) do control:Show() end
    if stock.shown then map:Show() else map:Hide() end
    if stock.clusterShown then MinimapCluster:Show() end
    RefreshZoom(map, stock.zoom)
  end

  local function ResizeMap()
    frame:SetWidth(size); frame:SetHeight(size)
    map:SetWidth(size - 8); map:SetHeight(size - 8)
  end

  local function StartFarmDrag()
    if arg1 and arg1 ~= "LeftButton" then
      if active.dragStart then active.dragStart() end
      return
    end
    if config.locked then return end
    moving = true
    frame:StartMoving()
  end

  local function StopFarmDrag()
    if moving then StopMoving()
    elseif arg1 and arg1 ~= "LeftButton" and active.dragStop then active.dragStop() end
  end

  local function OnFarmWheel()
    local direction = arg1 > 0 and 1 or -1
    if API.IsControlKeyDown() then
      size = Clamp(size + 10 * direction, 140, 600)
      config.size = size
      ResizeMap()
      RefreshZoom(map, map:GetZoom())
    elseif API.IsShiftKeyDown() then
      local step = Clamp(opacityStep + direction, 1, 10)
      if step ~= opacityStep then
        opacityStep = step
        config.opacity = step / 10
        ApplyOpacity()
      end
    else
      map:SetZoom(Clamp(map:GetZoom() + direction, 0, map:GetZoomLevels() - 1))
    end
  end

  local function HideControl(control)
    if control and control:IsShown() then
      table.insert(active.controls, control)
      control:Hide()
    end
  end

  local function KeepAddonPanelInPlace()
    local panel = _G.ShaguTweaksAddonPanelButton
    if not panel or panel:GetParent() ~= map then return end
    local x, y = map:GetCenter()
    if not x or not y then HideControl(panel); return end

    -- Preserve the stock minimap's anchor and scale while the renderer moves.
    panelAnchor = panelAnchor or CreateFrame("Frame", nil, UIParent)
    panelAnchor:SetScale(map:GetEffectiveScale() / UIParent:GetEffectiveScale())
    panelAnchor:SetWidth(map:GetWidth())
    panelAnchor:SetHeight(map:GetHeight())
    panelAnchor:SetFrameStrata(map:GetFrameStrata())
    panelAnchor:SetFrameLevel(map:GetFrameLevel())
    panelAnchor:ClearAllPoints()
    panelAnchor:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    ReanchorAddonPanel(panel, panelAnchor)
    active.panel = panel
  end

  local function CreateFarmMap()
    frame = CreateFrame("Frame", "ShaguTweaksFarmMap", UIParent)
    frame:Hide()
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetWidth(size); frame:SetHeight(size)
    if type(config.x) == "number" and type(config.y) == "number" then
      frame:SetPoint("CENTER", UIParent, "CENTER", config.x, config.y)
    else
      frame:SetPoint("CENTER", UIParent, "CENTER", -160, 80)
    end
    frame:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 2, 2)
    close:SetFrameLevel(frame:GetFrameLevel() + 3)
    close:SetScript("OnClick", function() frame:Hide() end)
    local lock = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    lock:SetPoint("RIGHT", close, "LEFT", -2, 0)
    lock:SetWidth(64); lock:SetHeight(20)
    lock:SetFrameLevel(frame:GetFrameLevel() + 3)
    lock:SetText(config.locked and T["Unlock"] or T["Lock"])
    lock:SetScript("OnClick", function()
      config.locked = not config.locked
      if config.locked then StopMoving() end
      lock:SetText(config.locked and T["Unlock"] or T["Lock"])
    end)
    frame:SetScript("OnHide", Restore)
    table.insert(UISpecialFrames, frame:GetName())
  end

  local function Toggle()
    if active then frame:Hide(); return end
    if not frame then CreateFarmMap() end
    local useSquare = ShaguTweaks_config[T["Minimap Square"]] == 1
    local mask = map.GetMaskTexture and map:GetMaskTexture()
    if type(mask) ~= "string" or mask == "" then mask = useSquare and squareMask or roundMask end
    if string.lower(mask) == string.lower(squareMask) then useSquare = true end
    active = {
      parent = map:GetParent(), shown = map:IsShown(), clusterShown = MinimapCluster:IsShown(),
      scale = map:GetScale(), alpha = map:GetAlpha(), zoom = map:GetZoom(),
      strata = map:GetFrameStrata(), level = map:GetFrameLevel(),
      width = map:GetWidth(), height = map:GetHeight(), points = SavePoints(map), controls = {},
      dragStart = map:GetScript("OnDragStart"), dragStop = map:GetScript("OnDragStop"),
      wheel = map:GetScript("OnMouseWheel"), wheelEnabled = map:IsMouseWheelEnabled(),
      mask = mask, maskShape = useSquare and "square" or "round",
    }
    KeepAddonPanelInPlace()
    for _, name in ipairs(minimapControls) do HideControl(_G[name]) end
    HideControl(map.border)
    local color = ShaguTweaks.UIBorder
    frame:SetBackdropBorderColor(color and color.r or .7, color and color.g or .7, color and color.b or .7, 1)
    map:ClearAllPoints()
    map:SetParent(frame)
    map:SetScale(1)
    map:SetFrameStrata(frame:GetFrameStrata())
    map:SetFrameLevel(frame:GetFrameLevel() + 1)
    map:SetPoint("CENTER", frame, "CENTER", 0, 0)
    active.arrow = KeepArrowOpaque(map, frame)
    -- A mouse-catching overlay prevents the native minimap from seeing hover.
    if not active.dragStart and not active.dragStop then
      map:RegisterForDrag("LeftButton")
      active.registeredDrag = true
    end
    map:SetScript("OnDragStart", StartFarmDrag)
    map:SetScript("OnDragStop", StopFarmDrag)
    map:SetScript("OnMouseWheel", OnFarmWheel)
    map:EnableMouseWheel(true)
    -- Indoor terrain can vanish below full frame alpha. Fade the terrain
    -- through the minimap mask while keeping the renderer at full alpha.
    map:SetAlpha(1)
    ApplyOpacity()
    ResizeMap()
    MinimapCluster:Hide()
    map:Show()
    frame:Show()
    RefreshZoom(map, active.zoom)
  end

  local hasFarm, hasFarmMod
  for key, value in pairs(_G) do
    if type(key) == "string" and string.find(key, "^SLASH_") and type(value) == "string" then
      local alias = string.lower(value)
      if alias == "/farm" then hasFarm = true end
      if alias == "/farmmod" then hasFarmMod = true end
    end
  end
  local nextAlias = 1
  if not hasFarm then SLASH_SHAGUTWEAKSFARM1 = "/farm"; nextAlias = 2 end
  if not hasFarmMod then _G["SLASH_SHAGUTWEAKSFARM" .. nextAlias] = "/farmmod" end
  if not hasFarm or not hasFarmMod then SlashCmdList.SHAGUTWEAKSFARM = Toggle end
end
