local _G = _G or getfenv(0)

SLASH_RELOAD1 = '/rl'
function SlashCmdList.RELOAD(msg, editbox) ReloadUI() end

local function ChatMessage(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffff00" .. tostring(msg or "nil"))
end

-- Keep the client's native message() function when available. Older clients
-- without print() still get the historical ShaguTweaks chat fallback.
message = message or ChatMessage
print = print or ChatMessage

local function ChatErrorHandler(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffff0000" .. tostring(msg or "nil"))
end

ShaguTweaks = CreateFrame("Frame")
ShaguTweaks.mods = {}
ShaguTweaks.overwrites = {}

-- flag official modules
local official = true

-- load translation tables
ShaguTweaks.L = (ShaguTweaks_locale[GetLocale()] or ShaguTweaks_locale["enUS"])
ShaguTweaks.T = (ShaguTweaks_translation[GetLocale()] or ShaguTweaks_translation["enUS"])

-- use table index key as translation fallback
ShaguTweaks.T = setmetatable(ShaguTweaks.T, { __index = function(tab,key)
  local value = tostring(key)
  rawset(tab, key, value)
  return value
end})

ShaguTweaks:RegisterEvent("ADDON_LOADED")
ShaguTweaks:RegisterEvent("VARIABLES_LOADED")
ShaguTweaks:SetScript("OnEvent", function()
  -- flag all external modules as unofficial
  if event == "ADDON_LOADED" then
    -- Most Extras ClassicAPI modules are built in now. With the old addon
    -- still enabled, its copies replace the built-in ones (same titles).
    if arg1 == "ShaguTweaks-extras" then
      DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00ShaguTweaks:|r the Extras modules are now built in. Disable the |cffffcc00ShaguTweaks Extras ClassicAPI|r addon so they only run once.")
    end

    ShaguTweaks.provider = nil
    official = false
    return
  end

  -- load current expansion
  if not ShaguTweaks.API.IsSupportedRuntime() then
    DEFAULT_CHAT_FRAME:AddMessage("|cffff6060ShaguTweaks:|r ClassicAPI " .. ShaguTweaks.API.minimum_version_text
      .. "+ is required. Update the DLL, then restart the client. Tweaks have not been enabled.")
    return
  end
  local expansion = ShaguTweaks:GetExpansion()

  -- initialize empty config
  if not ShaguTweaks_config then ShaguTweaks_config = {} end
  if ShaguTweaks.ApplyErrorSettings then ShaguTweaks.ApplyErrorSettings(ShaguTweaks_config) end

  local function RenameOption(oldName, newName)
    local oldKey, newKey = ShaguTweaks.T[oldName], ShaguTweaks.T[newName]
    if ShaguTweaks_config[newKey] == nil then
      ShaguTweaks_config[newKey] = ShaguTweaks_config[oldKey]
    end
    ShaguTweaks_config[oldKey] = nil
  end

  -- Prefer settings saved by the previous test build over older labels.
  RenameOption("Dark UI", "Dark")
  RenameOption("Bronze UI", "Bronze")

  local optionRenames = {
    ["Darkened UI"] = "Dark",
    ["Golden UI"] = "Bronze",
    ["MiniMap Clock"] = "Minimap Clock",
    ["MiniMap Framerate & Latency"] = "Minimap Framerate & Latency",
    ["MiniMap Square"] = "Minimap Square",
    ["MiniMap Tweaks"] = "Minimap Tweaks",
    ["WorldMap Class Colors"] = "World Map Class Colors",
    ["WorldMap Coordinates"] = "World Map Coordinates",
    ["WorldMap Tweaks"] = "World Map Tweaks",
    ["WorldMap Transports"] = "World Map Transports",
    ["WorldMap Window"] = "World Map Window",
    ["Reveal World Map"] = "World Map Reveal",
    ["Moveable Loot Frames"] = "Movable Loot Frames",
    ["White Unit Frame Numbers"] = "Unit Frame White Numbers",
    ["Reduced Actionbar Size"] = "Reduced Action Bar Size",
    ["Show Micro Menu"] = "Show Micro Buttons",
  }
  for oldName, newName in pairs(optionRenames) do
    RenameOption(oldName, newName)
  end

  local movable, units, loot = ShaguTweaks.T["Movable Interface"], ShaguTweaks.T["Movable Unit Frames"], ShaguTweaks.T["Movable Loot Frames"]
  if ShaguTweaks_config[movable] == nil and (ShaguTweaks_config[units] ~= nil or ShaguTweaks_config[loot] ~= nil) then
    -- Unit frame movement used to be enabled by default.
    ShaguTweaks_config[movable] = (ShaguTweaks_config[units] ~= 0 or ShaguTweaks_config[loot] == 1) and 1 or 0
  end
  ShaguTweaks_config[units], ShaguTweaks_config[loot] = nil, nil

  local zoneCrossings = ShaguTweaks.T["World Map Zone Crossings"]
  if ShaguTweaks_config[zoneCrossings] == nil then
    ShaguTweaks_config[zoneCrossings] = ShaguTweaks_config[ShaguTweaks.T["World Map Tweaks"]]
  end

  local oldMagnify = ShaguTweaks.T["Magnify"]
  if ShaguTweaks_config.magnifyMode == nil and ShaguTweaks_config[oldMagnify] == 1 then
    ShaguTweaks_config.magnifyMode = "cursor"
  end
  ShaguTweaks_config[oldMagnify] = nil

  local oldCombatTooltip = ShaguTweaks.T["Hide Combat Tooltip"]
  if ShaguTweaks_config.combatTooltip == nil and ShaguTweaks_config[oldCombatTooltip] == 1 then
    ShaguTweaks_config.combatTooltip = "shift"
  end
  ShaguTweaks_config[oldCombatTooltip] = nil

  local oldActionBarUnlock = ShaguTweaks.T["Hold Shift to Unlock Action Bars"]
  if ShaguTweaks_config.actionBarUnlock == nil and ShaguTweaks_config[oldActionBarUnlock] == 0 then
    ShaguTweaks_config.actionBarUnlock = "disabled"
  end
  ShaguTweaks_config[oldActionBarUnlock] = nil

  local oldCastProgress = ShaguTweaks.T["Cast Progress on Action Buttons"]
  local castProgress = ShaguTweaks.T["Cast Progress"]
  if ShaguTweaks_config[castProgress] == nil then
    ShaguTweaks_config[castProgress] = ShaguTweaks_config[oldCastProgress]
  end
  ShaguTweaks_config[oldCastProgress] = nil

  local oldRangeColor = ShaguTweaks.T["Range Color"]
  if ShaguTweaks_config.rangeColorMode == nil and ShaguTweaks_config[oldRangeColor] == 1 then
    ShaguTweaks_config.rangeColorMode = "red"
  end
  ShaguTweaks_config[oldRangeColor] = nil

  local classColorsTitle = ShaguTweaks.T["Unit Frame Class Colors"]
  if ShaguTweaks_config.unitFrameClassColors == nil then
    ShaguTweaks_config.unitFrameClassColors = ShaguTweaks_config[classColorsTitle] == 1 and "name" or "disabled"
  end
  ShaguTweaks_config[classColorsTitle] = nil

  local oldClassPortraits = ShaguTweaks.T["Unit Frame Class Portraits"]
  if ShaguTweaks_config.unitFramePortraitStyle == nil and ShaguTweaks_config[oldClassPortraits] == 1 then
    ShaguTweaks_config.unitFramePortraitStyle = "class"
  end
  ShaguTweaks_config[oldClassPortraits] = nil

  local oldHiddenGryphons = ShaguTweaks.T["Hide Gryphons"]
  local oldDragonflightGryphons = ShaguTweaks.T["Dragonflight Gryphons"]
  if ShaguTweaks_config.gryphonStyle == nil then
    if ShaguTweaks_config[oldHiddenGryphons] == 1 then
      ShaguTweaks_config.gryphonStyle = "hidden"
    elseif ShaguTweaks_config[oldDragonflightGryphons] == 1 then
      ShaguTweaks_config.gryphonStyle = "dragonflight"
    end
  end
  ShaguTweaks_config[oldHiddenGryphons] = nil
  ShaguTweaks_config[oldDragonflightGryphons] = nil
  ShaguTweaks_config[ShaguTweaks.T["Super WoW Compatibility"]] = nil
  ShaguTweaks_config[ShaguTweaks.T["SuperWoW"]] = nil

  local prediction = ShaguTweaks.T["Healing Predictions"]
  for _, oldName in ipairs({"Enable Healing Prediction", "Enable Healing Prediction on Unit Frames"}) do
    local oldPrediction = ShaguTweaks.T[oldName]
    if ShaguTweaks_config[prediction] == nil then ShaguTweaks_config[prediction] = ShaguTweaks_config[oldPrediction] end
    ShaguTweaks_config[oldPrediction] = nil
  end

  -- Retire the removed duplicate toggle; ClassicAPI owns these preferences.
  ShaguTweaks_config[ShaguTweaks.T["Auto Dismount"]] = nil
  -- Area looting is delegated to a dedicated addon from 3.8.6 onward.
  ShaguTweaks_config[ShaguTweaks.T["AoE Loot"]] = nil

  -- Gold numbers belong to Real Health Numbers; retire the duplicate toggle.
  ShaguTweaks_config["Unit Frame Health Colors"] = nil
  -- The portrait-only hiding option has been removed.
  ShaguTweaks_config[ShaguTweaks.T["Hide Player Portrait"]] = nil
  ShaguTweaks_config[ShaguTweaks.T["Player's Name No Class Color"]] = nil

  -- Recover the dropdown choice from either version of the saved setting.
  local bigHealthTitle = ShaguTweaks.T["Unit Frame Big Health"]
  local playerKey = ShaguTweaks.T["Unit Frame Big Health for Player"]
  local targetKey = ShaguTweaks.T["Unit Frame Big Health for Target"]
  if ShaguTweaks_config.unitFrameBigHealth == nil then
    local shared = ShaguTweaks_config[bigHealthTitle]
    local player, target = ShaguTweaks_config[playerKey], ShaguTweaks_config[targetKey]
    if player == nil then player = shared end
    if target == nil then target = shared end
    if player == 1 and target == 1 then ShaguTweaks_config.unitFrameBigHealth = "both"
    elseif player == 1 then ShaguTweaks_config.unitFrameBigHealth = "player"
    elseif target == 1 then ShaguTweaks_config.unitFrameBigHealth = "target"
    else ShaguTweaks_config.unitFrameBigHealth = "disabled" end
  end
  ShaguTweaks_config[bigHealthTitle] = nil
  ShaguTweaks_config[playerKey] = nil
  ShaguTweaks_config[targetKey] = nil

  -- Replace detached native bars with copies; hiding the originals is opt-in.
  local oldStandalone = ShaguTweaks.T["Standalone Player Frame"]
  local resourceDisplay = ShaguTweaks.T["Personal Resource Display"]
  if ShaguTweaks_config[resourceDisplay] == nil then
    ShaguTweaks_config[resourceDisplay] = ShaguTweaks_config[oldStandalone]
  end
  if ShaguTweaks_config.StandalonePlayerFrame then
    local positions = ShaguTweaks_config.PersonalResourceDisplay or {}
    for _, key in ipairs({"Health", "Power"}) do
      if not positions[key] then positions[key] = ShaguTweaks_config.StandalonePlayerFrame[key] end
    end
    ShaguTweaks_config.PersonalResourceDisplay = positions
  end
  ShaguTweaks_config[oldStandalone] = nil
  ShaguTweaks_config.StandalonePlayerFrame = nil

  -- initialize overwrites
  ShaguTweaks_config.overwrites = ShaguTweaks_config.overwrites or {}
  local overwrites = ShaguTweaks_config.overwrites
  local enlargedTitle, legacyEnlargedTitle = ShaguTweaks.T["Minimap Enlarged"], ShaguTweaks.T["Enlarged Minimap"]
  local enlarged = ShaguTweaks_config[enlargedTitle]
  if enlarged == nil then enlarged = ShaguTweaks_config[legacyEnlargedTitle] end
  if enlarged == 1 and overwrites["minimap.scaleSize"] == nil then
    local oldScale = math.max(1, tonumber(overwrites["minimap.scale"]) or 1.2)
    overwrites["minimap.scaleSize"] = math.min(250, math.floor(144 * oldScale + .5))
  end
  overwrites["minimap.scale"] = nil
  ShaguTweaks_config[enlargedTitle] = nil
  ShaguTweaks_config[legacyEnlargedTitle] = nil
  if ShaguTweaks.MigrateTargetAuras then ShaguTweaks.MigrateTargetAuras(ShaguTweaks_config) end
  if ShaguTweaks.MigratePlayerAuras then ShaguTweaks.MigratePlayerAuras(ShaguTweaks_config) end

  -- read all registered mods
  for title, mod in pairs(ShaguTweaks.mods) do
    if mod.values then
      local selected = ShaguTweaks_config[mod.key]
      local valid
      for _, value in ipairs(mod.values) do
        if value == selected then valid = true; break end
      end
      if not valid then ShaguTweaks_config[mod.key] = mod.default end
    elseif not mod.clientMod and not mod.slider and not mod.state and ShaguTweaks_config[title] == nil then
      ShaguTweaks_config[title] = mod.enabled and 1 or 0
    end

    -- load possible overwrites
    if mod.config then
      for name, value in pairs(mod.config) do
        ShaguTweaks.overwrites[name] = value
      end
    end

    -- apply custom overwrites
    if mod.config and ShaguTweaks_config.overwrites then
      for name, value in pairs(ShaguTweaks_config.overwrites) do
        ShaguTweaks.overwrites[name] = value
        mod.config[name] = value
      end
    end

    -- load enabled mods
    local enabled = ShaguTweaks_config[title] == 1
    if mod.clientMod or mod.values or mod.slider then enabled = mod.enabled end
    if mod.expansions[expansion] and enabled
      and not (mod.conflicts and IsAddOnLoaded(mod.conflicts)) then
      local ok, failure = pcall(mod.enable, mod)
      if not ok then
        local detail = "ShaguTweaks (" .. title .. "): " .. tostring(failure)
        local handler = geterrorhandler and geterrorhandler()
        if type(handler) ~= "function" or not pcall(handler, detail) then
          ChatErrorHandler(detail)
        end
      end
    end
  end

  -- Cast-bar movement is always available, independent of saved option flags.
  if expansion == "vanilla" and ShaguTweaks.EnableCastBarMover then
    ShaguTweaks.EnableCastBarMover()
  end

  -- Libraries that can stay dormant until a module actually consumes them
  -- get one final activation pass after every enabled module has registered
  -- its callbacks.
  if ShaguTweaks.libnameplate and ShaguTweaks.libnameplate.EnableIfNeeded then
    ShaguTweaks.libnameplate:EnableIfNeeded()
  end
end)

ShaguTweaks.register = function(self, mod)
  -- add fallback captions and providers to categories
  local provider = ShaguTweaks.provider or "|cffFF5555Mods:|r"
  local category = mod.category or ShaguTweaks.T["General"]
  mod.category = official and category or provider .. " " .. category

  -- register mod
  ShaguTweaks.mods[mod.title] = mod
  return ShaguTweaks.mods[mod.title]
end

local GetConfigValue = function(conf)
  if type(conf) == "table" and conf.r and conf.g and conf.b then
    return string.format("%s,%s,%s,%s", conf.r, conf.g, conf.b, (conf.a or 1))
  elseif type(conf) == "number" or type(conf) == "string" then
    return conf
  end

  return ""
end

-- print message without applied hooks
local originalAddMessage = DEFAULT_CHAT_FRAME.AddMessage
local stdout = function(msg)
  originalAddMessage(DEFAULT_CHAT_FRAME, msg)
end

-- add /st slash command for custom config overwrites
SLASH_STWEAKS1, SLASH_STWEAKS2, SLASH_STWEAKS3 = "/st", "/stweaks", "/shagutweaks"
SlashCmdList["STWEAKS"] = function(msg)
  local cmd = { ShaguTweaks.strsplit(" ", msg) }
  if cmd[1] == "reset" then
    ShaguTweaks_config.overwrites = {}
    ReloadUI()
  elseif cmd[1] then
    local index = cmd[1]
    local input = cmd[2] or ""

    -- detect best value format
    local value
    local rgba, _, r, g, b, a = string.find(input, "(.+),(.+),(.+),(.+)")

    value = rgba and { r = r, g = g, b = b, a = a }
    value = value or tonumber(input) and tonumber(input)
    value = value or input

    -- validate input and set config
    if not ShaguTweaks.overwrites[index] then
      local text = "|cffff5555Error:|r Overwrite |cffffcc00%s|r does not exists.|r"
      stdout(string.format(text, index), 1, 1, 1, 1)
    elseif type(ShaguTweaks.overwrites[index]) ~= type(value) then
      local text = "|cffff5555Error:|r Overwrite |cffffcc00%s|r requires to be type: |cffffcc00%s|r"
      stdout(string.format(text, index, type(ShaguTweaks.overwrites[index])), 1, 1, 1, 1)
    else
      ShaguTweaks_config.overwrites[index] = value
      local text = "Overwrite |cffffcc00%s|r is now set to: |cffffcc00%s|r"
      stdout(string.format(text, index, input), 1, 1, 1, 1)
    end
  else
    stdout("|cffffcc00Shagu|rTweaks overwrites:", 1, 1, 1, 1)
    stdout("|cffffcc00|r", 1, 1, 1, 1)
    stdout("|cffff5555Warning:|r This is for experienced users only. Do not change values unless you know what you're doing. Use '/st reset' before submitting any bug.", 1, .8, .8, 1)
    stdout("|cffffcc00|r", 1, 1, 1, 1)
    for name, value in ShaguTweaks.spairs(ShaguTweaks.overwrites) do
      stdout("  |cffaaaaaa/st|r " .. name .. " |cffffcc00" .. GetConfigValue(value), 1, 1, 1, 1)
    end
    stdout("  |cffaaaaaa/st|r reset", 1, 1, 1, 1)
  end
end
