local root = (arg and arg[1]) or "."
local fixture = dofile(root .. "/tests/fixtures/module_mock.lua")

local function Client(existingFarm, savedMap)
  local env = fixture()
  local create = env.CreateFrame
  local function FarmFrame(kind, name, parent)
    local frame = create(kind, name, parent)
    frame.IsShown = frame.IsVisible
    frame.Hide = function(self)
      local wasShown = self.visible
      self.visible = false
      if wasShown and self.scripts.OnHide then env.Invoke(self, "OnHide") end
    end
    frame.SetWidth = function(self, value) self.width = value end
    frame.SetHeight = function(self, value) self.height = value end
    frame.GetWidth = function(self) return self.width end
    frame.GetHeight = function(self) return self.height end
    frame.GetAlpha = function(self) return self.alpha end
    frame.scale, frame.strata, frame.level = 1, "MEDIUM", 2
    frame.GetScale = function(self) return self.scale end
    frame.GetEffectiveScale = function(self)
      return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1)
    end
    frame.EnableMouseWheel = function(self, enabled) self.wheelEnabled = enabled end
    frame.IsMouseWheelEnabled = function(self) return self.wheelEnabled end
    frame.RegisterForDrag = function(self, button) self.dragButton = button end
    frame.SetScale = function(self, value) self.scale = value end
    frame.GetFrameStrata = function(self) return self.strata end
    frame.SetFrameStrata = function(self, value) self.strata = value end
    frame.GetFrameLevel = function(self) return self.level end
    frame.SetFrameLevel = function(self, value) self.level = value end
    frame.GetParent = function(self) return self.parent end
    frame.SetParent = function(self, owner) self.parent = owner end
    frame.IsObjectType = function(_, objectType) return kind == objectType end
    frame.GetChildren = function(self)
      local children = {}
      for _, child in ipairs(env.frames) do
        if child.parent == self then table.insert(children, child) end
      end
      return unpack(children)
    end
    frame.points = {}
    frame.SetPoint = function(self, ...) table.insert(self.points, arg) end
    frame.GetPoint = function(self, i) return unpack(self.points[i], 1, 5) end
    frame.GetNumPoints = function(self) return table.getn(self.points) end
    frame.ClearAllPoints = function(self) self.points = {} end
    if kind == "Minimap" then
      frame.zoom = 2
      frame.GetZoom = function(self) return self.zoom end
      frame.GetZoomLevels = function() return 6 end
      frame.SetMaskTexture = function(self, mask) self.mask = mask end
      frame.SetZoom = function(self, zoom)
        assert(zoom >= 0 and zoom < 6)
        self.zoom = zoom
      end
    end
    return frame
  end
  env.UIParent = FarmFrame("Frame", "UIParent")
  env.MinimapCluster = FarmFrame("Frame", "MinimapCluster", env.UIParent)
  env.Minimap = FarmFrame("Minimap", "Minimap", env.MinimapCluster)
  env.Minimap:SetWidth(144)
  env.Minimap:SetHeight(144)
  env.Minimap:SetScale(1.1)
  env.Minimap.GetCenter = function() return 400, 300 end
  env.Minimap:SetPoint("CENTER", env.MinimapCluster, "TOP", 9, -98)
  env.Minimap:SetPoint("TOP", env.MinimapCluster, "TOP", 9, -26)
  local arrow = FarmFrame("Model", "PlayerArrow", env.Minimap)
  arrow.GetModel = function() return "Interface\\Minimap\\MinimapArrow.mdx" end
  arrow:SetAlpha(.9)
  arrow:SetFrameLevel(8)
  arrow:SetPoint("CENTER", env.Minimap, "CENTER", 0, 0)
  local other = FarmFrame("Model", "OtherMarker", env.Minimap)
  other.GetModel = function() return "Interface\\Minimap\\QuestArrow.mdx" end
  env.ShaguTweaksAddonPanelButton = FarmFrame("Button", "ShaguTweaksAddonPanelButton", env.Minimap)
  env.ShaguTweaksAddonPanelButton:SetPoint("BOTTOMLEFT", env.Minimap, "BOTTOMLEFT", 4, 4)
  env.MinimapClock = FarmFrame("Frame", "MinimapClock", env.Minimap)
  env.ShaguTweaksMinimapFPS = FarmFrame("Frame", "ShaguTweaksMinimapFPS", env.Minimap)
  env.ShaguTweaksMinimapLatency = FarmFrame("Frame", "ShaguTweaksMinimapLatency", env.Minimap)
  env.MinimapTimer = FarmFrame("Button", "MinimapTimer", env.Minimap)
  env.MinimapTimer:Hide()
  env.MinimapZoomIn = FarmFrame("Button", "MinimapZoomIn", env.Minimap)
  env.MinimapZoomIn:Hide()
  env.UIParent.GetCenter = function() return 400, 300 end
  env.CreateFrame = function(kind, name, parent)
    assert(kind ~= "Minimap", "reuse the original minimap renderer")
    return FarmFrame(kind, name, parent)
  end
  env.SlashCmdList, env.UISpecialFrames, env.ShaguTweaks_config = {}, {}, {}
  env.ShaguTweaks_config.FarmModeMap = savedMap
  env.SLASH_OTHER1 = existingFarm
  env.ShaguTweaks.API.IsControlKeyDown = function() return env.ctrl end
  env.ShaguTweaks.API.IsShiftKeyDown = function() return env.shift end
  env.Load(root .. "/mods/minimap-farm.lua")
  assert(env.module.enabled == false)
  env.module:enable()
  return env
end

local env = Client()
assert(env.SLASH_SHAGUTWEAKSFARM1 == "/farm")
assert(env.SLASH_SHAGUTWEAKSFARM2 == "/farmmod" and not env.SLASH_SHAGUTWEAKSFARM3)
local toggle = env.SlashCmdList.SHAGUTWEAKSFARM
local map = env.Minimap
local nativeWheel = function() end
local nativeHover = function() end
map:SetScript("OnMouseWheel", nativeWheel)
map:SetScript("OnEnter", nativeHover)
assert(not env.ShaguTweaksFarmMap, "defer frame creation until first use")
toggle()
local frame = env.ShaguTweaksFarmMap
local lock
for _, candidate in ipairs(env.frames) do
  if candidate:GetParent() == frame and candidate ~= map then
    assert(not candidate:GetScript("OnMouseWheel"), "native minimap owns wheel input")
  end
  if candidate:GetParent() == frame and candidate:GetText() == "Lock" then lock = candidate end
end
assert(map:IsMouseWheelEnabled() and map:GetScript("OnMouseWheel") ~= nativeWheel)
assert(map:GetScript("OnEnter") == nativeHover and map.dragButton == "LeftButton")
assert(lock)
assert(frame:IsVisible() and frame.width == 300 and map.alpha == 1)
assert(string.find(map.mask, "round-08.tga", 1, true))
assert(map:GetZoom() == 2 and map:IsShown() and not env.MinimapCluster:IsVisible())
assert(map:GetParent() == frame and map.width == 292 and map.scale == 1)
local arrow = env.PlayerArrow
assert(arrow:GetParent() == frame and arrow:GetAlpha() == 1)
assert(arrow:GetFrameLevel() > map:GetFrameLevel())
local _, arrowAnchor = arrow:GetPoint(1)
assert(arrowAnchor == map and env.OtherMarker:GetParent() == map)
local launcher = env.ShaguTweaksAddonPanelButton
local panelAnchor = launcher:GetParent()
assert(launcher:IsShown() and panelAnchor:GetParent() == env.UIParent and panelAnchor ~= frame)
assert(panelAnchor:GetWidth() == 144 and panelAnchor:GetEffectiveScale() == 1.1)
local _, anchorParent, _, anchorX, anchorY = panelAnchor:GetPoint(1)
assert(anchorParent == env.UIParent and anchorX == 400 and anchorY == 300)
local corner, attachedTo, relativeCorner, left, bottom = launcher:GetPoint(1)
assert(corner == "BOTTOMLEFT" and attachedTo == panelAnchor and relativeCorner == corner and left == 4 and bottom == 4)
assert(not env.MinimapZoomIn:IsShown())
assert(not env.MinimapClock:IsShown() and not env.MinimapTimer:IsShown())
assert(not env.ShaguTweaksMinimapFPS:IsShown() and not env.ShaguTweaksMinimapLatency:IsShown())
assert(env.UISpecialFrames[1] == frame:GetName())
local moves = 0
frame.StartMoving = function() moves = moves + 1 end
env.Invoke(lock, "OnClick")
assert(lock:GetText() == "Unlock" and env.ShaguTweaks_config.FarmModeMap.locked)
env.Invoke(map, "OnDragStart", nil, "LeftButton")
assert(moves == 0)
env.Invoke(map, "OnMouseWheel", nil, 1)
assert(map:GetZoom() == 3)
env.ctrl = true
env.Invoke(map, "OnMouseWheel", nil, 1)
assert(frame.width == 310 and frame.height == 310 and map.width == 302 and map:GetZoom() == 3)
env.ctrl, env.shift = nil, true
env.Invoke(map, "OnMouseWheel", nil, -1)
assert(map.alpha == 1 and string.find(map.mask, "round-07.tga", 1, true))
assert(arrow:GetParent() == frame and arrow:GetAlpha() == 1)
for index = 1, 3 do env.Invoke(map, "OnMouseWheel", nil, 1) end
assert(map.alpha == 1 and map.mask == "Textures\\MinimapMask")
for index = 1, 3 do env.Invoke(map, "OnMouseWheel", nil, -1) end
frame.GetCenter = function() return 500, 330 end
env.Invoke(lock, "OnClick")
assert(lock:GetText() == "Lock" and not env.ShaguTweaks_config.FarmModeMap.locked)
env.Invoke(map, "OnDragStart", nil, "LeftButton")
assert(moves == 1)
launcher:ClearAllPoints()
launcher:SetPoint("CENTER", panelAnchor, "CENTER", 10, -12)
frame:Hide()
local saved = env.ShaguTweaks_config.FarmModeMap
assert(saved.x == 100 and saved.y == 30 and saved.size == 310 and math.abs(saved.opacity - .7) < .001)
assert(env.Minimap:IsVisible() and env.MinimapCluster:IsVisible() and env.Minimap:GetZoom() == 2)
assert(map.mask == "Textures\\MinimapMask")
assert(not map:IsMouseWheelEnabled() and map:GetScript("OnMouseWheel") == nativeWheel)
assert(map:GetScript("OnEnter") == nativeHover and not map.dragButton)
assert(map:GetParent() == env.MinimapCluster and map.width == 144 and map.height == 144)
assert(map.scale == 1.1 and map.alpha == 1 and map:GetNumPoints() == 2)
assert(arrow:GetParent() == map and arrow:GetAlpha() == .9 and arrow:GetFrameLevel() == 8)
local point, anchor, relative, x, y = map:GetPoint(2)
assert(point == "TOP" and anchor == env.MinimapCluster and relative == "TOP" and x == 9 and y == -26)
assert(launcher:IsShown() and launcher:GetParent() == map and not env.MinimapZoomIn:IsShown())
local attachment, parent, relativeAttachment, offX, offY = launcher:GetPoint(1)
assert(attachment == "CENTER" and parent == map and relativeAttachment == attachment and offX == 10 and offY == -12)
assert(env.MinimapClock:IsShown() and not env.MinimapTimer:IsShown())
assert(env.ShaguTweaksMinimapFPS:IsShown() and env.ShaguTweaksMinimapLatency:IsShown())

env.MinimapCluster:Hide()
launcher:Hide()
toggle()
assert(not launcher:IsShown())
toggle()
assert(env.Minimap:IsVisible() and not env.MinimapCluster:IsVisible() and not launcher:IsShown())
local reloaded = Client(nil, { locked = true })
reloaded.ShaguTweaks_config["Minimap Square"] = 1
reloaded.SlashCmdList.SHAGUTWEAKSFARM()
assert(reloaded.Minimap.alpha == 1 and string.find(reloaded.Minimap.mask, "square-08.tga", 1, true))
local restoredLock
for _, candidate in ipairs(reloaded.frames) do
  if candidate:GetParent() == reloaded.ShaguTweaksFarmMap and candidate:GetText() == "Unlock" then restoredLock = candidate end
end
assert(restoredLock, "show the saved lock state on reload")
reloaded.SlashCmdList.SHAGUTWEAKSFARM()
assert(reloaded.Minimap.mask == "Interface\\BUTTONS\\WHITE8X8")
local custom = Client()
custom.Minimap.mask = "Interface\\AddOns\\CustomMap\\mask"
custom.Minimap.GetMaskTexture = function(self) return self.mask end
custom.Minimap:SetAlpha(.9)
custom.SlashCmdList.SHAGUTWEAKSFARM()
assert(custom.Minimap.alpha == 1)
custom.SlashCmdList.SHAGUTWEAKSFARM()
assert(custom.Minimap.mask == "Interface\\AddOns\\CustomMap\\mask" and custom.Minimap.alpha == .9)
local conflict = Client("/farm")
assert(conflict.SLASH_OTHER1 == "/farm")
assert(conflict.SLASH_SHAGUTWEAKSFARM1 == "/farmmod" and not conflict.SLASH_SHAGUTWEAKSFARM2)

for _, shape in ipairs({ "round", "square" }) do
  local side = shape == "round" and 128 or 8
  for step = 1, 9 do
    local file = assert(io.open(string.format("%s/img/farm-minimap/%s-%02d.tga", root, shape, step), "rb"))
    local data = file:read("*a")
    file:close()
    assert(string.len(data) == 18 + side * side * 4)
    assert(string.byte(data, 3) == 2 and string.byte(data, 17) == 32 and string.byte(data, 18) == 40)
    local alpha = math.floor((step * 255 + 5) / 10)
    local center = side / 2
    assert(string.byte(data, 22 + (center * side + center) * 4) == alpha)
    assert(string.byte(data, 22) == (shape == "round" and 0 or alpha))
  end
end
print("minimap farm mode tests passed")
