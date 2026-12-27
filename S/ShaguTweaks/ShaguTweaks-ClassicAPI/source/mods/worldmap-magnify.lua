-- World map zoom and panning adapted from lookino and paokkerkir's
-- Magnify (MIT), https://github.com/paokkerkir/Magnify. See LICENSES/Magnify-MIT.txt.
local T = ShaguTweaks.T
local API = ShaguTweaks.API
local HookScript = ShaguTweaks.HookScript

local pulseOption = ShaguTweaks:register({
  title = T["World Map Disable Yellow Pulse"],
  description = T["Hide the yellow pulse around the player marker when opening the world map."],
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = false,
  enable = function()
    local pulse = WorldMapPing
    if not pulse then return end
    pulse:Hide()
    ShaguTweaks.hooksecurefunc(pulse, "Show", function() pulse:Hide() end)
  end,
})

local module = ShaguTweaks:register({
  title = T["Magnify"],
  description = T["Choose where mouse-wheel zoom focuses. Left-drag to pan while zoomed in. Disabled while standalone Magnify is loaded."],
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  key = "magnifyMode",
  labels = { T["Disabled"], T["Pan towards cursor"], T["Pan towards player"] },
  values = { "disabled", "cursor", "player" },
  default = "disabled",
  enabled = true,
  conflicts = "Magnify",
})

local ZOOM_STEP, MAX_ZOOM = .2, 4

local function Clamp(value, maximum)
  return math.max(0, math.min(value, maximum))
end

local function PlayerMapPosition()
  local x, y = GetPlayerMapPosition("player")
  if x and y and (x ~= 0 or y ~= 0) then return x, y end
end

-- The client creates the player arrow as an unnamed model on WorldMapFrame.
local function FindPlayerArrow()
  for _, child in ipairs({ WorldMapFrame:GetChildren() }) do
    if child:IsObjectType("Model") and not child:GetName() then
      local model = child:GetModel()
      if type(model) == "string" and string.find(string.lower(model), "minimaparrow", 1, true) then return child end
    end
  end
end

module.enable = function(self)
  local mode = ShaguTweaks_config[self.key]
  if self.init or (mode ~= "cursor" and mode ~= "player") then return end
  local init = CreateFrame("Frame")
  self.init = init
  init:RegisterEvent("PLAYER_ENTERING_WORLD")
  init:SetScript("OnEvent", function()
    init:UnregisterAllEvents()
    if IsAddOnLoaded("Magnify") or WorldMapFrameScrollFrame or Cartographer or METAMAP_TITLE
      or (pfUI and pfUI.map) then return end

    local map, detail, button = WorldMapFrame, WorldMapDetailFrame, WorldMapButton
    if not map or not detail or not button or not detail:GetPoint(1) then return end

    local viewport = CreateFrame("ScrollFrame", nil, map)
    button.zoomViewport = viewport
    -- A separate, unscaled scroll child keeps scroll offsets in viewport units.
    local canvas = CreateFrame("Frame", nil, viewport)
    local baseScale, width, height
    local zoom = 1
    local scrollX, scrollY = 0, 0
    local panX, panY, startX, startY, moved
    local player = WorldMapPlayer
    local showArrow = ShowWorldMapArrowFrame
    local playerHalfWidth = (player and player:GetWidth() or 16) / 2
    local playerHalfHeight = (player and player:GetHeight() or 16) / 2
    local ping = ShaguTweaks_config[pulseOption.title] ~= 1 and WorldMapPing
    local pingScale = ping and ping:GetScale()
    local pingLayer, pingViewScale
    if pingScale then
      -- Models can draw outside the scroll child. Position the pulse in the
      -- viewport itself and mask it without pausing its native fade.
      pingLayer = CreateFrame("Frame", nil, viewport)
      pingLayer:SetAllPoints(viewport)
      ping:SetParent(pingLayer)
    end

    local function IsInsideViewport(x, y, halfWidth, halfHeight)
      return x >= halfWidth and x <= width - halfWidth
        and y >= halfHeight and y <= height - halfHeight
    end

    local function UpdatePlayerMarkers()
      local clipArrow = showArrow and zoom > 1
      local visiblePing = pingLayer and ping:IsVisible()
      if not clipArrow and not visiblePing then return end
      local x, y = PlayerMapPosition()
      if not x then
        if clipArrow then showArrow(nil) end
        if visiblePing then pingLayer:SetAlpha(0) end
        return
      end
      x = x * width * zoom - scrollX
      y = y * height * zoom - scrollY
      -- The arrow is drawn by the client, outside the ScrollFrame's clipping.
      -- Let the native update show it again when it reenters the viewport.
      local scale = baseScale * zoom
      if clipArrow and not IsInsideViewport(x, y, playerHalfWidth * scale, playerHalfHeight * scale) then
        showArrow(nil)
      end

      if not visiblePing then return end
      x = x - 7 * pingViewScale
      y = y + 9 * pingViewScale
      local halfWidth = ping:GetWidth() * pingViewScale / 2
      local halfHeight = ping:GetHeight() * pingViewScale / 2
      if not IsInsideViewport(x, y, halfWidth, halfHeight) then
        pingLayer:SetAlpha(0)
        return
      end
      ping:SetPoint("CENTER", viewport, "TOPLEFT", x / pingViewScale, -y / pingViewScale)
      pingLayer:SetAlpha(1)
    end

    local function SetScroll(x, y)
      scrollX = Clamp(x, width * (zoom - 1))
      scrollY = Clamp(y, height * (zoom - 1))
      -- Vanilla's horizontal offset is signed the opposite way from vertical.
      viewport:SetHorizontalScroll(-scrollX)
      viewport:SetVerticalScroll(scrollY)
      UpdatePlayerMarkers()
    end

    local function SetZoom(value, x, y)
      zoom = value
      canvas:SetWidth(width * zoom)
      canvas:SetHeight(height * zoom)
      detail:SetScale(baseScale * zoom)
      viewport:UpdateScrollChildRect()
      SetScroll(x, y)
    end

    local function StopPan()
      panX, panY, moved = nil, nil, nil
      viewport:SetScript("OnUpdate", nil)
    end

    local area = WorldMapFrameAreaFrame
    local function FitNativeLayout()
      local point, relative, relativePoint, x, y = detail:GetPoint(1)
      if not point then return end
      -- Native minimize anchors to the detail frame's parent. After reparenting
      -- that is the scroll child, so interpret that anchor against the map.
      if not relative or relative == canvas then relative = map end
      baseScale = detail:GetScale()
      width, height = detail:GetWidth() * baseScale, detail:GetHeight() * baseScale
      viewport:SetWidth(width)
      viewport:SetHeight(height)
      viewport:ClearAllPoints()
      viewport:SetPoint(point, relative, relativePoint or point, (x or 0) * baseScale, (y or 0) * baseScale)

      detail:SetParent(canvas)
      detail:ClearAllPoints()
      detail:SetPoint("TOPLEFT", canvas, "TOPLEFT")
      button:SetScale(1)
      if pingLayer then
        pingViewScale = pingScale * baseScale
        ping:SetScale(pingViewScale)
        pingLayer:SetFrameLevel(button:GetFrameLevel() + 1)
      end
      if area then area:SetFrameLevel(button:GetFrameLevel() + 1) end
      local reveal = shagutweaks_mapreveal_onmap
      if reveal then
        reveal:ClearAllPoints()
        reveal:SetPoint("TOPLEFT", viewport, "TOPLEFT", 1, 19)
      end
      StopPan()
      SetZoom(1, 0, 0)
    end

    local function UpdatePan()
      local x, y = GetCursorPosition()
      local dx = (panX - x) / viewport:GetEffectiveScale()
      local dy = (y - panY) / viewport:GetEffectiveScale()
      if moved or math.abs(dx) >= 3 or math.abs(dy) >= 3 then
        moved = true
        SetScroll(startX + dx, startY + dy)
      end
    end

    local function OnMouseWheel()
      if ShaguTweaks.AdjustWorldMapWindow and ShaguTweaks.AdjustWorldMapWindow(arg1) then return end
      if API.IsControlKeyDown() or API.IsShiftKeyDown() then return end
      local nextZoom = math.max(1, math.min(MAX_ZOOM, zoom + arg1 * ZOOM_STEP))
      if nextZoom == zoom then return end
      if mode == "player" then
        local x, y = PlayerMapPosition()
        if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
          SetZoom(nextZoom, width * (x * nextZoom - .5), height * (y * nextZoom - .5))
          return
        end
      end
      local left, top = viewport:GetLeft(), viewport:GetTop()
      if not left or not top then return end
      local scale = viewport:GetEffectiveScale()
      local x, y = GetCursorPosition()
      x, y = x / scale - left, top - y / scale
      local ratio = nextZoom / zoom
      SetZoom(nextZoom, (scrollX + x) * ratio - x, (scrollY + y) * ratio - y)
    end

    local nativeMouseUp = button:GetScript("OnMouseUp")
    if area then
      area:SetParent(map)
      area:ClearAllPoints()
      area:SetPoint("TOP", viewport, "TOP", 0, -10)
    end
    viewport:SetScrollChild(canvas)
    button:SetParent(detail)
    FitNativeLayout()

    ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", FitNativeLayout)
    ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", FitNativeLayout)
    HookScript(map, "OnHide", StopPan)
    HookScript(map, "OnShow", function()
      -- A zoom kept from the last visit can leave the player outside the view,
      -- where the arrow is hidden.
      if zoom > 1 then SetZoom(1, 0, 0) end
      -- The viewport paints over the arrow unless the arrow is on a higher
      -- frame level, and a level set once at login does not last.
      local arrow = FindPlayerArrow()
      if arrow then arrow:SetFrameLevel(255) end
    end)

    local nativeUpdate = button:GetScript("OnUpdate")
    button:SetScript("OnUpdate", function(elapsed)
      -- A newly shown or reanchored scroll child can lack a resolved center.
      -- FrameXML assumes both coordinates are valid on every visible update.
      local x, y = button:GetCenter()
      if not x or not y then return end
      if nativeUpdate then nativeUpdate(elapsed) end
      UpdatePlayerMarkers()
    end)

    local continent, zone, texture
    local function UpdateMap()
      local c, z, t = GetCurrentMapContinent(), GetCurrentMapZone(), GetMapInfo()
      if c ~= continent or z ~= zone or t ~= texture then
        continent, zone, texture = c, z, t
        StopPan()
        if zoom > 1 then SetZoom(1, 0, 0) end
      end
    end
    UpdateMap()
    ShaguTweaks.hooksecurefunc("WorldMapFrame_Update", UpdateMap)

    button:EnableMouseWheel(1)
    HookScript(button, "OnMouseWheel", OnMouseWheel)
    HookScript(button, "OnMouseDown", function()
      if arg1 ~= "LeftButton" or zoom <= 1 then return end
      panX, panY = GetCursorPosition()
      startX, startY = scrollX, scrollY
      moved = nil
      viewport:SetScript("OnUpdate", UpdatePan)
    end)
    button:SetScript("OnMouseUp", function()
      if arg1 == "LeftButton" and panX then
        UpdatePan()
        local dragged = moved
        StopPan()
        if dragged then return end
      end
      if nativeMouseUp then
        nativeMouseUp()
      else
        WorldMapButton_OnClick(arg1, button)
      end
    end)
  end)
end
