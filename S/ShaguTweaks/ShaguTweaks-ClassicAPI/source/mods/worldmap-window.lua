local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API
local HookScript = ShaguTweaks.HookScript

local module = ShaguTweaks:register({
  title = T["World Map Window"],
  description = T["Makes the world map movable. Ctrl+Mousewheel scales each layout. Ctrl+Middle Click resets its size and transparency."],
  expansions = { ["vanilla"] = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = true,
})

local DEFAULT_SCALE = .85
local MIN_SCALE, MAX_SCALE = .4, 2

local function AddSpecialFrame(name)
  for i = 1, table.getn(UISpecialFrames) do
    if UISpecialFrames[i] == name then return end
  end
  table.insert(UISpecialFrames, name)
end

local function ScaleSetting()
  if WORLDMAP_WINDOWED == 1 then return "WorldMapMinimizedScale" end
  return "WorldMapScale"
end

-- Keep the existing setting for the large layout and save the small layout separately.
local function GetSavedScale()
  local scale = ShaguTweaks_config and tonumber(ShaguTweaks_config[ScaleSetting()])
  if not scale then return DEFAULT_SCALE end
  if scale < MIN_SCALE then return MIN_SCALE end
  if scale > MAX_SCALE then return MAX_SCALE end
  return scale
end

local function SaveScale(scale)
  if not ShaguTweaks_config then return end
  ShaguTweaks_config[ScaleSetting()] = scale
end

-- Turtle WoW Compatibility re-applies the window layout after Turtle's own
-- WorldMapFrame_Maximize and uses this instead of a fixed scale.
ShaguTweaks.GetWorldMapScale = GetSavedScale

-- The window's title bar is drawn above the frame's top edge (Turtle places
-- the title 17 units above it), so clicks there missed the frame and only
-- the dropdown row could be dragged. Extend the frame's clickable area up to
-- the top of the title. The close and minimize buttons are child frames on
-- a higher level, so they keep their clicks.
local TITLE_MARGIN = 6

local function TitleHeightAboveFrame()
  local title = WorldMapFrameTitle
  if not title then return 0 end

  -- Prefer the anchor: exact, and valid before the layout is computed.
  local count = title.GetNumPoints and title:GetNumPoints() or 1
  for i = 1, count do
    local point, relativeTo, relativePoint, _, y = title:GetPoint(i)
    if point == "TOP" and relativeTo == WorldMapFrame
      and (relativePoint == nil or relativePoint == "TOP") and y then
      return y
    end
  end

  local frameTop, titleTop = WorldMapFrame:GetTop(), title:GetTop()
  if frameTop and titleTop then return titleTop - frameTop end
  return 0
end

local function UpdateDragArea()
  local extra = TitleHeightAboveFrame()
  if extra > 0 then
    extra = math.floor(extra + TITLE_MARGIN + .5)
    if extra > 40 then extra = 40 end
  else
    extra = 0
  end

  WorldMapFrame:SetHitRectInsets(0, 0, -extra, 0)
end

ShaguTweaks.UpdateWorldMapDragArea = UpdateDragArea

local function LayoutMapDropDown()
  local list = DropDownList1
  local owner = UIDROPDOWNMENU_OPEN_MENU
  if not list or not list:IsShown() then return end
  if owner ~= "WorldMapContinentDropDown" and owner ~= "WorldMapZoneDropDown" then return end

  local control = _G[owner]
  local controlScale, listScale = control:GetEffectiveScale(), list:GetEffectiveScale()
  local width, height = list:GetWidth(), list:GetHeight()
  if controlScale <= 0 or listScale <= 0 or width <= 0 or height <= 0 then return end

  local left, bottom, top = control:GetLeft(), control:GetBottom(), control:GetTop()
  local uiLeft, uiBottom = UIParent:GetLeft(), UIParent:GetBottom()
  if not left or not bottom or not top or not uiLeft or not uiBottom then return end

  local uiScale = UIParent:GetEffectiveScale()
  local margin = 8 * uiScale
  local screenWidth = UIParent:GetWidth() * uiScale
  local screenHeight = UIParent:GetHeight() * uiScale
  local dropLeft = left * controlScale - uiLeft * uiScale
  local dropBottom = bottom * controlScale - uiBottom * uiScale
  local dropTop = top * controlScale - uiBottom * uiScale
  local gap = 2 * controlScale
  local belowRoom = dropBottom - gap - margin
  local aboveRoom = screenHeight - margin - dropTop - gap
  local openBelow = belowRoom >= height * controlScale or belowRoom >= aboveRoom
  local room = math.min(openBelow and belowRoom or aboveRoom, screenHeight - 2 * margin)
  local scale = math.min(controlScale, room / height, (screenWidth - 2 * margin) / width)
  if scale <= 0 then return end

  local x = math.max(margin, math.min(dropLeft + 8 * controlScale, screenWidth - margin - width * scale))
  -- Screen bounds may affect the popup's scale or side, but its vertical
  -- offset must stay relative to the control even after the map is dragged.
  local y = openBelow and -gap or gap
  list:SetScale(list:GetScale() * scale / listScale)
  list:ClearAllPoints()
  list:SetPoint(openBelow and "TOPLEFT" or "BOTTOMLEFT", control, openBelow and "BOTTOMLEFT" or "TOPLEFT",
    (x - dropLeft) / scale, y / scale)
end

local function RestoreMapStrata(frame)
  if not frame then return end
  local strata = frame:GetFrameStrata()
  if strata ~= "FULLSCREEN" and strata ~= "FULLSCREEN_DIALOG" and strata ~= "TOOLTIP" then
    frame:SetFrameStrata("FULLSCREEN")
  end
end

local function ApplyLayout()
  WorldMapFrame:SetScale(GetSavedScale())
  -- Windowed layouts can leave the map canvas on UIParent's MEDIUM strata.
  -- Restore the native map strata without covering dialog and tooltip layers.
  RestoreMapStrata(WorldMapFrame)
  RestoreMapStrata(WorldMapFrameScrollFrame)
  RestoreMapStrata(WorldMapDetailFrame)
  RestoreMapStrata(WorldMapButton)
  UpdateDragArea()
  LayoutMapDropDown()
end

local function ResetMapLayout(button)
  if button ~= "MiddleButton" or not API.IsControlKeyDown() then return end
  SaveScale(nil)
  WorldMapFrame:SetAlpha(1)
  ApplyLayout()
  return true
end

function ShaguTweaks.AdjustWorldMapWindow(delta)
  if not ShaguTweaks.WorldMapWindowActive then return end
  if API.IsShiftKeyDown() then
    WorldMapFrame:SetAlpha(WorldMapFrame:GetAlpha() + delta / 10)
  elseif API.IsControlKeyDown() then
    local scale = WorldMapFrame:GetScale() + delta / 10
    scale = math.max(MIN_SCALE, math.min(MAX_SCALE, scale))
    WorldMapFrame:SetScale(scale)
    SaveScale(scale)
    LayoutMapDropDown()
  else
    return
  end
  return true
end

module.enable = function(self)
  -- Only advertise the window as active after the delayed compatibility check.
  -- Turtle WoW consumes this flag instead of looking at config alone.
  ShaguTweaks.WorldMapWindowActive = nil

  -- Reuse one initialization frame so repeated enable() calls cannot stack
  -- PLAYER_ENTERING_WORLD handlers or duplicate WorldMapFrame hooks.
  if not self.delay then
    self.delay = CreateFrame("Frame")
  end

  local delay = self.delay
  delay:RegisterEvent("PLAYER_ENTERING_WORLD")
  delay:SetScript("OnEvent", function()
    -- Do not touch the stock world-map controls at all when a dedicated map
    -- addon owns them. Run this before replacing ToggleWorldMap or adding hooks.
    if Cartographer or METAMAP_TITLE then
      ShaguTweaks.WorldMapWindowActive = nil
      this:UnregisterAllEvents()
      this:Hide()
      return
    end

    ShaguTweaks.WorldMapWindowActive = true
    AddSpecialFrame("WorldMapFrame")

    -- Window mode requires a direct Show/Hide toggle instead of the stock
    -- full-screen panel toggle. Install it only after the compatibility check.
    if not self.toggleInstalled then
      self.toggleInstalled = true
      function _G.ToggleWorldMap()
        if WorldMapFrame:IsShown() then
          WorldMapFrame:Hide()
        else
          WorldMapFrame:Show()
        end
      end
    end

    UIPanelWindows["WorldMapFrame"] = { area = "center" }

    if not self.hooked then
      self.hooked = true

      -- The native dropdown code resets both scale and anchors when it opens.
      ShaguTweaks.hooksecurefunc("ToggleDropDownMenu", LayoutMapDropDown)
      -- Minimize can show the map before the native layout flag is updated.
      ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", ApplyLayout)
      ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", ApplyLayout)

      local mapClick = _G.WorldMapButton_OnClick
      if mapClick then
        _G.WorldMapButton_OnClick = function(button, owner)
          if ResetMapLayout(button) then return end
          return mapClick(button, owner)
        end
      end

      HookScript(WorldMapFrame, "OnShow", function()
        this:EnableKeyboard(false)
        this:EnableMouseWheel(1)
        ApplyLayout()
      end)

      HookScript(WorldMapFrame, "OnMouseWheel", function()
        ShaguTweaks.AdjustWorldMapWindow(arg1)
      end)

      HookScript(WorldMapFrame, "OnMouseDown", function()
        if arg1 == "MiddleButton" and API.IsControlKeyDown() then return end
        WorldMapFrame:StartMoving()
      end)

      HookScript(WorldMapFrame, "OnMouseUp", function()
        WorldMapFrame:StopMovingOrSizing()
        if not ResetMapLayout(arg1) then LayoutMapDropDown() end
      end)
    end

    WorldMapFrame:SetMovable(true)
    WorldMapFrame:EnableMouse(true)

    -- The client can restore the minimized layout before this startup handler.
    -- Its map is already scaled down, while the button dimensions are unscaled.
    if WORLDMAP_WINDOWED ~= 1 then
      WorldMapFrame:ClearAllPoints()
      WorldMapFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
      WorldMapFrame:SetWidth(WorldMapButton:GetWidth() + 15)
      WorldMapFrame:SetHeight(WorldMapButton:GetHeight() + 55)
    end
    BlackoutWorld:Hide()
    ApplyLayout()

    if ShaguTweaks.UpdateWorldMapCleanLayout then ShaguTweaks.UpdateWorldMapCleanLayout() end

    -- Initialization is complete. Keeping this event registered would repeat
    -- the full layout work on every loading screen and reset a moved window.
    this:UnregisterAllEvents()
    this:Hide()
  end)
end
