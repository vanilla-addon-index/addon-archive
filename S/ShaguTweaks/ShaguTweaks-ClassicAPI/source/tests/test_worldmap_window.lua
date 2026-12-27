local root = (arg and arg[1]) or "."
local env = dofile(root .. "/tests/fixtures/module_mock.lua")()

local map = env.CreateFrame("Frame", "WorldMapFrame")
map.IsShown = map.IsVisible
map.scale = 1
map.GetScale = function(self) return self.scale end
map.SetScale = function(self, scale) self.scale = scale end
map.Raise = function() error("native map layering must be preserved") end
local canvas = env.CreateFrame("Button", "WorldMapButton", map)
local detail = env.CreateFrame("Frame", "WorldMapDetailFrame", map)
local scroll = env.CreateFrame("ScrollFrame", "WorldMapFrameScrollFrame", map)
local mapFrames = { map, canvas, detail, scroll }
for _, frame in ipairs(mapFrames) do
  frame.strata = "MEDIUM"
  frame.GetFrameStrata = function(self) return self.strata end
  frame.SetFrameStrata = function(self, strata)
    assert(strata == "FULLSCREEN")
    self.strata = strata
  end
end
local function SwitchMode(name, minimized)
  env.WORLDMAP_WINDOWED = minimized
  for _, frame in ipairs(mapFrames) do frame.strata = "MEDIUM" end
  env.hooks[name]()
  for _, frame in ipairs(mapFrames) do assert(frame.strata == "FULLSCREEN") end
end
canvas.GetWidth = function() return 1002 end
canvas.GetHeight = function() return 668 end
local continent = env.CreateFrame("Frame", "WorldMapContinentDropDown", map)
local zone = env.CreateFrame("Frame", "WorldMapZoneDropDown", map)
continent.GetEffectiveScale = function() return map.scale * .8 end
zone.GetEffectiveScale = continent.GetEffectiveScale
local left, bottom, top = 240, 600, 620
local function AddGeometry(control)
  control.GetLeft = function(self) return left / self:GetEffectiveScale() end
  control.GetBottom = function(self) return bottom / self:GetEffectiveScale() end
  control.GetTop = function(self) return top / self:GetEffectiveScale() end
end
AddGeometry(continent)
AddGeometry(zone)
env.UIParent = env.CreateFrame("Frame", "UIParent")
env.UIParent.GetEffectiveScale = function() return .8 end
env.UIParent.GetLeft = function() return 0 end
env.UIParent.GetBottom = function() return 0 end
env.UIParent.GetWidth = function() return 1250 end
env.UIParent.GetHeight = function() return 1000 end

local list = env.CreateFrame("Frame", "DropDownList1")
local listHeight = 80
list.IsShown = list.IsVisible
list.GetScale = function(self) return self.scale end
list.SetScale = function(self, scale) self.scale = scale end
list.GetEffectiveScale = function(self) return self.scale * .9 end
list.GetWidth = function() return 250 end
list.GetHeight = function() return listHeight end
list.SetPoint = function(self, point, relative, relativePoint, x, y)
  assert(relative == env[env.UIDROPDOWNMENU_OPEN_MENU])
  assert(relativePoint == (point == "TOPLEFT" and "BOTTOMLEFT" or "TOPLEFT"))
  assert(math.abs(y * self:GetEffectiveScale()) <= 2 * relative:GetEffectiveScale() + .0001)
  local anchorY = relativePoint == "BOTTOMLEFT" and relative:GetBottom() or relative:GetTop()
  self.point = point
  self.x = relative:GetLeft() * relative:GetEffectiveScale() + x * self:GetEffectiveScale()
  self.y = anchorY * relative:GetEffectiveScale() + y * self:GetEffectiveScale()
end
list:Hide()
env.UISpecialFrames = {}
env.UIPanelWindows = { WorldMapFrame = {} }
env.BlackoutWorld = env.CreateFrame("Frame")
env.ShaguTweaks_config = { WorldMapScale = .5 }
env.ShaguTweaks.API.IsShiftKeyDown = function() return false end
env.ShaguTweaks.API.IsControlKeyDown = function() return true end
env.ShaguTweaks.API.GetUnexploredMapTextures = function() end
local mapClicks = 0
env.WorldMapButton_OnClick = function() mapClicks = mapClicks + 1 end
local transportClicks = 0
env.SlashCmdList = {
  OCTOBUS = function(command) assert(command == ""); transportClicks = transportClicks + 1 end,
}
env.OctoBusPanel = env.CreateFrame("Frame", "OctoBusPanel")
env.OctoBusPanel.IsShown = env.OctoBusPanel.IsVisible
local busInstalled, busLoaded
env.GetAddOnInfo = function(name) assert(name == "OctoBus"); return busInstalled and name end
env.IsAddOnLoaded = function(name) assert(name == "OctoBus"); return busLoaded end
env.WorldMapZoomOutButton = env.CreateFrame("Button", "WorldMapZoomOutButton", map)
local guide = env.CreateFrame("Frame", "WorldMapPositioningGuide", map)
local createFrame = env.CreateFrame
env.CreateFrame = function(kind, name, parent, template)
  local frame = createFrame(kind, name, parent)
  frame.CreateTexture = function() return createFrame("Texture", nil, frame) end
  if name == "ShaguTweaksMinimizedMapTransports" then
    assert(template == "UIPanelCloseButton")
    frame.SetPoint = function(self, point, relative, relativePoint, x, y)
      assert(point == "TOPLEFT" and relative == guide and relativePoint == "TOPLEFT")
      self.x, self.y = x, y
    end
    frame.SetFrameStrata = function(self, strata) self.strata = strata end
  end
  return frame
end
env.ShaguTweaks.HookScript = function(frame, script, callback)
  local previous = frame:GetScript(script)
  frame:SetScript(script, function()
    if previous then previous() end
    callback()
  end)
end
env.ShaguTweaks.hooksecurefunc = function(name, callback)
  local previous = env.hooks[name]
  env.hooks[name] = function()
    if previous then previous() end
    callback()
  end
end

local function Open(owner, nativeScale)
  list:Hide()
  list:SetScale(nativeScale)
  env.UIDROPDOWNMENU_OPEN_MENU = owner
  list:Show()
  -- The native menu can reset the anchor after Show has already run.
  list.point, list.x, list.y = "BOTTOMRIGHT", -200, 900
  env.hooks.ToggleDropDownMenu()
end
local function Match(control)
  assert(math.abs(list:GetEffectiveScale() - control:GetEffectiveScale()) < .0001)
end

env.Load(root .. "/mods/worldmap-transports.lua")
assert(env.module.title == "World Map Transports" and env.module.enabled)
assert(env.module.unavailable() == "Install OctoBus for this option.")
env.module:enable()
assert(not env.module.init and not env.ShaguTweaksWorldMapTransports)
busInstalled = true
assert(env.module.unavailable() == "Enable OctoBus for this option.")
busLoaded = true
assert(not env.module.unavailable())
env.module:enable()
env.Invoke(env.module.init, "OnEvent", "PLAYER_ENTERING_WORLD")
local transports, minimizedTransports = env.module.transports, env.module.minimizedTransports
assert(transports:IsVisible() and not minimizedTransports:IsVisible())
assert(minimizedTransports.x == 1 and minimizedTransports.y == 4)
assert(minimizedTransports.strata == "FULLSCREEN_DIALOG")
env.Invoke(transports, "OnClick")
assert(transportClicks == 1)
env.WORLDMAP_WINDOWED = 1
env.hooks.WorldMapFrame_Minimize()
assert(minimizedTransports:IsVisible() and not transports:IsVisible())
env.WORLDMAP_WINDOWED = 0
env.hooks.WorldMapFrame_Maximize()
assert(transports:IsVisible() and not minimizedTransports:IsVisible())

env.Load(root .. "/mods/worldmap-window.lua")
env.module:enable()
env.Invoke(env.module.delay, "OnEvent", "PLAYER_ENTERING_WORLD")
Open("WorldMapContinentDropDown", 1)
Match(continent)
assert(list.point == "TOPLEFT" and math.abs(list.x - 243.2) < .0001)
assert(math.abs(list.y - 599.2) < .0001)
env.Invoke(map, "OnMouseWheel", nil, 1)
assert(env.ShaguTweaks_config.WorldMapScale == .6)
Match(continent)

map:SetScale(1.4)
Open("WorldMapZoneDropDown", 1)
Match(zone)

-- A long list near the top should stay below and shrink to fit the screen.
listHeight, left, bottom, top = 850, 900, 690, 715
Open("WorldMapZoneDropDown", 1)
assert(list.point == "TOPLEFT" and list:GetEffectiveScale() < zone:GetEffectiveScale())
assert(math.abs(list.y - listHeight * list:GetEffectiveScale() - 6.4) < .0001)
assert(math.abs(list.x + list:GetWidth() * list:GetEffectiveScale() - 993.6) < .0001)

-- The game can report the dragged control above the UIParent height in
-- scaled coordinates. Keep the normal gap instead of shifting the anchor.
listHeight, left, bottom, top = 80, 240, 935, 955
Open("WorldMapContinentDropDown", 1)
assert(list.point == "TOPLEFT" and math.abs(list.y - (935 - 2.24)) < .0001)

-- A low window should open upward when there is more room above the control.
listHeight, left, bottom, top = 350, 240, 70, 95
Open("WorldMapZoneDropDown", 1)
bottom, top = 60, 85
env.Invoke(map, "OnMouseUp")
Match(zone)
assert(list.point == "BOTTOMLEFT" and math.abs(list.y - 87.24) < .0001)

Open("AnotherDropDown", .75)
assert(list:GetScale() == .75 and list.point == "BOTTOMRIGHT")
env.Invoke(map, "OnMouseWheel", nil, -1)
assert(list:GetScale() == .75)

env.ShaguTweaks_config.WorldMapScale = 1.3
SwitchMode("WorldMapFrame_Minimize", 1)
assert(map:GetScale() == .85)
assert(env.ShaguTweaks_config.WorldMapMinimized == nil)
assert(minimizedTransports:IsVisible() and not transports:IsVisible())
env.Invoke(minimizedTransports, "OnClick")
assert(transportClicks == 2)
env.Invoke(map, "OnMouseWheel", nil, -1)
assert(env.ShaguTweaks_config.WorldMapScale == 1.3)
assert(env.ShaguTweaks_config.WorldMapMinimizedScale == .75)

SwitchMode("WorldMapFrame_Maximize", 0)
assert(map:GetScale() == 1.3)
assert(env.ShaguTweaks_config.WorldMapMinimized == nil)
assert(transports:IsVisible() and not minimizedTransports:IsVisible())
map:SetAlpha(.5)
env.WorldMapButton_OnClick("MiddleButton", canvas)
assert(mapClicks == 0 and map.alpha == 1 and map:GetScale() == .85)
assert(env.ShaguTweaks_config.WorldMapScale == nil and env.ShaguTweaks_config.WorldMapMinimizedScale == .75)
env.WorldMapButton_OnClick("RightButton", canvas)
assert(mapClicks == 1)

env.WORLDMAP_WINDOWED = 1
map:Hide()
map:Show()
assert(map:GetScale() == .75)
map:SetAlpha(.6)
env.Invoke(map, "OnMouseUp", nil, "MiddleButton")
assert(map.alpha == 1 and map:GetScale() == .85 and env.ShaguTweaks_config.WorldMapMinimizedScale == nil)

env.CreateFrame("FontString", "shagutweaks_mapreveal_onmapText", map)
env.Load(root .. "/mods/worldmap-reveal.lua")
env.module:enable()
local reveal = env.shagutweaks_mapreveal_onmap
assert(not reveal:IsVisible())
env.WORLDMAP_WINDOWED = 0
env.hooks.WorldMapFrame_Maximize()
assert(reveal:IsVisible())
env.WORLDMAP_WINDOWED = 1
env.hooks.WorldMapFrame_Minimize()
assert(not reveal:IsVisible())

local function CheckStartup(saved, nativeMode, turtleStartup, windowEnabled, expectedMode)
  local reload = dofile(root .. "/tests/fixtures/module_mock.lua")()
  local window = reload.CreateFrame("Frame", "WorldMapFrame")
  window.IsShown = window.IsVisible
  window.SetScale = function(self, scale) self.scale = scale end
  window.SetWidth = function(self, width) self.width = width end
  window.SetHeight = function(self, height) self.height = height end
  if nativeMode == 1 then window:SetWidth(720); window:SetHeight(521) end
  window:Hide()
  local button = reload.CreateFrame("Button", "WorldMapButton", window)
  button.GetWidth, button.GetHeight = canvas.GetWidth, canvas.GetHeight
  reload.BlackoutWorld = reload.CreateFrame("Frame")
  reload.UISpecialFrames, reload.UIPanelWindows = {}, { WorldMapFrame = {} }
  reload.ShaguTweaks_config = { WorldMapMinimized = saved, WorldMapMinimizedScale = .55, WorldMapScale = 1.25 }
  reload.ShaguTweaks.TurtleWorldMapStartup = turtleStartup
  reload.WORLDMAP_WINDOWED = nativeMode
  local queued
  reload.C_Timer = { After = function(_, callback) queued = callback end }
  reload.ToggleWorldMap = function()
    if window:IsShown() then window:Hide() else window:Show() end
  end
  reload.WorldMapButton_OnClick = function() end
  reload.GetMapInfo = function() return "World" end
  reload.ShaguTweaks.WorldMapZoneData = { byFile = {}, crossings = {} }
  reload.WorldMapFrame_Minimize = function()
    reload.WORLDMAP_WINDOWED = 1
    window:Show()
  end
  reload.WorldMapFrame_Maximize = function()
    reload.WORLDMAP_WINDOWED = 0
  end
  reload.ShaguTweaks.hooksecurefunc = function(name, callback)
    local original = reload[name]
    if not original then return end
    reload[name] = function()
      original()
      callback()
    end
  end
  reload.ShaguTweaks.HookScript = function(frame, script, callback)
    local original = frame:GetScript(script)
    frame:SetScript(script, function()
      if original then original() end
      callback()
    end)
  end
  if windowEnabled then
    reload.Load(root .. "/mods/worldmap-window.lua")
    reload.module:enable()
    reload.Invoke(reload.module.delay, "OnEvent", "PLAYER_ENTERING_WORLD")
    if nativeMode == 1 then assert(window.width == 720 and window.height == 521) end
  end
  local tweaks
  function reload.ShaguTweaks:register(module)
    if module.title == "World Map Tweaks" then tweaks = module end
    return module
  end
  reload.Load(root .. "/mods/worldmap-tweaks.lua")
  tweaks:enable()
  local init = reload.frames[table.getn(reload.frames)]
  reload.Invoke(init, "OnEvent", "PLAYER_ENTERING_WORLD")
  assert((queued == nil) == turtleStartup)
  -- A startup layout change from another addon must not overwrite saved mode.
  if nativeMode == 1 then reload.WorldMapFrame_Minimize() else reload.WorldMapFrame_Maximize() end
  window:Hide()
  assert(reload.ShaguTweaks_config.WorldMapMinimized == saved)
  local restore = queued or reload.ShaguTweaks.RestoreWorldMapMode
  restore()
  assert(reload.WORLDMAP_WINDOWED == expectedMode and not window:IsShown())
  if windowEnabled then assert(window.scale == (expectedMode == 1 and .55 or 1.25)) end
  assert(reload.ShaguTweaks_config.WorldMapMinimized == saved)
  reload.WorldMapFrame_Minimize()
  assert(reload.ShaguTweaks_config.WorldMapMinimized == true)
  reload.WorldMapFrame_Maximize()
  assert(reload.ShaguTweaks_config.WorldMapMinimized == false)
end
CheckStartup(true, 0, false, false, 1)
CheckStartup(true, 0, true, false, 1)
CheckStartup(true, 0, true, true, 1)
CheckStartup(true, 1, true, true, 1)
CheckStartup(false, 1, false, true, 0)
CheckStartup(false, 1, true, false, 0)
CheckStartup(nil, 1, true, false, 1)
print("World Map Window layout, dropdowns, and minimized controls passed")
