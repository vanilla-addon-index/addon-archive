local root = (arg and arg[1]) or "."
local env = dofile(root .. "/tests/fixtures/module_mock.lua")()

local map = env.CreateFrame("Frame", "WorldMapFrame")
local hint = env.CreateFrame("Button", "WorldMapMagnifyingGlassButton", map)
local zoom = env.CreateFrame("Button", "WorldMapZoomOutButton", map)
local quests = env.CreateFrame("Frame", "pfQuestMapDropdown", map)
local levels = env.CreateFrame("Frame", "pfQuestMapLevelDropdown", map)
local area = env.CreateFrame("Frame", "WorldMapFrameAreaFrame", map)
local label = env.CreateFrame("FontString", "WorldMapFrameAreaLabel", area)
local title = env.CreateFrame("FontString", "WorldMapFrameTitle", map)
local texture = env.CreateFrame("Texture", "WorldMapFrameTexture1", map)
local continent = env.CreateFrame("Frame", "WorldMapContinentDropDown", map)
local reveal = env.CreateFrame("CheckButton", "shagutweaks_mapreveal_onmap", map)

local function MockAnchor(region, relative, x, y)
  region.x, region.y = x, y
  region.GetPoint = function(self) return "TOP", relative, "TOP", self.x, self.y end
  region.SetPoint = function(self, point, anchor, relativePoint, offsetX, offsetY)
    assert(point == "TOP" and anchor == relative and relativePoint == "TOP" and offsetX == x)
    self.y = offsetY
  end
end
MockAnchor(label, area, 20, -20)
MockAnchor(title, map, 0, 17)
MockAnchor(texture, map, 0, 384)
MockAnchor(continent, map, 0, -35)
MockAnchor(reveal, map, 0, 19)
texture.height = 256
texture.GetHeight = function(self) return self.height end
texture.SetHeight = function(self, height) self.height = height end

env.Load(root .. "/mods/worldmap-clean.lua")
assert(env.module.title == "World Map Clean" and not env.module.enabled)
assert(env.module.requires[1] == "World Map Window")
env.module:enable()
assert(hint:IsVisible() and label.y == -20 and texture.height == 256)

env.ShaguTweaks.WorldMapWindowActive = true
env.WORLDMAP_WINDOWED = 0
env.ShaguTweaks.UpdateWorldMapCleanLayout()
assert(not hint:IsVisible() and zoom:IsVisible())
assert(label.y == -4 and title.y == 17 and continent.y == -35 and reveal.y == 19)
assert(texture.y == 384 and texture.height == 256)
assert(quests:IsVisible() and levels:IsVisible())
hint:Show()
assert(not hint:IsVisible(), "native map resize can show the hint again")

map:Hide()
map:Show()
assert(quests:IsVisible() and levels:IsVisible())
assert(zoom:IsVisible() and label.y == -4 and texture.height == 256)

env.WORLDMAP_WINDOWED = 1
env.hooks.WorldMapFrame_Minimize()
assert(label.y == -20 and title.y == 17 and continent.y == -35 and reveal.y == 19)
assert(texture.y == 384 and texture.height == 256)
env.WORLDMAP_WINDOWED = 0
env.hooks.WorldMapFrame_Maximize()
assert(label.y == -4 and title.y == 17 and texture.height == 256)

env.ShaguTweaks.WorldMapWindowActive = nil
env.ShaguTweaks.UpdateWorldMapCleanLayout()
hint:Show()
assert(hint:IsVisible() and label.y == -20 and texture.height == 256)
print("World Map Clean controls and area label passed")
