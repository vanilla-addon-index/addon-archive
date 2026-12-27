local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local standalone
env.IsAddOnLoaded = function(name) return name == "Magnify" and standalone end
env.ShaguTweaks.API.IsControlKeyDown = function() return false end
env.ShaguTweaks.API.IsShiftKeyDown = function() return false end
local map = env.CreateFrame("Frame", "WorldMapFrame")
local guide = env.CreateFrame("Frame", "WorldMapPositioningGuide", map)
local detail = env.CreateFrame("Frame", "WorldMapDetailFrame", map)
local button = env.CreateFrame("Button", "WorldMapButton", map)
local reveal = env.CreateFrame("CheckButton", "shagutweaks_mapreveal_onmap", map)
local area = env.CreateFrame("Frame", "WorldMapFrameAreaFrame", button)
local player = env.CreateFrame("Frame", "WorldMapPlayer", button)
local ping = env.CreateFrame("Model", "WorldMapPing", button)
local clicks = 0
button:SetScript("OnMouseUp", function() clicks = clicks + 1 end)

local function TrackGeometry(frame)
  frame.SetPoint = function(self, ...) self.anchor = arg end
  frame.GetPoint = function(self) return unpack(self.anchor or {}) end
  frame.SetParent = function(self, parent) self.parent = parent end
  frame.GetParent = function(self) return self.parent end
  frame.SetScale = function(self, scale) self.scale = scale end
  frame.GetScale = function(self) return self.scale or 1 end
  frame.SetWidth = function(self, width) self.width = width end
  frame.GetWidth = function(self) return self.width end
  frame.SetHeight = function(self, height) self.height = height end
  frame.GetHeight = function(self) return self.height end
  frame.GetFrameLevel = function() return 1 end
  return frame
end

for _, frame in ipairs({ map, detail, button, reveal, area, player, ping }) do TrackGeometry(frame) end
player:SetWidth(16)
player:SetHeight(16)
ping:SetScale(.4)
ping:SetWidth(50)
ping:SetHeight(50)
ping:Hide()
local arrowShown
env.ShowWorldMapArrowFrame = function(shown) arrowShown = shown end
local centerX, centerY = 500, 334
button.GetCenter = function() return centerX, centerY end
local nativeUpdates = 0
button:SetScript("OnUpdate", function()
  -- Like FrameXML, this handler assumes layout has resolved both coordinates.
  local x, y = button:GetCenter()
  assert(x and y)
  nativeUpdates = nativeUpdates + 1
  env.ShowWorldMapArrowFrame(1)
  player:SetPoint("CENTER", detail, "TOPLEFT", 300, -450)
  if ping:IsVisible() then ping:SetPoint("CENTER", detail, "TOPLEFT", 293, -459) end
end)
env.ShaguTweaks.HookScript = function(frame, script, callback)
  local original = frame:GetScript(script)
  frame:SetScript(script, function()
    if original then original() end
    callback()
  end)
end
detail:SetWidth(1002)
detail:SetHeight(668)
detail:SetPoint("TOPLEFT", guide, "TOP", -502, -69)
local createFrame = env.CreateFrame
local viewport
env.CreateFrame = function(kind, name, parent)
  local frame = TrackGeometry(createFrame(kind, name, parent))
  if kind == "ScrollFrame" then
    viewport = frame
    frame.GetEffectiveScale = function() return .8 end
    frame.GetLeft = function() return 100 end
    frame.GetTop = function() return 500 end
    frame.SetHorizontalScroll = function(self, x) self.scrollX = x end
    frame.SetVerticalScroll = function(self, y) self.scrollY = y end
    frame.SetScrollChild = function(self, child) self.child = child end
  end
  return frame
end
local cursorX, cursorY = 400, 240
env.GetCursorPosition = function() return cursorX, cursorY end
local playerX, playerY = .314, .252
env.GetPlayerMapPosition = function(unit)
  assert(unit == "player")
  return playerX, playerY
end
env.GetCurrentMapContinent = function() return 1 end
local zone = 1
env.GetCurrentMapZone = function() return zone end
env.GetMapInfo = function() return "TestMap" end

env.Load(root .. "mods/worldmap-magnify.lua")
assert(env.module.conflicts == "Magnify" and env.module.default == "disabled")
env.ShaguTweaks_config = { magnifyMode = "disabled" }
env.module:enable()
assert(not env.module.init and not viewport)
env.ShaguTweaks_config.magnifyMode = "cursor"
standalone = true
env.module:enable()
env.Invoke(env.module.init, "OnEvent", "PLAYER_ENTERING_WORLD")
assert(not viewport and button.parent == map)

standalone, env.module.init = nil, nil
env.module:enable()
env.Invoke(env.module.init, "OnEvent", "PLAYER_ENTERING_WORLD")
assert(viewport.anchor[2] == guide and viewport.anchor[4] == -502 and viewport.anchor[5] == -69)
assert(detail.parent == viewport.child and button.parent == detail)
assert(reveal.anchor[2] == viewport and area.anchor[2] == viewport)
assert(viewport.width == 1002 and detail.scale == 1)

centerY = nil
env.Invoke(button, "OnUpdate")
assert(nativeUpdates == 0 and not player.anchor)
centerX, centerY = nil, 334
env.Invoke(button, "OnUpdate")
assert(nativeUpdates == 0)
centerX = 500
env.Invoke(button, "OnUpdate")
assert(nativeUpdates == 1 and player.anchor[2] == detail)

local function Wheel(delta)
  env.Invoke(button, "OnMouseWheel", nil, delta)
end
local function Near(a, b)
  assert(math.abs(a - b) < .001)
end

Wheel(1)
Near(detail.scale, 1.2)
Near(viewport.scrollX, -80)
Near(viewport.scrollY, 40)
assert(not ping.anchor, "zooming must not position or show a hidden pulse")
ping:Show()
env.Invoke(button, "OnUpdate")
assert(player.anchor[2] == detail and ping.anchor[2] == viewport)
assert(arrowShown == 1)
local pingLayer = ping.parent
assert(pingLayer.parent == viewport and pingLayer.alpha == 1)
Near(ping.anchor[4] * ping.scale, playerX * viewport.width * 1.2 - 80 - 7 * .4)
Near(ping.anchor[5] * ping.scale, -playerY * viewport.height * 1.2 + 40 - 9 * .4)
Near(ping.scale, .4)
local windowWheel
env.ShaguTweaks.AdjustWorldMapWindow = function(delta) windowWheel = delta; return true end
Wheel(-1)
assert(windowWheel == -1)
Near(detail.scale, 1.2)
env.ShaguTweaks.AdjustWorldMapWindow = nil

env.Invoke(button, "OnMouseDown", nil, "LeftButton")
cursorX, cursorY = cursorX - 8, cursorY + 8
env.Invoke(viewport, "OnUpdate")
Near(viewport.scrollX, -90)
Near(viewport.scrollY, 50)
Near(ping.anchor[4] * ping.scale, playerX * viewport.width * 1.2 - 90 - 7 * .4)
env.Invoke(button, "OnMouseUp", nil, "LeftButton")
assert(clicks == 0 and not viewport:GetScript("OnUpdate"))
env.Invoke(button, "OnMouseDown", nil, "LeftButton")
env.Invoke(button, "OnMouseUp", nil, "LeftButton")
env.Invoke(button, "OnMouseUp", nil, "RightButton")
assert(clicks == 2)

zone = 2
env.hooks.WorldMapFrame_Update()
assert(detail.scale == 1 and viewport.scrollX == 0 and viewport.scrollY == 0)
detail:SetScale(.7)
detail:SetPoint("TOPLEFT", detail.parent, "TOPLEFT", 15, -33)
button:SetScale(.7)
env.hooks.WorldMapFrame_Minimize()
assert(viewport.anchor[2] == map and detail.scale == .7 and button.scale == 1)
Near(viewport.anchor[4], 10.5)
Near(viewport.anchor[5], -23.1)
Near(viewport.width, 701.4)
cursorX, cursorY = 400, 240
Wheel(100)
Near(detail.scale, 2.8)
Near(viewport.scrollX, -1200)
Near(viewport.scrollY, 600)
assert(not arrowShown, "zooming must hide the native arrow as soon as it leaves the viewport")
env.Invoke(button, "OnUpdate")
assert(not arrowShown, "the native update must not leave an off-map arrow visible")
assert(pingLayer.alpha == 0 and ping:IsVisible(), "mask a pulse outside the viewport without stopping its native update")
Near(ping.scale, .4 * .7)
ping:Hide()
playerX, playerY = .78, .2
env.Invoke(button, "OnUpdate")
assert(not arrowShown, "clip the arrow at the right edge even with the pulse hidden")
playerX, playerY = .65, .2
env.Invoke(button, "OnUpdate")
assert(not arrowShown, "clip the arrow at the top edge")
env.Invoke(button, "OnMouseDown", nil, "LeftButton")
cursorX, cursorY = -4000, -4000
env.Invoke(viewport, "OnUpdate")
Near(viewport.scrollX, -viewport.width * 3)
Near(viewport.scrollY, 0)
ping:Show()
ping:SetAlpha(.4)
playerX, playerY = .9, .2
env.Invoke(button, "OnUpdate")
assert(ping.anchor[2] == viewport and pingLayer.alpha == 1 and ping.alpha == .4)
assert(arrowShown == 1, "let the native update restore the arrow after panning back into view")
Near(ping.anchor[4] * ping.scale, playerX * viewport.width * 4 - viewport.width * 3 - 7 * ping.scale)
playerX = (viewport.width * 3 + 7 * ping.scale) / (viewport.width * 4)
env.Invoke(button, "OnUpdate")
assert(pingLayer.alpha == 0, "mask the model when its bounds overlap an edge")
assert(not arrowShown, "mask the arrow when its bounds overlap an edge")
playerX, playerY = .314, .252
env.Invoke(button, "OnMouseUp", nil, "LeftButton")
detail:SetScale(1)
detail:SetPoint("TOPLEFT", guide, "TOP", -502, -69)
env.hooks.WorldMapFrame_Maximize()
assert(viewport.anchor[2] == guide and viewport.anchor[5] == -69)
assert(detail.scale == 1 and viewport.scrollX == 0 and viewport.scrollY == 0)
Near(ping.scale, .4)
playerX = .001
env.Invoke(button, "OnUpdate")
assert(arrowShown == 1, "keep native arrow behavior at normal zoom")

-- Reopening the map drops a kept zoom and lifts the arrow to the top, also
-- when it is already above the viewport.
local arrowLevel = 1
local arrow = { IsObjectType = function(_, kind) return kind == "Model" end, GetName = function() end,
  GetModel = function() return "Interface\\Minimap\\MinimapArrow.mdx" end,
  SetFrameLevel = function(_, level) arrowLevel = level end }
map.GetChildren = function() return viewport, arrow end
viewport.IsObjectType = function() return false end
playerX = .314
Wheel(5)
assert(detail.scale > 1)
env.Invoke(map, "OnShow")
assert(detail.scale == 1 and viewport.scrollX == 0 and viewport.scrollY == 0)
assert(arrowLevel == 255)
arrowLevel = viewport:GetFrameLevel() + 1
env.Invoke(map, "OnShow")
assert(arrowLevel == 255)

-- Both labels use the native footer and stay outside Magnify's scroll child.
env.WorldMapFrameTexture9 = env.CreateFrame("Frame")
env.WorldMapFrameTexture12 = env.CreateFrame("Frame")
env.WorldMapFrameMinimizedTexture2 = env.CreateFrame("Frame")
env.WorldMapFrameMinimizedTexture5 = env.CreateFrame("Frame")
local newFrame = env.CreateFrame
env.CreateFrame = function(kind, name, parent)
  local frame = newFrame(kind, name, parent)
  frame.CreateFontString = function() return newFrame("Frame") end
  return frame
end
local footerAPI = env.ShaguTweaks.API
footerAPI.regionmouseover = true
local cursorX = .25
footerAPI.IsMouseOver = function() return cursorX ~= nil end
footerAPI.GetWorldMapCursorPosition = function() return cursorX, .5 end
env.Load(root .. "mods/worldmap-coordinates.lua")
env.module:enable()
env.Invoke(env.frames[table.getn(env.frames)], "OnEvent", "PLAYER_ENTERING_WORLD")
local cursor, player = button.coords, button.player
local formats = 0
env.string = setmetatable({format = function(...)
  formats = formats + 1
  return string.format(unpack(arg))
end}, {__index = string})
env.GetPlayerMapPosition = function() return .125, .375 end
env.Invoke(cursor, "OnUpdate", nil, .1)
env.Invoke(cursor, "OnUpdate", nil, .1)
assert(formats == 2)
cursorX = nil
env.Invoke(cursor, "OnUpdate", nil, .1)
assert(string.find(cursor.text:GetText(), "N/A", 1, true))
cursorX = .25
env.Invoke(cursor, "OnUpdate", nil, .1)
assert(formats == 3 and string.find(cursor.text:GetText(), "25.0 / 50.0", 1, true))
assert(cursor.parent == map and player.parent == map and button.zoomViewport == viewport)
assert(cursor.text.anchor[2] == env.WorldMapFrameTexture9)
assert(player.text.anchor[2] == env.WorldMapFrameTexture12)
assert(cursor.text.anchor[5] == 16 and player.text.anchor[5] == 16)
env.WORLDMAP_WINDOWED = 1
env.hooks.WorldMapFrame_Minimize()
assert(cursor.text.anchor[2] == env.WorldMapFrameMinimizedTexture2)
assert(player.text.anchor[2] == env.WorldMapFrameMinimizedTexture5)
assert(cursor.text.anchor[4] == -player.text.anchor[4])
assert(cursor.text.anchor[5] == 19 and player.text.anchor[5] == 19)
print("Magnify: cursor-centered zoom, edge clamping, pan, native layouts, footer alignment and standalone conflict passed")


local function CheckPlayerZoomAndPulse(disablePulse, mode)
  local fixture = dofile(root .. "tests/fixtures/module_mock.lua")()
  local modules = {}
  function fixture.ShaguTweaks:register(module)
    modules[module.title] = module
    return module
  end
  function fixture.ShaguTweaks.hooksecurefunc(object, name, callback)
    if type(object) == "string" then return end
    local original = object[name]
    object[name] = function(self) original(self); callback(self) end
  end
  local create = fixture.CreateFrame
  local view
  fixture.CreateFrame = function(kind, name, parent)
    local frame = TrackGeometry(create(kind, name, parent))
    if kind == "ScrollFrame" then
      view = frame
      frame.GetEffectiveScale = function() return 1 end
      frame.GetLeft = function() return 0 end
      frame.GetTop = function() return 500 end
      frame.SetHorizontalScroll = function(self, x) self.scrollX = x end
      frame.SetVerticalScroll = function(self, y) self.scrollY = y end
    end
    return frame
  end
  local pane = fixture.CreateFrame("Frame", "WorldMapFrame")
  local detailFrame = fixture.CreateFrame("Frame", "WorldMapDetailFrame", pane)
  local mapButton = fixture.CreateFrame("Button", "WorldMapButton", pane)
  local pulse = fixture.CreateFrame("Model", "WorldMapPing", mapButton)
  detailFrame:SetWidth(1000)
  detailFrame:SetHeight(500)
  detailFrame:SetPoint("TOPLEFT", pane, "TOPLEFT")
  pulse:SetWidth(50)
  pulse:SetHeight(50)
  local x, y = .55, .45
  fixture.GetPlayerMapPosition = function() return x, y end
  fixture.GetCursorPosition = function() return 350, 350 end
  fixture.GetCurrentMapContinent = function() return 1 end
  fixture.GetCurrentMapZone = function() return 2 end
  fixture.GetMapInfo = function() return "Test" end
  fixture.IsAddOnLoaded = function() return false end
  fixture.ShaguTweaks.API.IsControlKeyDown = function() return false end
  fixture.ShaguTweaks.API.IsShiftKeyDown = function() return false end
  fixture.ShaguTweaks_config = { magnifyMode = mode, ["World Map Disable Yellow Pulse"] = disablePulse and 1 or 0 }
  fixture.Load(root .. "mods/worldmap-magnify.lua")
  if disablePulse then
    modules["World Map Disable Yellow Pulse"]:enable()
    assert(not pulse:IsVisible())
  end
  local magnify = modules.Magnify
  magnify:enable()
  if magnify.init then fixture.Invoke(magnify.init, "OnEvent", "PLAYER_ENTERING_WORLD") end
  pulse:Show()
  assert(pulse:IsVisible() == not disablePulse)
  if mode == "disabled" then assert(not view); return end

  local function Zoom(delta) fixture.Invoke(mapButton, "OnMouseWheel", nil, delta) end
  Zoom(5)
  Near(view.scrollX, -600)
  Near(view.scrollY, 200)
  assert((pulse:GetParent() == mapButton) == disablePulse)
  Zoom(-5)

  x, y = .97, .02
  Zoom(5)
  Near(view.scrollX, -1000)
  Near(view.scrollY, 0)
  Zoom(-5)

  x, y = 0, 0
  Zoom(5)
  Near(view.scrollX, -350)
  Near(view.scrollY, 150)
end

CheckPlayerZoomAndPulse(false, "player")
CheckPlayerZoomAndPulse(true, "player")
CheckPlayerZoomAndPulse(true, "disabled")
print("Magnify: player-centered zoom, edge clamping, cursor fallback and independent pulse suppression passed")
