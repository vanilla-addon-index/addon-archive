local root = (arg and arg[1]) or "."
local env = dofile(root .. "/tests/fixtures/module_mock.lua")()
local createFrame = env.CreateFrame
local map = "Ogrimmar"
local playerArea, realZone
local nativeClicks, zoomCalls = 0, 0
local selectedContinent, selectedZone, clickX, clickY, tooltip

env.WorldMapFrame = createFrame("Frame", "WorldMapFrame")
env.WorldMapFrame.IsShown = env.WorldMapFrame.IsVisible
env.WorldMapButton = createFrame("Button", "WorldMapButton", env.WorldMapFrame)
env.WorldMapButton.GetWidth = function() return 1000 end
env.WorldMapButton.GetHeight = function() return 660 end
env.WorldMapButton.GetFrameLevel = function() return 1 end
env.GetMapInfo = function() return map end
env.GetRealZoneText = function() return realZone end
env.GetMapContinents = function() return "Kalimdor", "Eastern Kingdoms" end
env.GetMapZones = function(continent)
  if continent == 1 then
    return "Land of Durotar", "The Barrens", "Winterspring", "Felwood",
      "Hyjal", "Azshara", "Moonwhisper Coast", "Desolace", "Ashenvale"
  end
  return "Elwynn Forest", "Westfall", "Searing Gorge", "Redridge Mountains",
    "Grim Reaches", "Wetlands", "Gilneas", "Silverpine Forest",
    "Western Plaguelands", "Scarlet Enclave", "Duskwood", "Burning Steppes", "Tirisfal Glades", "Hillsbrad Foothills"
end
env.ShaguTweaks.API.GetAreaInfo = function(id)
  if id == 14 then return "Land of Durotar" end
end
env.C_Map = {
  GetBestMapForUnit = function(unit) assert(unit == "player"); return playerArea end,
  GetMapRectOnMap = function(id)
    if id == 14 then return .2, .4, .3, .5 end
    if id == 1637 then return .29, .31, .31, .33 end
    if id == 12 then return .2, .4, .3, .5 end
    if id == 1519 then return .25, .27, .39, .41 end
  end,
}
env.SetMapZoom = function(continent, zone)
  zoomCalls = zoomCalls + 1
  selectedContinent, selectedZone = continent, zone
end
env.ProcessMapClick = function(x, y) clickX, clickY = x, y end
env.WorldMapButton_OnClick = function(button, frame)
  nativeClicks = nativeClicks + 1
  return button, frame
end
env.WorldMapTooltip = {
  SetOwner = function() end,
  SetText = function(_, text) tooltip = text end,
  Show = function() end,
  Hide = function() tooltip = nil end,
}
env.CreateFrame = function(kind, name, parent)
  local frame = createFrame(kind, name, parent)
  frame.CreateTexture = function()
    local texture = createFrame("Texture")
    texture.SetVertexColor = function(self, r, g, b, a) self.tint = { r, g, b, a } end
    return texture
  end
  frame.SetPoint = function(self, _, _, _, x, y) self.x, self.y = x, y end
  return frame
end

env.Load(root .. "/mods/worldmap-crossings.lua")
local data = env.ShaguTweaks.WorldMapZoneData
local maps, arrows = 0, 0
for id, crossings in pairs(data.crossings) do
  maps = maps + 1
  assert(data.names[id] and table.getn(crossings) > 0)
  for _, crossing in ipairs(crossings) do
    arrows = arrows + 1
    assert(data.names[crossing.destination] and crossing.destination ~= id)
    assert(crossing.x > 0 and crossing.x < 1 and crossing.y > 0 and crossing.y < 1)
  end
end
assert(maps == 50 and arrows == 115)
assert(table.getn(data.crossings[46]) == 2 and data.crossings[46][1].destination == 44)
assert(table.getn(data.crossings[51]) == 3)
assert(data.crossings[51][1].destination == 38 and data.crossings[51][3].destination == 3)
assert(table.getn(data.crossings[267]) == 4)
assert(data.crossings[267][2].destination == 36 and data.crossings[267][2].y == .113)
local modules = {}
function env.ShaguTweaks:register(module)
  modules[module.title] = module
  return module
end
function env.ShaguTweaks.hooksecurefunc(name, callback)
  local previous = env.hooks[name]
  env.hooks[name] = function()
    if previous then previous() end
    callback()
  end
end
function env.ShaguTweaks.HookScript(frame, script, callback)
  local previous = frame:GetScript(script)
  frame:SetScript(script, function()
    if previous then previous() end
    callback()
  end)
end
env.Load(root .. "/mods/worldmap-tweaks.lua")
local tweaks = modules["World Map Tweaks"]
local crossings = modules["World Map Zone Crossings"]
assert(not tweaks.enabled and not crossings.enabled and crossings.section == "World Map")
env.WorldMapFrame:Hide()
crossings:enable()
assert(table.getn(env.frames) == 2, "do not make pins with the map closed")
env.WorldMapFrame:Show()
local first, second = env.frames[3], env.frames[5]
assert(first.parent == env.WorldMapButton and first:IsVisible() and second:IsVisible())
assert(first.arrow.tint[2] > first.arrow.tint[1] and first.arrow.tint[2] > first.arrow.tint[3])
assert(math.abs(first.x - 524) < .01 and math.abs(first.y + 552.42) < .01)
env.Invoke(first, "OnEnter")
assert(tooltip == "Land of Durotar")
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(zoomCalls == 1 and selectedContinent == 1 and selectedZone == 1 and not tooltip)
env.Invoke(first, "OnClick", nil, "RightButton")
assert(nativeClicks == 1 and zoomCalls == 1 and not env.ShaguTweaks.RestoreWorldMapMode)
nativeClicks = 0
tweaks:enable()
env.WorldMapButton_OnClick("RightButton", env.WorldMapButton)
assert(zoomCalls == 2 and selectedContinent == 1 and selectedZone == 1 and nativeClicks == 0)

map = "Durotar"
env.hooks.WorldMapFrame_Update()
assert(env.frames[3] == first and env.frames[5] == second)
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 2)
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(math.abs(clickX - .5) < .001 and math.abs(clickY - .1) < .001)
env.Invoke(second, "OnClick", nil, "RightButton")
assert(nativeClicks == 1, "right-click on a pin still zooms out on an outdoor map")

map = "RagefireChasm"
env.hooks.WorldMapFrame_Update()
assert(not first:IsVisible() and not second:IsVisible())
env.WorldMapButton_OnClick("RightButton")
assert(selectedContinent == 1 and selectedZone == 1 and nativeClicks == 1)
map = "TheDeadmines"
env.WorldMapButton_OnClick("RightButton")
assert(selectedContinent == 2 and selectedZone == 2 and nativeClicks == 1)
map = "UnknownInstance"
env.WorldMapButton_OnClick("RightButton")
assert(nativeClicks == 2)
local button, owner = env.WorldMapButton_OnClick("LeftButton", env.WorldMapButton)
assert(button == "LeftButton" and owner == env.WorldMapButton and nativeClicks == 3)

map = "Elwynn"
env.hooks.WorldMapFrame_Update()
local cityPin = env.frames[7]
env.Invoke(cityPin, "OnEnter")
assert(tooltip == "Stormwind City")
env.Invoke(cityPin, "OnClick", nil, "LeftButton")
assert(math.abs(clickX - .3) < .001 and math.abs(clickY - .5) < .001)

-- RFC can open a generic world/continent view. Only the first click on
-- that opening view may use the player's location to jump to the entrance zone.
env.WorldMapFrame:Hide()
map, playerArea = "Kalimdor", 2437
env.WorldMapFrame:Show()
env.WorldMapButton_OnClick("RightButton")
assert(selectedContinent == 1 and selectedZone == 1 and nativeClicks == 3)
map = "Durotar"
env.hooks.WorldMapFrame_Update()
env.WorldMapButton_OnClick("RightButton")
map = "Kalimdor"
env.hooks.WorldMapFrame_Update()
env.WorldMapButton_OnClick("RightButton")
assert(nativeClicks == 5, "do not jump back once the user zooms out")

env.WorldMapFrame:Hide()
map, playerArea, realZone = nil, nil, "Molten Core"
env.WorldMapFrame:Show()
env.WorldMapButton_OnClick("RightButton")
assert(selectedContinent == 2 and selectedZone == 3 and nativeClicks == 5)

env.WorldMapFrame:Hide()
map, playerArea, realZone = "World", 2437, "Ragefire Chasm"
env.WorldMapFrame:Show()
map = "Elwynn"
env.hooks.WorldMapFrame_Update()
map = "World"
env.hooks.WorldMapFrame_Update()
env.WorldMapButton_OnClick("RightButton")
assert(nativeClicks == 6, "browsing to a different map cancels the opening fallback")

map = "Hyjal"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and not second:IsVisible())
assert(math.abs(first.x - 823) < .01 and math.abs(first.y + 452.76) < .01)
env.Invoke(first, "OnEnter")
assert(tooltip == "Winterspring")
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 3 and not tooltip)

map = "Winterspring"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible())
assert(math.abs(first.x - 286) < .01 and math.abs(first.y + 271.92) < .01)
assert(math.abs(second.x - 511) < .01 and math.abs(second.y + 555.06) < .01)
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 4)
env.Invoke(second, "OnEnter")
assert(tooltip == "Hyjal")
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 5 and not tooltip)

map = "Mulgore"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible() and cityPin:IsVisible())
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 2)
for _, pin in ipairs({ second, cityPin }) do
  env.Invoke(pin, "OnEnter")
  assert(tooltip == "Thunder Bluff")
  clickX, clickY = nil, nil
  env.Invoke(pin, "OnClick", nil, "LeftButton")
  assert(clickX and clickY and not tooltip)
end
map = "MoonwhisperCoast"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and not second:IsVisible())
env.Invoke(first, "OnEnter")
assert(tooltip == "Azshara")
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 6 and not tooltip)

map = "Aszhara"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible())
assert(math.abs(second.x - 409) < .01 and math.abs(second.y + 224.4) < .01)
env.Invoke(second, "OnEnter")
assert(tooltip == "Moonwhisper Coast")
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 7 and not tooltip)

map = "Wetlands"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible() and cityPin:IsVisible())
assert(math.abs(cityPin.x - 890) < .01 and math.abs(cityPin.y + 436.26) < .01)
env.Invoke(cityPin, "OnEnter")
assert(tooltip == "Grim Reaches")
env.Invoke(cityPin, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 5 and not tooltip)

map = "GrimReaches"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and not second:IsVisible())
assert(math.abs(first.x - 421) < .01 and math.abs(first.y + 196.68) < .01)
env.Invoke(first, "OnEnter")
assert(tooltip == "Wetlands")
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 6 and not tooltip)

map = "Silverpine"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible() and cityPin:IsVisible())
assert(math.abs(cityPin.x - 468) < .01 and math.abs(cityPin.y + 553.74) < .01)
env.Invoke(cityPin, "OnEnter")
assert(tooltip == "Gilneas")
env.Invoke(cityPin, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 7 and not tooltip)

map = "Gilneas"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and not second:IsVisible() and not cityPin:IsVisible())
assert(math.abs(first.x - 457) < .01 and math.abs(first.y + 136.62) < .01)
env.Invoke(first, "OnEnter")
assert(tooltip == "Silverpine Forest")
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 8 and not tooltip)

map = "EasternPlaguelands"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible() and not cityPin:IsVisible())
assert(math.abs(first.x - 151) < .01 and math.abs(first.y + 477.18) < .01)
assert(math.abs(second.x - 742) < .01 and math.abs(second.y + 533.94) < .01)
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 9)
env.Invoke(second, "OnEnter")
assert(tooltip == "Scarlet Enclave")
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 10 and not tooltip)

map = "Redridge"
env.hooks.WorldMapFrame_Update()
assert(table.getn(data.crossings[44]) == 3)
assert(math.abs(first.x - 99) < .01 and math.abs(first.y + 561) < .01)
assert(math.abs(cityPin.x - 472) < .01 and math.abs(cityPin.y + 87.78) < .01)
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 11)
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 1)
env.Invoke(cityPin, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 12)

map = "StonetalonMountains"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible() and cityPin:IsVisible())
assert(math.abs(first.x - 830) < .01 and math.abs(first.y + 607.86) < .01)
assert(math.abs(second.x - 354) < .01 and math.abs(second.y + 510.84) < .01)
assert(math.abs(cityPin.x - 748) < .01 and math.abs(cityPin.y + 331.98) < .01)
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 2)
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 8)
env.Invoke(cityPin, "OnClick", nil, "LeftButton")
assert(selectedContinent == 1 and selectedZone == 9)

map = "WesternPlaguelands"
env.hooks.WorldMapFrame_Update()
assert(table.getn(data.crossings[28]) == 3)
assert(math.abs(second.x - 225) < .01 and math.abs(second.y + 386.76) < .01)
env.Invoke(second, "OnEnter")
assert(tooltip == "Tirisfal Glades")
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 13 and not tooltip)

map = "Alterac"
env.hooks.WorldMapFrame_Update()
assert(first:IsVisible() and second:IsVisible() and not cityPin:IsVisible())
assert(math.abs(second.x - 535) < .01 and math.abs(second.y + 592.02) < .01)
env.Invoke(first, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 9)
env.Invoke(second, "OnEnter")
assert(tooltip == "Hillsbrad Foothills")
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(selectedContinent == 2 and selectedZone == 14 and not tooltip)

-- Blackrock Mountain can be absent from the native zone list. Click the
-- Blackrock map's bounds, which are separate from the arrows' visual positions.
map = "BurningSteppes"
env.hooks.WorldMapFrame_Update()
assert(math.abs(second.x - 294) < .01 and math.abs(second.y + 298.98) < .01)
env.Invoke(second, "OnEnter")
assert(tooltip == "Blackrock Mountain")
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(clickX == .290 and clickY == .272 and not tooltip)

map = "SearingGorge"
env.hooks.WorldMapFrame_Update()
env.Invoke(second, "OnEnter")
assert(tooltip == "Blackrock Mountain")
env.Invoke(second, "OnClick", nil, "LeftButton")
assert(clickX == .355 and clickY == .970 and not tooltip)
print("World Map Zone Crossings works independently and composes with World Map Tweaks")
