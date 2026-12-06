-- Run from the repository root with lua5.1 tests/addon-name.lua.
local function check(folder, eventName, positional)
  local calls = 0
  local frame = {}
  function frame:RegisterEvent(name) assert(name == "ADDON_LOADED") end
  function frame:SetScript(name, handler) assert(name == "OnEvent"); self.handler = handler end
  local env = setmetatable({
    SlashCmdList = {},
    CreateFrame = function() return frame end,
    GetBuildInfo = function() return "1.12.1", "5875", "fixture", 11200 end,
    GetNumAddOns = function() return 3 end,
    GetAddOnInfo = function(query)
      if query == 3 then return "pfUI", "Disabled copy", nil, nil end
      if query == 1 or query == "pfUI_helpers" then return "pfUI_helpers", "Helper", nil, 1 end
      if query == 2 or (type(query) == "string" and string.lower(query) == string.lower(folder)) then
        return folder, "pfUI", nil, 1
      end
    end,
    GetAddOnMetadata = function(name, field)
      assert(name == folder and field == "Version", "metadata did not use the registered name")
      return "8.3.0"
    end,
    strfind = string.find,
    seterrorhandler = function() end,
  }, { __index = _G })
  setfenv(assert(loadfile("pfUI.lua")), env)()
  frame.api = { strsplit = function() return "8", "3", "0" end, isempty = function() return false end }
  frame.LoadConfig = function() calls = calls + 1 end
  frame.MigrateConfig = function() end
  frame.UpdateFonts = function() end
  frame.CheckNewModules = function() end
  local function dispatch(name)
    if positional then
      frame.handler(frame, "ADDON_LOADED", name)
    else
      -- 1.12 supplies event arguments as globals.
      env.this, env.event, env.arg1 = frame, "ADDON_LOADED", name
      frame.handler()
    end
  end
  dispatch("pfUI_helpers")
  assert(calls == 0 and frame.bootup, "initialised on another addon")
  dispatch(eventName)
  assert(calls == 1 and not frame.bootup, "skipped self ADDON_LOADED for " .. folder)
  dispatch(eventName)
  assert(calls == 1, "initialised twice")
  assert(frame.path == "Interface\\AddOns\\" .. folder, "lost original path spelling")
  assert(frame.media["img:glow2"] == frame.path .. "\\img\\glow2", "media path differs")
end

for _, name in ipairs({ "pfUI", "pfui", "pFuI-master", "pfUI-main", "pfUI-tbc", "pfUI-wotlk" }) do
  check(name, name)
  check(name, string.upper(name), true)
end
print("pfUI addon-name cases passed")
