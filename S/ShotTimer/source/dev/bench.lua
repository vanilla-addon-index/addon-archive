-- ShotTimer before/after bench (Lua 5.0, stubbed WoW 1.12 API).
-- usage: lua50 bench.lua before.lua after.lua [fps] [nothrottle]
-- (before.lua: git show 6f97c91:ShotTimer.lua > before.lua). Not loaded by the game.
-- Runs the same scripted scenarios on both versions, compares the visible
-- state after every frame and counts OnUpdate calls, ticks and API calls.

local FILE_A, FILE_B = arg[1], arg[2]
local FPS = tonumber(arg[3] or "60")
local NO_THROTTLE = arg[4] == "nothrottle"
local DT = 1 / FPS

local function NewInstance(file)
  local I = { now = 1000, posX = 0.5, posY = 0.5, ranged_speed = 3.0,
              calls = { widget = 0, map = 0 }, script_calls = 0, regions = {}, frames = {} }
  local env = setmetatable({}, { __index = _G })
  I.env = env

  local function count() I.calls.widget = I.calls.widget + 1 end
  local function region(kind, name)
    local r = { kind = kind, name = name, shown = true, width = 0, text = nil, border = nil, scripts = {}, events = {} }
    function r:Show() count(); self.shown = true end
    function r:Hide() count(); self.shown = false end
    function r:SetWidth(w) count(); self.width = w end
    function r:SetHeight() count() end
    function r:SetText(t) count(); self.text = t end
    function r:SetBackdropBorderColor(a, b, c, d) count(); self.border = a..","..b..","..c..","..d end
    function r:SetTexture() count() end
    function r:SetPoint() count() end
    function r:SetVertexColor() count() end
    function r:SetFrameLevel() count() end
    function r:GetFrameLevel() count(); return 1 end
    function r:SetBackdrop() count() end
    function r:SetAllPoints() count() end
    function r:SetMovable() end
    function r:EnableMouse() count() end
    function r:RegisterForDrag() end
    function r:SetScale() count() end
    function r:ClearAllPoints() count() end
    function r:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
    function r:RegisterEvent(e) self.events[e] = true end
    function r:SetScript(k, f) count(); self.scripts[k] = f end
    function r:CreateTexture() local t = region("tex"); table.insert(I.regions, t); return t end
    function r:CreateFontString() local t = region("font"); table.insert(I.regions, t); I.font = t; return t end
    return r
  end

  env.SetAutoloot = function() end
  env.GetCVar = function() return "1" end
  env.SetCVar = function() end
  env.GetAddOnMetadata = function(_, k) return k == "Title" and "ShotTimer" or "1.4.2" end
  env.UIParent = region("frame", "UIParent")
  env.CreateFrame = function(_, name, parent)
    local f = region("frame", name)
    table.insert(I.frames, f)
    if not I.main then I.main = f else table.insert(I.regions, f); I.outline = f end
    return f
  end
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) I.last_msg = m end }
  env.SlashCmdList = {}
  env.GetTime = function() return I.now end
  env.GetFramerate = function() return FPS end
  env.UnitClass = function() return "Hunter", "HUNTER" end
  env.UnitIsUnit = function(a, b) return a == b end
  env.SpellInfo = function(id) return I.spell_names[id] or ("spell"..id) end
  env.UnitRangedDamage = function() return I.ranged_speed end
  env.GetPlayerMapPosition = function() I.calls.map = I.calls.map + 1; return I.posX, I.posY end
  env.GetSpellName = function() return nil end
  env.GetTalentInfo = function() return nil, nil, nil, nil, 3 end
  env.GetPlayerBuff = function() return -1 end
  env.debugprofilestop = function() return os.clock() * 1000 end
  env.tinsert = table.insert
  env.getn = table.getn
  I.spell_names = { [75] = "Auto Shot", [2643] = "Multi-Shot", [34120] = "Steady Shot", [999] = "Frostbolt" }

  local fh = io.open(file, "rb"); local src = fh:read("*a"); fh:close()
  if NO_THROTTLE then
    local n
    src, n = string.gsub(src, "elapsed > 0%.015", "elapsed > 0")
    assert(n == 1, "throttle not found")
  end
  local chunk = assert(loadstring(src, file))
  setfenv(chunk, env)
  chunk()

  function I:Fire(ev, a1, a2, a3, a4, a5)
    local f = self.main
    env.event, env.this = ev, f
    env.arg1, env.arg2, env.arg3, env.arg4, env.arg5 = a1, a2, a3, a4, a5
    if f.events[ev] or ev == "VARIABLES_LOADED" then f.scripts.OnEvent() end
  end
  function I:Slash(msg) env.SlashCmdList["SHOTTIMER"](msg) end
  function I:Frame()
    self.now = self.now + DT
    local f = self.main
    local s = f.scripts.OnUpdate
    if s and f.shown then
      self.script_calls = self.script_calls + 1
      env.this, env.arg1 = f, DT
      s()
    end
  end
  function I:State()
    local parts = {}
    local outline_shown = self.outline.shown
    for i, r in ipairs(self.regions) do
      local p = (r.shown and "S" or "h")
      if r.shown then
        if r.kind == "tex" then p = p .. string.format("%.6f", r.width) end
        if r.kind == "font" then p = p .. tostring(r.text) end
        if r == self.outline then p = p .. tostring(r.border) end
      end
      parts[i] = p
    end
    table.insert(parts, string.format("RST=%.6f", env.RangedSwingTime or -1))
    return table.concat(parts, "|")
  end
  return I
end

-- Scenario steps: {t = seconds from start, fn = function(I)}; runs until `length`.
local function Shot(I, id) I:Fire("UNIT_CASTEVENT", "player", "target", "CAST", id or 75, 0) end
local scenarios = {
  { name = "idle locked, out of combat (60 s)", length = 60, setup = { "lock" }, steps = {} },
  { name = "idle unlocked, out of combat (60 s)", length = 60, setup = {}, steps = {} },
  { name = "idle locked, other players casting 50/s (60 s)", length = 60, setup = { "lock" }, spam = 50, steps = {} },
  { name = "combat: auto shot 3.0 s, multi, steady, movement (60 s)", length = 60, setup = { "lock" }, steps = (function()
      local s = {
        { t = 1, fn = function(I) I:Fire("PLAYER_REGEN_DISABLED") end },
        { t = 1.2, fn = function(I) I:Fire("START_AUTOREPEAT_SPELL") end },
      }
      local t = 1.7
      while t < 45 do
        local tt = t
        table.insert(s, { t = tt, fn = function(I) Shot(I) end })
        t = t + 3.0
      end
      table.insert(s, { t = 5.0, fn = function(I) Shot(I, 2643) end })
      table.insert(s, { t = 9.9, fn = function(I) Shot(I, 34120) end })
      -- walk: right after auto shot starts (reload bar), mid-cycle (no effect),
      -- and while ready once the weapon got faster than the shot rhythm
      local function walk(t0, t1)
        local t = t0
        while t < t1 do
          table.insert(s, { t = t, fn = function(I) I.posX = I.posX + 0.0001 end })
          t = t + 0.02
        end
      end
      walk(1.25, 1.6)
      walk(14.3, 15.1)
      walk(25.35, 25.65)
      walk(31.3, 31.6)
      table.insert(s, { t = 20.0, fn = function(I) I.ranged_speed = 2.6 end })
      table.insert(s, { t = 45.5, fn = function(I) I:Fire("STOP_AUTOREPEAT_SPELL") end })
      table.insert(s, { t = 50.0, fn = function(I) I:Fire("PLAYER_REGEN_ENABLED") end })
      return s
    end)() },
  { name = "combat, auto off, bar ready > 2 s then hidden (20 s)", length = 20, setup = { "lock" }, steps = {
      { t = 0.5, fn = function(I) I:Fire("PLAYER_REGEN_DISABLED") end },
      { t = 1.0, fn = function(I) Shot(I, 34120) end },
      { t = 2.0, fn = function(I) Shot(I, 2643) end },
      { t = 15.0, fn = function(I) I:Fire("PLAYER_DEAD") end },
    } },
  { name = "slash toggles: hide/show/unlock/lock during timer (20 s)", length = 20, setup = { "lock" }, steps = {
      { t = 0.5, fn = function(I) I:Fire("PLAYER_REGEN_DISABLED") end },
      { t = 1.0, fn = function(I) I:Fire("START_AUTOREPEAT_SPELL") end },
      { t = 1.5, fn = function(I) Shot(I) end },
      { t = 2.0, fn = function(I) Shot(I, 2643) end },
      { t = 2.5, fn = function(I) I:Slash("hide") end },
      { t = 3.5, fn = function(I) I:Slash("show") end },
      { t = 4.0, fn = function(I) I:Slash("unlock") end },
      { t = 4.5, fn = function(I) Shot(I) end },
      { t = 6.0, fn = function(I) I:Fire("STOP_AUTOREPEAT_SPELL") end },
      { t = 6.1, fn = function(I) I:Fire("PLAYER_REGEN_ENABLED") end },
      { t = 12.0, fn = function(I) I:Slash("lock") end },
      { t = 13.0, fn = function(I) I:Slash("hide") end },
      { t = 14.0, fn = function(I) Shot(I, 2643) end },
      { t = 16.0, fn = function(I) I:Slash("show") end },
      { t = 17.0, fn = function(I) I:Slash("reset") end },
    } },
}

local function Run(file, sc, check_states)
  local I = NewInstance(file)
  I:Fire("VARIABLES_LOADED")
  I:Fire("PLAYER_ENTERING_WORLD")
  for _, cmd in ipairs(sc.setup) do I:Slash(cmd) end
  -- settle a few frames, then start counting
  for k = 1, 5 do I:Frame() end
  I.calls.widget, I.calls.map, I.script_calls = 0, 0, 0
  local start = I.now
  table.sort(sc.steps, function(a, b) return a.t < b.t end)
  local si = 1
  local states = {}
  local frames = math.floor(sc.length * FPS + 0.5)
  I:Slash("perf")
  local c0 = os.clock()
  for k = 1, frames do
    local t = I.now + DT - start
    while sc.steps[si] and sc.steps[si].t <= t do sc.steps[si].fn(I); si = si + 1 end
    if sc.spam then
      for n = 1, math.floor(sc.spam / FPS + 0.5) do I:Fire("UNIT_CASTEVENT", "raid1", "boss", "CAST", 999, 0) end
    end
    I:Frame()
    if check_states then states[k] = I:State() end
  end
  local cpu = os.clock() - c0
  I:Slash("perf")
  return { states = states, cpu = cpu, script_calls = I.script_calls, widget = I.calls.widget, map = I.calls.map,
           perf = I.env, ticks_msg = I.last_msg }
end

print(string.format("fps = %d", FPS))
local total_diff = 0
for _, sc in ipairs(scenarios) do
  local a = Run(FILE_A, sc, true)
  local b = Run(FILE_B, sc, true)
  local diffs, first = 0, nil
  for k = 1, table.getn(a.states) do
    if a.states[k] ~= b.states[k] then
      diffs = diffs + 1
      if not first then first = k end
    end
  end
  total_diff = total_diff + diffs
  -- CPU: repeat without state capture
  local REP = 5
  local ca, cb = 0, 0
  for r = 1, REP do ca = ca + Run(FILE_A, sc).cpu; cb = cb + Run(FILE_B, sc).cpu end
  local secs = sc.length
  print(sc.name)
  print(string.format("  OnUpdate calls/s  before %6.1f  after %6.1f", a.script_calls / secs, b.script_calls / secs))
  print(string.format("  widget calls/s    before %6.1f  after %6.1f", a.widget / secs, b.widget / secs))
  print(string.format("  map pos reads/s   before %6.1f  after %6.1f", a.map / secs, b.map / secs))
  print(string.format("  bench CPU (lua50) before %6.1f ms  after %6.1f ms", ca * 1000 / REP, cb * 1000 / REP))
  print(string.format("  frames with a visible-state difference: %d / %d", diffs, table.getn(a.states)))
  if first then
    print("   first at frame " .. first)
    print("   before: " .. a.states[first])
    print("   after:  " .. b.states[first])
  end
end
print("TOTAL differing frames: " .. total_diff)
