local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local locale = "enUS"
env.GetLocale = function() return locale end
env.Load(root .. "mods/worldmap-level-range-data.lua")

for _, language in ipairs({ "enUS", "esES", "ptBR", "deDE", "frFR", "zhCN" }) do
  locale = language
  local L, ranges, fishing, instances, raids, aliases = env.ShaguTweaks.LoadLevelRangeData()
  assert(ranges[L.MOONWHISPERCOAST][1] == 50 and ranges[L.MOONWHISPERCOAST][2] == 56)
  assert(raids[L.MOONWHISPERCOAST][1] == L.TIMBERMAWHOLD)
  assert(instances[L.THOUSANDNEEDLES][1] == L.WINDHORNCANYONDUNGEON)
  assert(fishing[L.DUROTAR] == 25 and aliases[L.ORGRIMMAR] == L.DUROTAR)
  assert((aliases["Durotar"] or "Durotar") == L.DUROTAR)
  for _, activities in ipairs({ instances, raids }) do
    for _, list in pairs(activities) do
      assert(math.mod(table.getn(list), 2) == 0)
      for i = 1, table.getn(list) do assert(type(list[i]) == "string") end
    end
  end
end

locale = "enUS"
local standalone
env.IsAddOnLoaded = function(name) return name == standalone end
env.UnitFactionGroup = function() return "Horde" end
env.ShaguTweaks_config = {}
env.SlashCmdList, env.UISpecialFrames = {}, {}
env.getglobal = function(name) return env[name] end
env.UIParent = env.CreateFrame("Frame", "UIParent")
env.WorldMapFrame = env.CreateFrame("Frame", "WorldMapFrame")
env.WorldMapButton = env.CreateFrame("Button", "WorldMapButton")
local continent, zone, cursorX = 1, 0, 120
env.GetCursorPosition = function() return cursorX, 100 end
env.GetCurrentMapContinent = function() return continent end
env.GetCurrentMapZone = function() return zone end
local hit, hitX, hitY, hits = "Orgrimmar", nil, nil, 0
env.UpdateMapHighlight = function(x, y)
  hitX, hitY, hits = x, y, hits + 1
  return hit
end
local function SetBounds(frame)
  frame.GetLeft = function() return 100 end
  frame.GetTop = function() return 450 end
  frame.GetWidth = function() return 800 end
  frame.GetHeight = function() return 400 end
  frame.GetEffectiveScale = function(self) return self.scale or .8 end
end
SetBounds(env.WorldMapButton)
env.ShaguTweaks.UIBorder = { r = .7, g = .5, b = .3 }
local create = env.CreateFrame
env.CreateFrame = function(kind, name, parent, template)
  local frame = create(kind, name, parent)
  frame.IsShown = frame.IsVisible
  frame.SetBackdropBorderColor = function(self, r, g, b) self.border = { r, g, b } end
  frame.SetPoint = function(self, point, anchor) self.point, self.anchor = point, anchor end
  frame.SetOwner = function(self) self.lines = {} end
  frame.AddLine = function(self, text) table.insert(self.lines, text) end
  frame.AddDoubleLine = function(self, text, range) table.insert(self.lines, text .. range) end
  frame.CreateFontString = function() return create("Frame") end
  frame.SetChecked = function(self, checked) self.checked = checked end
  frame.Enable = function(self) self.enabled = true end
  frame.Disable = function(self) self.enabled = false end
  if template == "OptionsCheckButtonTemplate" then create("Frame", name .. "Text", frame) end
  return frame
end

env.Load(root .. "mods/worldmap-level-range.lua")
assert(env.module.title == "Level Range" and env.module.category == "Minimap & World Map")
for _, addon in ipairs({ "LevelRange-Octo", "LevelRange", "LevelRange-Turtle" }) do
  standalone = addon
  assert(env.module.unavailable())
  env.module:enable()
  assert(not env.ShaguTweaksLevelRangeTooltip and not env.SlashCmdList.SHAGUTWEAKSLEVELRANGE)
end

standalone = nil
env.module:enable()
local map, button, tooltip = env.WorldMapFrame, env.WorldMapButton, env.ShaguTweaksLevelRangeTooltip
local command = env.SlashCmdList.SHAGUTWEAKSLEVELRANGE
local driver = env.frames[table.getn(env.frames)]
local function update() env.Invoke(driver, "OnUpdate", nil, .1) end
map.areaName = "Stale native highlight"
-- Native fullscreen hides UIParent when World Map Window is disabled.
env.UIParent:Hide()
assert(not env.ShaguTweaks.WorldMapWindowActive and tooltip.parent == map and not map.parent)
update()
assert(tooltip:IsShown() and tooltip.point == "BOTTOMLEFT" and tooltip.anchor == button)
assert(tooltip.text == "Durotar" and tooltip.lines[1] == "Levels 1 - 10")
assert(tooltip.lines[2] == "Fishing Level 25" and tooltip.lines[3] == "Friendly")
assert(string.find(tooltip.lines[6], "Ragefire Chasm") and tooltip.border[2] == .5)
assert(math.abs(hitX - .0625) < .0001 and math.abs(hitY - .8125) < .0001)
env.WORLDMAP_WINDOWED = 1
env.hooks.WorldMapFrame_Minimize()
assert(not tooltip:IsShown())
button.scale = .56
button.zoomViewport = env.CreateFrame("Frame")
SetBounds(button.zoomViewport)
button.zoomViewport.scale = .56
env.FlightMapFrame = true
hit = "Moonwhisper Coast"
update()
assert(tooltip:IsShown() and tooltip.point == "BOTTOMRIGHT" and tooltip.anchor == button.zoomViewport)
assert(string.find(tooltip.lines[5], "Timbermaw Hold"))
assert(math.abs(hitX - (120 / .56 - 100) / 800) < .0001)
local continentHits = hits
zone = 1
update()
assert(not tooltip:IsShown() and hits == continentHits)
continent, zone = 0, 0
update()
assert(not tooltip:IsShown() and hits == continentHits)
continent = 1
update()
assert(tooltip:IsShown())
cursorX = 40
update()
assert(not tooltip:IsShown())

command("")
local panel = env.ShaguTweaksLevelRangeOptions
assert(panel:IsShown() and panel.border[1] == .7)
assert(env.ShaguTweaksLevelRangeOption3.checked)
command("raids")
assert(env.ShaguTweaks_config.LevelRangeOptions.raids == false and not env.ShaguTweaksLevelRangeOption3.checked)
command("toggle")
assert(not env.ShaguTweaksLevelRangeOption2.enabled)
command("")
assert(not panel:IsShown())
print("Level Range locales, standalone guard, map tooltip, options and recolor passed")
