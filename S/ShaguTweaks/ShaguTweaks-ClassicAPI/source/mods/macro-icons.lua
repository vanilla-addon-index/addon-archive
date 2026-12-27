local _G = ShaguTweaks.GetGlobalEnv()
local T = ShaguTweaks.T

local module = ShaguTweaks:register({
  title = T["Macro Icons"],
  description = T["Adds legacy --showtooltip and /pfcast icon hints. Current ClassicAPI handles ordinary macro icons and preserves manually chosen icons."],
  expansions = { ["vanilla"] = true, ["tbc"] = false },
  maintainer = "@shagu (GitHub)",
  category = T["Macro"],
  enabled = true,
})

local function EnableNativeIcons(self)
  -- Another macro parser owns its custom syntax and display decisions.
  if _G.CleveRoids or (type(_G.IsAddOnLoaded) == "function"
    and _G.IsAddOnLoaded("SuperCleveRoidMacros")) then return end
  local entries, owned = {}, {}
  local driver = CreateFrame("Frame", "ShaguTweaksMacroIcons", UIParent)
  self.nativeDriver = driver
  local ticker
  local customEvents = { "MODIFIER_STATE_CHANGED", "PLAYER_TARGET_CHANGED",
    "UPDATE_MOUSEOVER_UNIT", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
  local function Release()
    if ticker then ticker:Cancel(); ticker = nil end
    for id in pairs(owned) do _G.C_Macro.SetMacroDisplay(id, nil); owned[id] = nil end
    entries = {}
  end
  local function Refresh()
    for id, entry in pairs(entries) do
      local value, unit = entry.value, nil
      if entry.conditional and type(_G.SecureCmdOptionParse) == "function" then
        value, unit = _G.SecureCmdOptionParse(value, true)
        value = value or false
      end
      if not entry.published or entry.lastValue ~= value or entry.lastUnit ~= unit then
        local resolved = _G.C_Macro.SetMacroDisplay(id, value, unit)
        entry.lastValue, entry.lastUnit = value, unit
        entry.published = value == false or resolved
      end
    end
  end
  local function Rebuild()
    if driver.rebuilding then return end
    driver.rebuilding = true
    Release()
    local maximum = math.max(_G.MAX_MACROS or 36,
      (_G.MAX_ACCOUNT_MACROS or 0) + (_G.MAX_CHARACTER_MACROS or 0))
    local conditional = false
    for id = 1, maximum do
      local name, _, body = GetMacroInfo(id)
      if name and body then
        local explicit, hint, pfcast
        for line in string.gfind(body, "[^\n]+") do
          local _, _, directive = string.find(line, "^%s*(#[^%s]+)")
          if directive == "#showtooltip" or directive == "#show" then explicit = true end
          local _, _, value = string.find(line, "%-%-showtooltip%s+(.+)")
          hint = hint or value
          if not pfcast then _, _, pfcast = string.find(line, "^%s*/pfcast%s+(.+)") end
        end
        -- Native directives always win. Normal macros need no Lua icon writes,
        -- action-bar scans or spellbook lookups at all.
        local value = not explicit and (hint or pfcast)
        if value then
          value = string.gsub(value, "%s+$", "")
          local hasConditions = string.find(value, "[", 1, true) ~= nil
          entries[id] = { value = value, conditional = hasConditions }
          owned[id] = true
          conditional = conditional or hasConditions
        end
      end
    end
    Refresh()
    -- Only conditional custom hints need periodic re-evaluation (e.g. stance
    -- or cooldown conditions). Ordinary native macros have no Lua poller.
    if conditional then
      ticker = _G.C_Timer.NewTicker(.2, Refresh)
    end
    for _, name in ipairs(customEvents) do
      if conditional then driver:RegisterEvent(name) else driver:UnregisterEvent(name) end
    end
    if next(entries) then
      driver:RegisterEvent("SPELLS_CHANGED")
      driver:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    else
      driver:UnregisterEvent("SPELLS_CHANGED")
      driver:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
    end
    driver.rebuilding = nil
  end
  driver:RegisterEvent("PLAYER_ENTERING_WORLD")
  driver:RegisterEvent("UPDATE_MACROS")
  driver:RegisterEvent("PLAYER_LOGOUT")
  driver:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" or event == "UPDATE_MACROS" then Rebuild()
    elseif event == "PLAYER_LOGOUT" then driver:UnregisterAllEvents(); Release()
    elseif event == "SPELLS_CHANGED" then
      for _, entry in pairs(entries) do entry.published = nil end
      Refresh()
    else Refresh() end
  end)
  Rebuild()
end

module.enable = function(self)
  if self.installed then return end
  self.installed = true
  EnableNativeIcons(self)
end
