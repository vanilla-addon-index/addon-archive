local root = (arg[1] or ".") .. "/"
local env = dofile(root .. "tests/fixtures/module_mock.lua")()
local messages, loaded = {}, {}
local handler
env.DEFAULT_CHAT_FRAME.AddMessage = function(_, text) table.insert(messages, text) end
env.seterrorhandler = function(callback) error("must preserve the active global error handler") end
env.geterrorhandler = function() return handler end
env.SlashCmdList = {}
env.GetLocale = function() return "enUS" end
env.ShaguTweaks_locale = { enUS = {} }
env.ShaguTweaks_translation = { enUS = {} }
env.Load(root .. "main.lua")
local addon = env.ShaguTweaks
addon.API = { IsSupportedRuntime = function() return true end }
addon.GetExpansion = function() return "vanilla" end
addon.EnableCastBarMover = function() loaded.mover = true end
addon.libnameplate = { EnableIfNeeded = function() loaded.nameplate = true end }
local broken = addon:register({
  title = "Broken Module", enabled = true, expansions = { vanilla = true },
  enable = function() error("mock startup error") end,
})
local working = addon:register({
  title = "Working Module", enabled = true, expansions = { vanilla = true },
  enable = function(self) loaded.working = self end,
})
env.SUPERWOW_VERSION = "2.2"
env.GetPlayerBuffID = function() end
env.CombatLogAdd = function() end
env.SpellInfo = function() end
env.UnitName = function() return "Player" end
env.Load(root .. "mods/superwow.lua")
local superwow = addon.mods.SuperWoW
-- Fix the order for this fixture to ensure the healthy module runs after the failure.
env.pairs = function(value)
  if value ~= addon.mods then return pairs(value) end
  return function(_, key)
    if key == nil then return broken.title, broken end
    if key == broken.title then return working.title, working end
    if key == working.title then return superwow.title, superwow end
  end
end
env.ShaguTweaks_config = {
  ["Hide Combat Tooltip"] = 1, ["Hold Shift to Unlock Action Bars"] = 0, Magnify = 1,
  ["WorldMap Class Colors"] = 1, ["WorldMap Coordinates"] = 0,
  ["WorldMap Tweaks"] = 0, ["WorldMap Transports"] = 1,
  ["WorldMap Window"] = 1, ["World Map Window"] = 0,
  ["Reveal World Map"] = 1,
  ["Enlarged Minimap"] = 1, ["Minimap Enlarged"] = 0,
  ["MiniMap Clock"] = 1, ["MiniMap Framerate & Latency"] = 0,
  ["MiniMap Square"] = 1, ["MiniMap Tweaks"] = 0,
  ["Moveable Loot Frames"] = 1,
  ["Reduced Actionbar Size"] = 1, ["Show Micro Menu"] = 1,
  ["Golden UI"] = 1, ["Darkened UI"] = 1, ["Dark UI"] = 0,
  ["Unit Frame Class Colors"] = 1,
  ["White Unit Frame Numbers"] = 1,
  ["Unit Frame Class Portraits"] = 1,
  ["Hide Gryphons"] = 1, ["Dragonflight Gryphons"] = 1,
  ["Super WoW Compatibility"] = 0, ["Enemy Castbars"] = 1,
}
env.Invoke(addon, "OnEvent", "VARIABLES_LOADED")
assert(loaded.working == working and loaded.mover and loaded.nameplate)
assert(superwow.listener.events.UNIT_CASTEVENT)
assert(env.ShaguTweaks_config["Super WoW Compatibility"] == nil and env.ShaguTweaks_config.SuperWoW == nil)
assert(string.find(messages[1], "Broken Module", 1, true))
assert(string.find(messages[1], "mock startup error", 1, true))
assert(env.ShaguTweaks_config.combatTooltip == "shift" and env.ShaguTweaks_config.actionBarUnlock == "disabled")
assert(env.ShaguTweaks_config.magnifyMode == "cursor" and env.ShaguTweaks_config.Magnify == nil)
assert(env.ShaguTweaks_config.unitFrameClassColors == "name" and env.ShaguTweaks_config["Unit Frame Class Colors"] == nil)
assert(env.ShaguTweaks_config.unitFramePortraitStyle == "class" and env.ShaguTweaks_config["Unit Frame Class Portraits"] == nil)
assert(env.ShaguTweaks_config.gryphonStyle == "hidden")
assert(env.ShaguTweaks_config["Hide Gryphons"] == nil and env.ShaguTweaks_config["Dragonflight Gryphons"] == nil)
assert(not env.ShaguTweaks_config["Hide Combat Tooltip"] and not env.ShaguTweaks_config["Hold Shift to Unlock Action Bars"])
for title, expected in pairs({
  ["World Map Class Colors"] = 1, ["World Map Coordinates"] = 0,
  ["World Map Tweaks"] = 0, ["World Map Zone Crossings"] = 0, ["World Map Transports"] = 1,
  ["World Map Window"] = 0, ["World Map Reveal"] = 1,
  ["Minimap Clock"] = 1, ["Minimap Framerate & Latency"] = 0,
  ["Minimap Square"] = 1, ["Minimap Tweaks"] = 0,
  ["Movable Interface"] = 1,
  ["Reduced Action Bar Size"] = 1, ["Show Micro Buttons"] = 1,
  ["Bronze"] = 1, ["Dark"] = 0,
  ["Unit Frame White Numbers"] = 1,
}) do
  assert(env.ShaguTweaks_config[title] == expected)
end
for _, title in ipairs({
  "WorldMap Class Colors", "WorldMap Coordinates", "WorldMap Tweaks",
  "WorldMap Transports", "WorldMap Window", "Reveal World Map",
  "Enlarged Minimap", "Minimap Enlarged", "MiniMap Clock", "MiniMap Framerate & Latency", "MiniMap Square", "MiniMap Tweaks",
  "Moveable Loot Frames", "Movable Loot Frames", "Movable Unit Frames", "Golden UI", "Darkened UI", "Dark UI", "Bronze UI",
  "White Unit Frame Numbers", "Reduced Actionbar Size", "Show Micro Menu",
}) do
  assert(env.ShaguTweaks_config[title] == nil)
end
assert(env.ShaguTweaks_config.overwrites["minimap.scaleSize"] == nil)
local gameplay = { height = 72, registered = true }
function gameplay:GetHeight() return self.height end
function gameplay:SetHeight(height) self.height = height end
function gameplay:RegisterEvent(event) assert(event == "UI_ERROR_MESSAGE"); self.registered = true end
function gameplay:UnregisterEvent(event) assert(event == "UI_ERROR_MESSAGE"); self.registered = false end
env.UIErrorsFrame = gameplay
local captured
local function ProviderError(message) captured = message end
handler = ProviderError
env.seterrorhandler = function(callback) handler = callback end
env.Load(root .. "mods/error-messages.lua")
local config = { ["Smaller Error Frame"] = 1, ["Hide Errors"] = 1 }
addon.ApplyErrorSettings(config)
assert(config.errorMessages == "single" and config.luaErrors == "hide")
assert(not config["Smaller Error Frame"] and not config["Hide Errors"])
assert(gameplay.height == 25 and gameplay.registered)
handler("hidden")
assert(not captured and table.getn(messages) == 1)

config.errorMessages, config.luaErrors = "hide", "chat"
addon.ApplyErrorSettings(config)
assert(gameplay.height == 72 and not gameplay.registered)
handler("chat report")
assert(string.find(messages[2], "chat report", 1, true) and not captured)

config.errorMessages, config.luaErrors = "all", "window"
addon.ApplyErrorSettings(config)
assert(gameplay.height == 72 and gameplay.registered)
assert(handler == ProviderError)
handler("provider report")
assert(captured == "provider report")

config["Smaller Error Frame"], config["Hide Errors"] = 1, 1
addon.ApplyErrorSettings(config)
assert(config.errorMessages == "all" and config.luaErrors == "window")
config.luaErrors = "hide"
addon.ApplyErrorSettings(config)
local laterProvider = function() end
env.seterrorhandler(laterProvider)
config.luaErrors = "window"
addon.ApplyErrorSettings(config)
assert(handler == laterProvider)
local count = table.getn(messages)
addon.ApplyErrorSettings({})
assert(gameplay.height == 72 and gameplay.registered)
handler("default to chat")
assert(string.find(messages[count + 1], "default to chat", 1, true))
print("Module startup: a named error reaches the error handler and later initialization continues")
print("Error options: migration, gameplay modes, Lua routing, and existing provider restoration passed")

local function CheckCombatTooltip(mode, modifiers)
  local fixture = dofile(root .. "tests/fixtures/module_mock.lua")()
  local held
  local api = fixture.ShaguTweaks.API
  api.IsShiftKeyDown = function() return held == "shift" end
  api.IsControlKeyDown = function() return held == "ctrl" end
  api.IsAltKeyDown = function() return held == "alt" end
  api.modifierstate = modifiers
  fixture.UnitAffectingCombat = function() return true end
  fixture.ShaguTweaks_config = { combatTooltip = mode }
  local tooltip = fixture.CreateFrame("GameTooltip", "GameTooltip")
  tooltip.IsShown = tooltip.IsVisible
  tooltip.GetAlpha = function(self) return self.alpha end
  tooltip.HasScript = function(_, script) return script == "OnTooltipSetUnit" end
  tooltip.HookScript = tooltip.SetScript
  fixture.Load(root .. "mods/hide-combat-tooltip.lua")
  fixture.module:enable()
  if mode == "no" then
    assert(tooltip.alpha == 1 and not tooltip:GetScript("OnShow") and table.getn(fixture.frames) == 1)
    return
  end
  local controller = fixture.frames[2]
  local function Refresh()
    if controller.events.MODIFIER_STATE_CHANGED then fixture.Invoke(controller, "OnEvent", "MODIFIER_STATE_CHANGED")
    else fixture.Invoke(controller, "OnUpdate", nil, .05) end
  end
  assert(tooltip.alpha == 0 and controller:GetScript("OnUpdate"))
  if mode == "always" then
    assert(not controller.events.MODIFIER_STATE_CHANGED)
    tooltip:SetAlpha(1)
    fixture.Invoke(tooltip, "OnTooltipSetUnit")
    assert(tooltip.alpha == 0) -- new content without another OnShow
    tooltip:SetAlpha(1)
    fixture.Invoke(controller, "OnUpdate", nil, .008)
    assert(tooltip.alpha == 0) -- native reset between content events
    for _, key in ipairs({ "shift", "ctrl", "alt" }) do
      held = key
      tooltip:SetAlpha(1)
      Refresh()
      assert(tooltip.alpha == 0)
    end
  else
    held = mode == "shift" and "alt" or "shift"
    Refresh()
    assert(tooltip.alpha == 0)
    held = mode
    Refresh()
    assert(tooltip.alpha == 1)
    held = nil
    Refresh()
    assert(tooltip.alpha == 0)
  end
  fixture.Invoke(controller, "OnEvent", "PLAYER_REGEN_ENABLED")
  assert(tooltip.alpha == 1 and not controller:GetScript("OnUpdate"))
end
CheckCombatTooltip("no")
CheckCombatTooltip("always", true)
CheckCombatTooltip("shift", true)
CheckCombatTooltip("ctrl", true)
CheckCombatTooltip("alt", false)
print("Combat tooltip: Don't Hide, Always Hide, each reveal key, legacy polling, and leaving combat passed")

env.ShaguTweaks_config = { ["Enlarged Minimap"] = 1, ["Bronze UI"] = 1, ["Darkened UI"] = 1, ["Dark"] = 0 }
env.Invoke(addon, "OnEvent", "VARIABLES_LOADED")
assert(env.ShaguTweaks_config.overwrites["minimap.scaleSize"] == 173)
assert(env.ShaguTweaks_config.Bronze == 1 and env.ShaguTweaks_config.Dark == 0)
assert(env.ShaguTweaks_config["Bronze UI"] == nil and env.ShaguTweaks_config["Darkened UI"] == nil)
env.ShaguTweaks_config = { ["Minimap Enlarged"] = 1, overwrites = { ["minimap.scale"] = 1.5 } }
env.Invoke(addon, "OnEvent", "VARIABLES_LOADED")
assert(env.ShaguTweaks_config.overwrites["minimap.scaleSize"] == 216)
assert(env.ShaguTweaks_config.overwrites["minimap.scale"] == nil)
env.ShaguTweaks_config["Minimap Enlarged"] = 1
env.ShaguTweaks_config.overwrites["minimap.scaleSize"] = 110
env.Invoke(addon, "OnEvent", "VARIABLES_LOADED")
assert(env.ShaguTweaks_config.overwrites["minimap.scaleSize"] == 110)

env.ShaguTweaks_config = { ["World Map Tweaks"] = 1 }
env.Invoke(addon, "OnEvent", "VARIABLES_LOADED")
assert(env.ShaguTweaks_config["World Map Zone Crossings"] == 1)
env.ShaguTweaks_config["World Map Zone Crossings"] = 0
env.Invoke(addon, "OnEvent", "VARIABLES_LOADED")
assert(env.ShaguTweaks_config["World Map Zone Crossings"] == 0 and env.ShaguTweaks_config["World Map Tweaks"] == 1)

env.ShaguTweaks_config = { Magnify = 1, magnifyMode = "player" }
env.Invoke(addon, "OnEvent", "VARIABLES_LOADED")
assert(env.ShaguTweaks_config.magnifyMode == "player" and env.ShaguTweaks_config.Magnify == nil)
