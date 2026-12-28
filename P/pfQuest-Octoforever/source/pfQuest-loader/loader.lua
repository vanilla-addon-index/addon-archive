-- pfQuest and pfQuest-turtle declare "## LoadManagers: pfQuest-loader": with this add-on enabled the client
-- leaves them unloaded at startup, and they load here once the loading screen is gone. Their own startup
-- handlers wait for VARIABLES_LOADED / PLAYER_LOGIN / PLAYER_ENTERING_WORLD, which have already fired by
-- then, so those three events are replayed to the frames that loading created (and only to those).
local addons = { "pfQuest", "pfQuest-turtle" }
local replay = { "VARIABLES_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }
-- The client's own GetScript, taken before pfQuest loads: pfQuest's compat layer replaces GetScript on its
-- frames with one that returns the raw 1.12 handler, while the native one returns the installed wrapper that
-- sets the 1.12 this/event/arg globals the handlers read.
local nativeGetScript = getmetatable(CreateFrame("Frame")).__index.GetScript

local function frames(event)
  local list = { GetFramesRegisteredForEvent(event) }
  return list
end

local function load(isLogin, isReload)
  local known = {}
  for _, event in ipairs(replay) do
    for _, frame in ipairs(frames(event)) do known[frame] = true end
  end
  local loaded = false
  for _, name in ipairs(addons) do
    if not C_AddOns.IsAddOnLoaded(name) and C_AddOns.LoadAddOn(name) then loaded = true end
  end
  if not loaded then return end
  for _, event in ipairs(replay) do
    local args = event == "PLAYER_ENTERING_WORLD" and { isLogin, isReload } or {}
    for _, frame in ipairs(frames(event)) do
      local handler = not known[frame] and nativeGetScript(frame, "OnEvent")
      if handler then xpcall(handler, geterrorhandler(), frame, event, unpack(args)) end
    end
  end
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:SetScript("OnEvent", function(self, _, isLogin, isReload)
  self:UnregisterAllEvents()
  C_Timer.After(0, function() load(isLogin, isReload) end)
end)
