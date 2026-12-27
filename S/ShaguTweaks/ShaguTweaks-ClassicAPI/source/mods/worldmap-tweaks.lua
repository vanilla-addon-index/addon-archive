local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T
local API = ShaguTweaks.API
local data = ShaguTweaks.WorldMapZoneData
local BLACKROCK_MOUNTAIN = 25

local module = ShaguTweaks:register({
  title = T["World Map Tweaks"],
  description = T["Improves right-click navigation from supported city and instance maps and remembers whether the world map was minimized."],
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = false,
})

local crossings = ShaguTweaks:register({
  title = T["World Map Zone Crossings"],
  description = T["Shows clickable arrows on zone maps for crossings to neighboring areas."],
  expansions = { vanilla = true },
  category = T["Minimap & World Map"],
  section = T["World Map"],
  enabled = false,
})

local cityParents = {
  [1497] = 85, [1519] = 12, [1537] = 1, [1637] = 14, [1638] = 215, [1657] = 141,
}

-- Instance names and texture aliases. A few instances have multiple entrances.
local instanceParents = {
  ragefire = 14, ragefirechasm = 14, wailingcaverns = 17, razorfenkraul = 17, razorfendowns = 17,
  thedeadmines = 40, deadmines = 40, thestockade = 12, stockade = 12,
  gnomeregan = 1, scarletmonastery = 85, scarletmonasterygraveyard = 85,
  scarletmonasterylibrary = 85, scarletmonasteryarmory = 85, scarletmonasterycathedral = 85,
  shadowfangkeep = 130, scholomance = 28,
  stratholme = 139, zulfarrak = 440, maraudon = 405, diremaul = 357,
  diremauleast = 357, diremaulwest = 357, diremaulnorth = 357,
  blackfathomdeeps = 331, uldaman = 3, sunkentemple = 8, thesunkentemple = 8,
  thetempleofatalhakkar = 8, blackrockdepths = 51, blackrockspire = 46,
  lowerblackrockspire = 46, upperblackrockspire = 46, moltencore = 51,
  blackwinglair = 46, onyxiaslair = 15, zulgurub = 33, naxxramas = 139,
  ahnqiraj = 1377, templeofahnqiraj = 1377, thetempleofahnqiraj = 1377,
  ruinsofahnqiraj = 1377, theruinsofahnqiraj = 1377,
  thecrescentgrove = 331, crescentgrove = 331, stormwindvault = 12,
  windhorncanyon = 400, frostmanehollow = 1, hateforgequarry = 51, dragonmawretreat = 11,
  cavernsoftimeblackmorass = 440, theblackmorass = 440, blackmorass = 440,
  karazhancrypt = 41, lowerkarazhan = 41, towerofkarazhan = 41, timbermawhold = 16,
  emeraldsanctum = "Hyjal", gilneascity = "Gilneas", stormwroughtruins = "Balor",
}

-- Zone-level AreaTable IDs, used when the map opens to the default world view
-- inside an instance and the current location is reported in another locale.
local instanceAreas = {
  [717] = 12, [718] = 17, [719] = 331, [721] = 1, [722] = 17, [796] = 85,
  [1176] = 440, [1477] = 8, [1517] = 3, [1581] = 40, [1583] = 46,
  [1584] = 51, [1717] = 17, [1977] = 33, [2017] = 139, [2057] = 28,
  [2100] = 405, [2159] = 15, [236] = 130, [2437] = 14, [2557] = 357,
  [2677] = 46, [2717] = 51, [3428] = 1377, [3429] = 1377, [3456] = 139,
}
local overviewMaps = {
  [""] = true, world = true, azeroth = true, cosmic = true, worldmap = true,
  kalimdor = true, easternkingdoms = true, azerothcontinent = true,
}

local function MapKey(name)
  if type(name) ~= "string" then return "" end
  return string.gsub(string.lower(name), "[^%w]", "")
end

local function AreaName(id)
  return API.GetAreaInfo(id) or data.names[id]
end

local function InstanceParent(key)
  return instanceParents[key] or instanceParents[(string.gsub(key, "%d+$", ""))]
end

local function RotateArrow(texture, degrees)
  local angle = degrees * math.pi / 180
  local c, s = math.cos(angle) / 2, math.sin(angle) / 2
  texture:SetTexCoord(.5 - c - s, .5 + s - c, .5 - c + s, .5 + s + c,
    .5 + c - s, .5 - s - c, .5 + c + s, .5 - s + c)
end

local function RememberMapMode()
  if not _G.WorldMapFrame_Minimize or not _G.WorldMapFrame_Maximize
    or Cartographer or METAMAP_TITLE or (pfUI and pfUI.map) then return end

  local ready
  local function SaveMapMode()
    if ready then ShaguTweaks_config.WorldMapMinimized = WORLDMAP_WINDOWED == 1 end
  end

  local function RestoreMapMode()
    if ready then return end
    local saved = ShaguTweaks_config.WorldMapMinimized
    local minimized = WORLDMAP_WINDOWED == 1
    local switchMode
    if saved == true and not minimized then
      switchMode = _G.WorldMapFrame_Minimize
    elseif (saved == false and minimized) or (not minimized and ShaguTweaks.TurtleWorldMapStartup) then
      switchMode = _G.WorldMapFrame_Maximize
    end
    if switchMode then
      local shown = WorldMapFrame:IsShown() and true or false
      switchMode()
      -- Restore visibility through the active map toggle so the native panel
      -- manager stays in sync when World Map Window is off.
      if shown ~= (WorldMapFrame:IsShown() and true or false) then _G.ToggleWorldMap() end
    end
    ready = true
  end

  ShaguTweaks.hooksecurefunc("WorldMapFrame_Minimize", SaveMapMode)
  ShaguTweaks.hooksecurefunc("WorldMapFrame_Maximize", SaveMapMode)
  ShaguTweaks.RestoreWorldMapMode = RestoreMapMode

  local init = CreateFrame("Frame")
  init:RegisterEvent("PLAYER_ENTERING_WORLD")
  init:SetScript("OnEvent", function()
    init:UnregisterAllEvents()
    -- Turtle already has a deferred map startup. On other clients wait until
    -- the map modules have installed their layout callbacks.
    if ShaguTweaks.TurtleWorldMapStartup then return end
    if _G.C_Timer and _G.C_Timer.After then _G.C_Timer.After(0, RestoreMapMode) else RestoreMapMode() end
  end)
end

local zones, mapAreaIDs

local function MapArea(file, key)
  local maps = _G.C_Map
  local id = data.byFile[key]
  if id or overviewMaps[key] or not maps or not maps.GetMapAreaIDs then return id end
  if not mapAreaIDs then mapAreaIDs = maps.GetMapAreaIDs() or {} end
  return mapAreaIDs[file]
end

local function ResolveOutdoorZone(id)
  if not zones then
    zones = {}
    local continents = { GetMapContinents() }
    for continent in ipairs(continents) do
      local names = { GetMapZones(continent) }
      for index, name in ipairs(names) do zones[name] = { continent, index } end
    end
  end
  if type(id) == "string" then return zones[id] end
  return zones[AreaName(id)] or zones[data.names[id]]
end

local function OpenOutdoorZone(id)
  local zone = ResolveOutdoorZone(id)
  if not zone then return false end
  if CloseDropDownMenus then CloseDropDownMenus() end
  SetMapZoom(zone[1], zone[2])
  return true
end

module.enable = function(self)
  if self.installed or not WorldMapFrame or not WorldMapButton or not _G.WorldMapButton_OnClick then return end
  self.installed = true
  RememberMapMode()
  local openingOverview
  local maps = _G.C_Map

  local nativeClick = _G.WorldMapButton_OnClick
  _G.WorldMapButton_OnClick = function(mouseButton, button)
    local opening = openingOverview
    openingOverview = nil
    if mouseButton == "RightButton" then
      -- A note shortcut takes priority regardless of module startup order.
      if ShaguTweaks.TryOpenWorldMapNote and ShaguTweaks.TryOpenWorldMapNote() then return end
      local file = GetMapInfo()
      local key = MapKey(file)
      local id = MapArea(file, key)
      local parent = cityParents[id] or instanceAreas[id] or InstanceParent(key)
      -- Some instances open a continent/world placeholder. Only use the
      -- player's location on that opening view, so later zoom-outs stay native.
      if not parent and opening == key then
        if maps and maps.GetBestMapForUnit then
          parent = instanceAreas[maps.GetBestMapForUnit("player")]
        end
        if not parent and GetRealZoneText then
          parent = InstanceParent(MapKey(GetRealZoneText()))
        end
      end
      if parent and OpenOutdoorZone(parent) then return end
    end
    return nativeClick(mouseButton, button)
  end

  local function TrackMapChanges()
    if openingOverview and WorldMapFrame:IsShown() and openingOverview ~= MapKey(GetMapInfo()) then
      openingOverview = nil
    end
  end

  local function OnMapShow()
    local key = MapKey(GetMapInfo())
    openingOverview = overviewMaps[key] and key
  end

  ShaguTweaks.hooksecurefunc("WorldMapFrame_Update", TrackMapChanges)
  ShaguTweaks.HookScript(WorldMapFrame, "OnShow", OnMapShow)
  if WorldMapFrame:IsShown() then OnMapShow() end
end

crossings.enable = function(self)
  if self.installed or not WorldMapFrame or not WorldMapButton or not _G.WorldMapButton_OnClick then return end
  self.installed = true
  local pins, currentMap, currentWidth, currentHeight = {}

  local function OpenSubzone(crossing, source)
    local maps = _G.C_Map
    if not ProcessMapClick then return end
    -- For maps missing from the native zone list, hit-test the destination
    -- from the displayed zone. The Blackrock entrances and map bounds differ.
    local angle = crossing.angle * math.pi / 180
    local x = crossing.mapX or crossing.x + .035 * math.sin(angle)
    local y = crossing.mapY or crossing.y - .035 * math.cos(angle)
    if crossing.destination == 1637 then x, y = .48, .078 end
    if source and maps and maps.GetMapRectOnMap then
      local x1, x2, y1, y2 = maps.GetMapRectOnMap(source)
      local cx1, cx2, cy1, cy2 = maps.GetMapRectOnMap(crossing.destination)
      if x1 and x2 and y1 and y2 and cx1 and cx2 and cy1 and cy2 and x2 > x1 and y2 > y1 then
        local mx, my = ((cx1 + cx2) / 2 - x1) / (x2 - x1), ((cy1 + cy2) / 2 - y1) / (y2 - y1)
        if mx > 0 and mx < 1 and my > 0 and my < 1 then x, y = mx, my end
      end
    end
    if CloseDropDownMenus then CloseDropDownMenus() end
    ProcessMapClick(x, y)
  end

  local function CreatePin()
    local pin = CreateFrame("Button", nil, WorldMapButton)
    pin:SetWidth(28); pin:SetHeight(28)
    pin:SetFrameLevel(WorldMapButton:GetFrameLevel() + 3)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin.arrow = pin:CreateTexture(nil, "ARTWORK")
    pin.arrow:SetAllPoints(pin)
    pin.arrow:SetTexture("Interface\\AddOns\\ShaguTweaks\\img\\WorldMapZoneArrow.tga")
    pin.arrow:SetVertexColor(.36, 1, .75, 1)
    pin:SetScript("OnEnter", function()
      local tip = WorldMapTooltip or GameTooltip
      tip:SetOwner(this, "ANCHOR_RIGHT")
      tip:SetText(AreaName(this.crossing.destination))
      tip:Show()
    end)
    pin:SetScript("OnLeave", function()
      local tip = WorldMapTooltip or GameTooltip
      tip:Hide()
    end)
    pin:SetScript("OnClick", function()
      local crossing = this.crossing
      local tip = WorldMapTooltip or GameTooltip
      tip:Hide()
      if arg1 == "RightButton" then
        _G.WorldMapButton_OnClick("RightButton", WorldMapButton)
      else
        local destination = crossing.destination
        if cityParents[destination] then
          OpenSubzone(crossing, this.area)
        elseif not OpenOutdoorZone(destination) and destination == BLACKROCK_MOUNTAIN then
          OpenSubzone(crossing, this.area)
        end
      end
    end)
    return pin
  end

  local function RefreshPins()
    if not WorldMapFrame:IsShown() then return end
    local file = GetMapInfo()
    local key = MapKey(file)
    local width, height = WorldMapButton:GetWidth(), WorldMapButton:GetHeight()
    if key == currentMap and width == currentWidth and height == currentHeight then return end
    currentMap, currentWidth, currentHeight = key, width, height
    local area = MapArea(file, key)
    local entries = data.crossings[area]
    local count = entries and table.getn(entries) or 0
    for index = 1, count do
      local crossing = entries[index]
      local pin = pins[index] or CreatePin()
      pins[index] = pin
      pin.crossing = crossing
      pin.area = area
      pin:ClearAllPoints()
      pin:SetPoint("CENTER", WorldMapButton, "TOPLEFT", width * crossing.x, -height * crossing.y)
      RotateArrow(pin.arrow, crossing.angle)
      pin:Show()
    end
    for index = count + 1, table.getn(pins) do pins[index]:Hide() end
  end

  ShaguTweaks.hooksecurefunc("WorldMapFrame_Update", RefreshPins)
  ShaguTweaks.HookScript(WorldMapFrame, "OnShow", RefreshPins)
  RefreshPins()
end
