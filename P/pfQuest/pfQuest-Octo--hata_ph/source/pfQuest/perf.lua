-- pfQuest performance probe (disabled by default)
--
-- Two kinds of data are collected:
--   * login metrics (always on, a handful of clock reads per session):
--     name index build time, static reject set builds, login milestones.
--   * handler profiling (opt-in with "/db perf on", persisted in
--     pfQuest_config.perf): wraps the hot OnUpdate/OnEvent handlers and a few
--     heavy methods, and accumulates their CPU time (debugprofilestop) and the
--     Lua memory they allocate (gcinfo deltas).
--
-- Nothing is wrapped until profiling is enabled for the first time. Once
-- installed, wrappers become a cheap pass-through when profiling is disabled.
--
-- Commands: /db perf [on|off|report|reset|login]

local pairs, ipairs, type, tostring, format = pairs, ipairs, type, tostring, string.format
local GetTime, gcinfo = GetTime, gcinfo

pfQuestPerf = {
  enabled = nil,
  installed = nil,
  stats = {},
  login = {},
  oneoff = {},
  since = GetTime(),
  alloc = 0,
}

local P = pfQuestPerf

-- millisecond clock: prefer the high resolution profiler clock
local clock
if type(debugprofilestop) == "function" then
  clock = debugprofilestop
else
  clock = function()
    return GetTime() * 1000
  end
end
P.clock = clock

-- record a login milestone (first occurrence only)
function P:Mark(name)
  if not self.login[name] then
    self.login[name] = GetTime()
    self.login.order = self.login.order or {}
    table.insert(self.login.order, name)
  end
end

-- record a one-off measurement (always on, e.g. name index build)
function P:OneOff(name, ms, detail)
  local o = self.oneoff[name]
  if not o then
    o = { n = 0, ms = 0, max = 0 }
    self.oneoff[name] = o
  end
  o.n = o.n + 1
  o.ms = o.ms + ms
  if ms > o.max then
    o.max = ms
  end
  if detail then
    o.detail = detail
  end
end

local function record(name, ms, kb, detail)
  local s = P.stats[name]
  if not s then
    s = { n = 0, ms = 0, max = 0, kb = 0 }
    P.stats[name] = s
  end
  s.n = s.n + 1
  s.ms = s.ms + ms
  if kb > 0 then
    s.kb = s.kb + kb
  end
  if ms > s.max then
    s.max = ms
    s.maxdetail = detail
  end
end

-- wrap a frame script (handlers take no arguments in 1.12, but pass a few
-- through for compatibility with later clients without allocating varargs)
local function WrapScript(frame, script, name)
  if not frame or not frame.GetScript then
    return
  end
  local fn = frame:GetScript(script)
  if not fn then
    return
  end
  frame:SetScript(script, function(a1, a2, a3, a4)
    if not P.enabled then
      return fn(a1, a2, a3, a4)
    end
    local g0, t0 = gcinfo(), clock()
    fn(a1, a2, a3, a4)
    record(name, clock() - t0, gcinfo() - g0)
  end)
end

-- wrap a method on a table, the first argument after self is kept as detail
local function WrapMethod(tbl, method, name)
  local fn = tbl and tbl[method]
  if type(fn) ~= "function" then
    return
  end
  tbl[method] = function(self, a1, a2, a3, a4, a5)
    if not P.enabled then
      return fn(self, a1, a2, a3, a4, a5)
    end
    local g0, t0 = gcinfo(), clock()
    local r1, r2, r3 = fn(self, a1, a2, a3, a4, a5)
    record(name, clock() - t0, gcinfo() - g0, a1)
    return r1, r2, r3
  end
end

function P:Install()
  if self.installed then
    return
  end
  self.installed = true

  -- handlers reported by PerfLog / watchdog
  WrapScript(pfMap, "OnUpdate", "map.lua OnUpdate")
  WrapScript(pfQuest, "OnUpdate", "quest.lua OnUpdate")
  WrapScript(pfQuest, "OnEvent", "quest.lua OnEvent")
  WrapScript(pfQuest.route, "OnUpdate", "route.lua OnUpdate")
  WrapScript(pfQuest.route and pfQuest.route.arrow, "OnUpdate", "route.lua arrow OnUpdate")
  WrapScript(pfQuestMapTracker, "OnUpdate", "tracker.lua OnUpdate")

  -- heavy functions called from those handlers
  WrapMethod(pfQuest, "UpdateQuestlog", "  UpdateQuestlog")
  WrapMethod(pfDatabase, "GetQuestIDs", "  GetQuestIDs")
  WrapMethod(pfDatabase, "SearchQuests", "  SearchQuests")
  WrapMethod(pfDatabase, "SearchQuestID", "  SearchQuestID")
  WrapMethod(pfMap, "UpdateNodes", "  UpdateNodes")
  WrapMethod(pfMap, "UpdateMinimap", "  UpdateMinimap")
end

-- global Lua allocation rate (all addons), sampled every frame while enabled
local sampler = CreateFrame("Frame")
sampler:Hide()
sampler:SetScript("OnUpdate", function()
  local g = gcinfo()
  if this.last and g > this.last then
    P.alloc = P.alloc + (g - this.last)
  end
  this.last = g
end)

function P:Reset()
  for k in pairs(self.stats) do
    self.stats[k] = nil
  end
  self.alloc = 0
  sampler.last = nil
  self.since = GetTime()
end

function P:SetEnabled(state)
  if state then
    self:Install()
    self:Reset()
    self.enabled = true
    sampler:Show()
  else
    self.enabled = nil
    sampler:Hide()
  end
  if pfQuest_config then
    pfQuest_config.perf = state and "1" or nil
  end
end

local function out(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|cffffffffQuest|cff33ffcc perf|r: " .. msg)
end

function P:ReportLogin()
  local order = self.login.order or {}
  local first = order[1] and self.login[order[1]]
  for _, name in ipairs(order) do
    out(format("login %-22s +%.2fs", name, self.login[name] - first))
  end
  for name, o in pairs(self.oneoff) do
    out(format("%s: %d call(s), total %.1f ms, max %.1f ms%s", name, o.n, o.ms, o.max,
      o.detail and (" (" .. tostring(o.detail) .. ")") or ""))
  end
end

function P:Report()
  local elapsed = GetTime() - self.since
  if elapsed <= 0 then
    elapsed = 1
  end
  out(format("%.0fs sampled, Lua memory %.1f MB, global alloc %.1f KB/s (all addons)",
    elapsed, gcinfo() / 1024, self.alloc / elapsed))

  -- sort by cost
  local keys = {}
  for name in pairs(self.stats) do
    table.insert(keys, name)
  end
  table.sort(keys, function(a, b)
    return self.stats[a].ms > self.stats[b].ms
  end)

  for _, name in ipairs(keys) do
    local s = self.stats[name]
    out(format("%-26s %.3f ms/s  n=%d  avg %.3f ms  max %.1f ms%s  alloc %.2f KB/s",
      name, s.ms / elapsed, s.n, s.ms / s.n, s.max,
      s.maxdetail and (" [" .. tostring(s.maxdetail) .. "]") or "", s.kb / elapsed))
  end

  if not keys[1] then
    out("no handler data (enable with /db perf on)")
  end
end

function P:Command(arg)
  if arg == "on" then
    self:SetEnabled(true)
    out("profiling enabled (handlers wrapped, data reset)")
  elseif arg == "off" then
    self:SetEnabled(nil)
    out("profiling disabled")
  elseif arg == "reset" then
    self:Reset()
    out("data reset")
  elseif arg == "login" then
    self:ReportLogin()
  elseif arg == "report" or self.enabled then
    self:Report()
    self:ReportLogin()
  else
    out("usage: /db perf on | off | report | reset | login")
    self:ReportLogin()
  end
end

-- login milestones and persisted enable state
P:Mark("files loading")
local events = CreateFrame("Frame")
events:RegisterEvent("VARIABLES_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
  P:Mark(event)
  if event == "PLAYER_LOGIN" and pfQuest_config and pfQuest_config.perf == "1" then
    P:SetEnabled(true)
  elseif event == "PLAYER_ENTERING_WORLD" then
    this:UnregisterAllEvents()
  end
end)
