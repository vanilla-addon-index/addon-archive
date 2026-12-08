-- PerfLog report: text summary of one PerfLog log (boss fights, addons, GC, memory, hitches).
-- Not run by the game. Needs a Lua 5.0 or 5.1 interpreter:
--   lua perflog_report.lua <log> > report.txt
if not string.gfind then string.gfind = string.gmatch end
local path = arg[1]
local S, R, T, H, Y, M, X = {}, {}, {}, {}, {}, {}, {}
local G, P, K, Q, Z, V, N = {}, {}, {}, {}, {}, {}, {}
-- the player's own macros run through FrameXML's MacroEditBox: shown apart from the Blizzard UI
local MACROS = "Your macros"
local function ownerOf(id, key)
  local r = R[id]
  if not r then return "?" end
  if r.name == "MacroEditBox" and key == "EXECUTE_CHAT_LINE" then return MACROS end
  return r.owner
end
local function split(line)
  local f, n = {}, 0
  for v in string.gfind(line .. "\t", "([^\t]*)\t") do n = n + 1; f[n] = v end
  return f
end
for line in io.lines(path) do
  local c = string.sub(line, 1, 1)
  if string.sub(line, 2, 2) == "\t" then
    local f = split(line)
    if c == "T" then
      table.insert(T, { t = tonumber(f[2]), dur = tonumber(f[3]), frames = tonumber(f[4]), max = tonumber(f[5]),
        mem = tonumber(f[10]), alloc = tonumber(f[12]), gc = tonumber(f[13]), freed = tonumber(f[14]), lua = tonumber(f[15]),
        self = tonumber(f[16]), combat = f[17] == "1", loading = f[18] == "1", group = tonumber(f[19]), children = tonumber(f[20]), bg = tonumber(f[21] or 0) or 0,
        gcMs = tonumber(f[22] or 0) or 0 })
    elseif c == "H" then
      table.insert(H, { t = tonumber(f[2]), ms = tonumber(f[3]), lua = tonumber(f[4]), gc = f[6] == "1", freed = tonumber(f[7]),
        spikes = f[8], events = f[9], combat = f[10] == "1", allocTop = f[11], gcMs = tonumber(f[12] or "") , key = f[2] })
    elseif c == "Y" then
      local y = { frameMs = tonumber(f[3]), c = {} }
      for i = 4, table.getn(f) do
        local _, _, nm, ms, calls, kb = string.find(f[i], "^([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
        if nm then y.c[nm] = { ms = tonumber(ms), calls = tonumber(calls), kb = tonumber(kb) } end
      end
      Y[f[2]] = y
    elseif c == "M" then table.insert(M, { t = tonumber(f[2]), type = f[3], text = f[4] or "" })
    elseif c == "S" then S[f[2]] = f[3]
    elseif c == "R" then R[f[2]] = { owner = f[3], script = f[4], name = f[5] }
    elseif c == "G" then table.insert(G, { t = tonumber(f[2]), win = tonumber(f[3]), owner = f[4], kb = tonumber(f[5]) })
    elseif c == "P" then table.insert(P, { t = tonumber(f[2]), win = tonumber(f[3]), id = f[4], key = f[5], n = tonumber(f[6]), ms = tonumber(f[7]), max = tonumber(f[8]) })
    elseif c == "K" then table.insert(K, { t = tonumber(f[2]), owner = f[3], kb = tonumber(f[4]) })
    elseif c == "Q" then table.insert(Q, { t = tonumber(f[2]), win = tonumber(f[3]), owner = f[4], ms = tonumber(f[7]) })
    elseif c == "Z" then
      local z = {}
      for i = 2, 16 do z[i - 1] = tonumber(f[i]) or 0 end
      table.insert(Z, z)
    elseif c == "X" then X[f[2]] = f
    elseif c == "N" then
      -- group update coalescing per window (PerfLog >= 1.15.1, ducielperf >= 0.9.22)
      table.insert(N, { t = tonumber(f[2]), win = tonumber(f[3]), passed = tonumber(f[4]) or 0,
                        dropped = tonumber(f[5]) or 0, trailing = tonumber(f[6]) or 0 })
    elseif c == "V" then
      -- world render detail per window and combat state (PerfLog >= 1.15.0, ducielperf >= 0.9.17)
      local v = { t = tonumber(f[2]), win = tonumber(f[3]), combat = f[4] == "1", f = tonumber(f[5]) or 0,
                  maxM = tonumber(f[6]) or 0, maxW = tonumber(f[7]) or 0, c = {} }
      for i = 8, table.getn(f) do
        local _, _, nm, ms, calls, b = string.find(f[i], "^([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
        if nm then v.c[nm] = { ms = tonumber(ms), calls = tonumber(calls), b = tonumber(b) } end
      end
      table.insert(V, v)
    end

  end
end
local function fmt(...) return string.format(unpack(arg)) end
local function out(...) io.write(string.format(unpack(arg)), "\n") end
-- T rows: attach X
local DPN = { "fileRead", "decompress", "fileFind", "modelOpen", "modelProcess", "textureLoad", "textureDone", "packet", "gc",
  "uiUpdate", "uiOnUpdate", "uiLayout", "uiResize", "uiLayoutQueue", "uiRender", "uiBatch",
  "worldRender", "worldUpdate", "worldPlates", "uiDraw", "present",  -- world*, uiDraw, present: ducielperf >= 0.9.6 (0 before)
  -- damage numbers (ducielperf >= 0.9.11-0.9.13, PerfLog >= 1.14.0; 0 before)
  "ftPass", "ftUpdate", "ftRender", "ftSpawn", "ftRebuild", "ftLive", "ftLookup", "ftScale",
  "ftAlpha", "ftProject", "ftMove", "ftCapped", "ftPlace", "ftPlaceCheck", "ftMerged" }
for _, r in ipairs(T) do
  local x = X[fmt("%.3f", r.t)]
  if x then
    r.x = {}; r.xc = {}; r.xb = {}
    for i, nm in ipairs(DPN) do
      r.x[nm] = tonumber(x[5 + 3 * (i - 1)]) or 0; r.xc[nm] = tonumber(x[6 + 3 * (i - 1)]) or 0; r.xb[nm] = tonumber(x[7 + 3 * (i - 1)]) or 0
    end
  end
end
-- windows to keep: not mostly loading/bg
local function windowOK(t, w)
  local n, ld = 0, 0
  for _, r in ipairs(T) do if r.t > t - w and r.t <= t then n = n + 1; if r.loading or r.bg > 0.5 then ld = ld + 1 end end end
  return n > 0 and ld / n <= 0.5
end
-- fights
local fights, open = {}, nil
for _, m in ipairs(M) do
  if m.type == "boss_start" then open = { name = m.text, t0 = m.t }
  elseif (m.type == "boss_kill" or m.type == "boss_wipe") and open then
    open.t1 = m.t; open.res = m.type == "boss_kill" and "kill" or "wipe"
    -- ducielperf >= 0.7.0: collections deferred during the fight
    local _, _, d, c = string.find(m.text, "gcDeferred=(%d+) capHits=(%d+)")
    open.def, open.cap = d, c
    table.insert(fights, open); open = nil
  end
end
local WORLD_LOAD_KB = 20 * 1024
local function classify(h)
  local y = Y[h.key]
  -- a collection that ran early in the slow frame (before PerfLog's OnUpdate, e.g. the one
  -- ducielperf runs right after a fight) is missing from the H line; the Y counters have it
  if y and y.c.gc and y.c.gc.ms > (h.gcMs or 0) then h.gcMs = y.c.gc.ms end
  if h.gcMs and h.gcMs >= 0.3 * h.ms then return fmt("GC %.0fms", h.gcMs) end
  local sp = h.spikes ~= "-" and h.spikes or nil
  if sp then
    local _, _, id, key, ms = string.find(sp, "^([^|]+)|([^|]+)|([^;]+)")
    ms = tonumber(ms)
    if ms and ms >= 0.4 * h.ms then local r = R[id]; return fmt("Lua %s %s %s%.0fms", (string.gsub(ownerOf(id, key), " ", "_")), r and r.name or id, (r and r.script == "script") and "" or (key .. " "), ms) end
  end
  if h.lua >= 0.4 * h.ms then return fmt("Lua many %.0fms", h.lua) end
  if y then
    -- the world (or a big part of it) reloaded without a loading screen: teleport,
    -- summon, same-continent portal... same work as a loading screen, in one frame
    local fr = y.c.fileRead
    if fr and fr.kb >= WORLD_LOAD_KB and h.ms >= 500 then return fmt("engine world load %.0fms (%.0f MB read, no loading screen)", h.ms, fr.kb / 1024) end
    -- the packet counter includes a collection that ran while a packet was handled
    local gcms = y.c.gc and y.c.gc.ms or 0
    -- Prefer the most specific counter: uiRender contains worldRender and uiDraw,
    -- worldRender contains worldUpdate and worldPlates (ducielperf >= 0.9.6; worldPlates
    -- is the chat bubble position pass, not nameplates). The
    -- parents count only when no inner counter explains the hitch (older logs: uiRender).
    -- uiUpdate/uiOnUpdate contain the Lua OnUpdate scripts: not "engine". present = GPU
    -- wait (sync + Present): engine time.
    -- Counters nest (ducielperf): the most specific one that explains the hitch wins.
    -- tier = height in the nesting; a parent is only used when no part of it explains it.
    local PARENT = { uiRender = 7, worldRender = 6, worldUpdate = 5, wrScene = 5, ftPass = 4, wuMap = 4,
                     wmUpdate = 3, wrDoodads = 3, ftUpdate = 3,
                     wmAreas = 2, wmWmoGroups = 2, wmPass3 = 2, wmTail = 2, wrDoodadsWmo = 2, ftProject = 2 }
    for tier = 1, 7 do

      local best, bms = nil, 0
      for nm, v in pairs(y.c) do
        local vms = v.ms
        if nm == "packet" then vms = math.max(0, vms - gcms) end
        if nm ~= "gc" and nm ~= "uiUpdate" and nm ~= "uiOnUpdate" and (PARENT[nm] or 1) == tier and vms > bms then best, bms = nm, vms end
      end
      if best and bms >= 0.3 * h.ms then
        local raw = string.find(best, "^w[rum]%u") or best == "rosterCoalesced"
        if raw then return fmt("engine %s %.0fms (%d calls%s)", best, bms, y.c[best].calls, best == "wrM2Animate" and fmt(", %d models", y.c[best].kb) or "") end
        return fmt("engine %s %.0fms (%d, %.0fKB)", best == "present" and "present (GPU wait)" or best, bms, y.c[best].calls, y.c[best].kb)

      end
    end
    return "engine other (render?)"
  end
  return "not Lua"
end
local function range(t0, t1)
  local s = { dur = 0, frames = 0, worst = 0, alloc = 0, gc = 0, gcMs = 0, lua = 0, self = 0, disk = 0, pkt = 0, tex = 0, n = 0, gcMax = 0, world = 0, xf = 0 }
  for _, r in ipairs(T) do
    if r.t > t0 and r.t <= t1 and not r.loading and r.bg < 0.5 then
      s.n = s.n + 1; s.dur = s.dur + r.dur; s.frames = s.frames + r.frames
      if r.max > s.worst then s.worst = r.max end
      s.alloc = s.alloc + r.alloc; s.gc = s.gc + r.gc; s.gcMs = s.gcMs + r.gcMs; s.lua = s.lua + r.lua; s.self = s.self + r.self
      if r.x then s.disk = s.disk + r.x.fileRead; s.pkt = s.pkt + r.x.packet; s.tex = s.tex + r.x.textureLoad; s.world = s.world + r.x.worldRender; s.xf = s.xf + r.frames end
    end
  end
  return s
end
local function hitchesIn(t0, t1) local n = 0; for _, h in ipairs(H) do if h.t > t0 and h.t <= t1 then n = n + 1 end end; return n end
local function topOf(map, k, unit, dur)
  local l = {}
  for o, v in pairs(map) do table.insert(l, { o = o, v = v }) end
  table.sort(l, function(a, b) return a.v > b.v end)
  local s = {}
  for i = 1, math.min(k, table.getn(l)) do table.insert(s, fmt("%s %.1f%s", l[i].o, l[i].v / dur, unit)) end
  return table.concat(s, ", ")
end
local function addonG(t0, t1)
  local m = {}
  for _, g in ipairs(G) do if g.t > t0 + 0.002 and g.t <= t1 + 0.002 and g.win > 0 then m[g.owner] = (m[g.owner] or 0) + g.kb end end
  return m
end
local function addonP(t0, t1)
  local m = {}
  for _, p in ipairs(P) do if p.t > t0 + 0.002 and p.t <= t1 + 0.002 then local o = ownerOf(p.id, p.key); m[o] = (m[o] or 0) + p.ms end end
  for _, q in ipairs(Q) do if q.t > t0 + 0.002 and q.t <= t1 + 0.002 then m[q.owner] = (m[q.owner] or 0) + q.ms end end
  return m
end

-- ---------------------------------------------------------------- overall
local all = range(-1, 1e9)
out("== %s  (%s %s, PerfLog %s, ducielperf %s, strbuf %s, frameLevel %s)", path, S.char or "?", S.date or "?", S.addonVersion or "?", S.ducielperf or "?", S.strbuf or "?", S.frameLevel or "?")
out("played %.0f min, avg FPS %.1f, worst frame %.0f ms, %d hitches (>%s ms)", all.dur / 60, all.frames / all.dur, all.worst, table.getn(H), S.hitchMs or "60")
local cb = { dur = 0, frames = 0 }; local oc = { dur = 0, frames = 0 }
for _, r in ipairs(T) do if not r.loading and r.bg < 0.5 then local s = r.combat and cb or oc; s.dur = s.dur + r.dur; s.frames = s.frames + r.frames end end
out("FPS in combat %.1f (%.0f min), out of combat %.1f", cb.frames / math.max(cb.dur, 1), cb.dur / 60, oc.frames / math.max(oc.dur, 1))
out("Lua (handlers) %.1f ms/s, PerfLog self %.1f ms/s, allocation %.1f KB/s", all.lua / all.dur, all.self / all.dur, all.alloc / all.dur)
local gcl = {}
for _, r in ipairs(T) do if r.gc > 0 then table.insert(gcl, r.gcMs / r.gc) end end
table.sort(gcl)
out("GC: %d collections, %.0f ms total, median %.0f ms, max %.0f ms (per-tick avg)", all.gc, all.gcMs, gcl[math.ceil(table.getn(gcl) / 2)] or 0, gcl[table.getn(gcl)] or 0)
out("engine: disk reads %.0f ms total, server packets %.0f ms (includes the Lua handlers they trigger), texture loads %.0f ms", all.disk, all.pkt, all.tex)
-- UI work of the client (ducielperf >= 0.9.4), per frame, in and out of combat
do
  local UIK = { "uiUpdate", "uiOnUpdate", "uiLayout", "uiLayoutQueue", "uiRender", "uiBatch" }
  local WK = { "worldRender", "worldUpdate", "worldPlates", "uiDraw", "present" } -- ducielperf >= 0.9.6
  local acc = { [true] = { f = 0, ch = 0, n = 0 }, [false] = { f = 0, ch = 0, n = 0 } }
  for _, r in ipairs(T) do
    if r.x and r.x.uiRender and not r.loading and r.bg < 0.5 and (r.x.uiRender > 0 or r.x.uiUpdate > 0) then
      local a = acc[r.combat and true or false]
      a.f = a.f + r.frames; a.n = a.n + 1; a.ch = a.ch + (r.children or 0)
      for _, k in ipairs(UIK) do a[k] = (a[k] or 0) + r.x[k] end
      a.batchCalls = (a.batchCalls or 0) + (r.xc and r.xc.uiBatch or 0)
      for _, k in ipairs(WK) do a[k] = (a[k] or 0) + (r.x[k] or 0) end
    end
  end
  for _, c in ipairs({ true, false }) do
    local a = acc[c]
    if a.f > 0 then
      out("UI engine %s (%d ticks, ~%.0f plates): update %.2f ms/frame (OnUpdate %.2f, layout %.2f, layout queue %.2f), render %.2f ms/frame (batch rebuild %.2f, %.1f levels/frame)",
        c and "in combat" or "out of combat", a.n, a.ch / a.n, a.uiUpdate / a.f, a.uiOnUpdate / a.f, a.uiLayout / a.f, a.uiLayoutQueue / a.f,
        a.uiRender / a.f, a.uiBatch / a.f, a.batchCalls / a.f)
      if a.worldRender + a.uiDraw + a.present > 0 then
        out("   %s: world render %.2f ms/frame (world update %.2f, chat bubbles %.2f), UI draw %.2f ms/frame, present %.2f ms/frame (GPU wait)",
          c and "in combat" or "out of combat", a.worldRender / a.f, a.worldUpdate / a.f, a.worldPlates / a.f, a.uiDraw / a.f, a.present / a.f)
      end
    end
  end
end
-- floating damage numbers (ducielperf >= 0.9.11, PerfLog >= 1.14.0), in and out of combat
do
  local acc = { [true] = { f = 0, dur = 0 }, [false] = { f = 0, dur = 0 } }
  local K = { "ftPass", "ftUpdate", "ftRender", "ftProject", "ftPlace" }
  for _, r in ipairs(T) do
    if r.x and r.x.ftPass and not r.loading and r.bg < 0.5 then
      local a = acc[r.combat and true or false]
      a.f = a.f + r.frames; a.dur = a.dur + r.dur
      for _, k in ipairs(K) do a[k] = (a[k] or 0) + r.x[k] end
      a.live = (a.live or 0) + r.xc.ftLive
      a.created = (a.created or 0) + r.xb.ftSpawn
      a.merged = (a.merged or 0) + r.xc.ftMerged
      a.capped = (a.capped or 0) + r.xc.ftCapped
      a.worst = math.max(a.worst or 0, r.frames > 0 and r.x.ftPass / r.frames or 0)
    end
  end
  for _, c in ipairs({ true, false }) do
    local a = acc[c]
    if a.f > 0 and (a.ftPass > 0 or a.live > 0) then
      out("damage numbers %s: %.2f ms/frame (placement %.2f, screen projection %.2f, update %.2f, draw %.2f), %.1f alive, %.1f created/s, %.1f hits merged/s, %.1f capped/s, worst second %.2f ms/frame",
        c and "in combat" or "out of combat", a.ftPass / a.f, a.ftPlace / a.f, a.ftProject / a.f, a.ftUpdate / a.f, a.ftRender / a.f,
        a.live / a.f, a.created / math.max(a.dur, 1), a.merged / math.max(a.dur, 1), a.capped / math.max(a.dur, 1), a.worst)
    end
  end
  if S.dpSettings and S.dpSettings ~= "absent" then out("ducielperf settings at start: %s", S.dpSettings) end
  local ch = {}
  for _, m in ipairs(M) do if m.type == "dp_setting" then table.insert(ch, fmt("%.0fs %s", m.t, m.text)) end end
  if table.getn(ch) > 0 then out("ducielperf settings changed: %s", table.concat(ch, "; ")) end
end

-- ---------------------------------------------------------------- world render (V lines)
-- sum of V lines -> { f, maxM, maxW, ms[name], calls[name], b[name] }
local function wrSum(pred)
  local a = { f = 0, maxM = 0, maxW = 0, ms = {}, calls = {}, b = {}, n = 0 }
  for _, v in ipairs(V) do
    if pred(v) then
      a.n = a.n + 1; a.f = a.f + v.f
      if v.maxM > a.maxM then a.maxM = v.maxM end
      if v.maxW > a.maxW then a.maxW = v.maxW end
      for nm, c in pairs(v.c) do
        a.ms[nm] = (a.ms[nm] or 0) + c.ms; a.calls[nm] = (a.calls[nm] or 0) + c.calls; a.b[nm] = (a.b[nm] or 0) + c.b
      end
    end
  end
  return a
end
-- one line: where worldRender's time goes, ms per frame
local function wrText(a)
  if a.f <= 0 or not a.ms.worldRender then return nil end
  local function m(nm) return (a.ms[nm] or 0) / a.f end
  local wr, wu = m("worldRender"), m("worldUpdate")
  if not a.ms.wrScene then
    return fmt("world %.2f ms/frame (update %.2f); no scene detail (wr_counters off or ducielperf < 0.9.17)", wr, wu)
  end
  local parts = {
    { "M2 animate", m("wrM2Animate") }, { "M2 draw", m("wrModels") }, { "doodads", m("wrDoodads") },
    { "terrain", m("wrTerrain") }, { "WMO", m("wrWmo") }, { "liquid", m("wrLiquid") },
    { "effects", m("wrEffects") + m("wrParticulates") + m("wrWeather") }, { "scene prep", m("wrWorldPrep") },
    { "nameplates", m("wrNameplates") } }
  local sum, txt = 0, {}
  for _, p in ipairs(parts) do sum = sum + p[2]; table.insert(txt, fmt("%s %.2f", p[1], p[2])) end
  local upd = fmt("update %.2f", wu)
  if a.ms.wuUnits then
    upd = fmt("update %.2f (units %.2f, map %.2f%s)", wu, m("wuUnits"), m("wuMap"),
      a.ms.wmPass3 and fmt(", far-clip chunk pass %.2f", m("wmPass3")) or "")
  end
  local models = (a.b.wrM2Animate or 0) > 0 and fmt("; M2 models %.0f avg, %.0f busiest second", a.b.wrM2Animate / a.f, a.maxM) or ""
  return fmt("world %.2f ms/frame = %s + %s, rest %.2f%s; worst second %.2f ms/frame",
    wr, upd, table.concat(txt, ", "), math.max(0, wr - wu - sum), models, a.maxW)
end
if table.getn(V) > 0 then
  for _, c in ipairs({ true, false }) do
    local tx = wrText(wrSum(function(v) return v.combat == c end))
    if tx then out("world render %s: %s", c and "in combat" or "out of combat", tx) end
  end
end

-- group update coalescing (N lines, PerfLog >= 1.15.1, ducielperf >= 0.9.22)
if S.rosterCoalesce and S.rosterCoalesce ~= "absent" then
  local p, d, tr, worst = 0, 0, 0, nil
  for _, n in ipairs(N) do
    p = p + n.passed; d = d + n.dropped; tr = tr + n.trailing
    if not worst or n.dropped > worst.dropped then worst = n end
  end
  if table.getn(N) == 0 then
    out("group updates (rostercoalesce %s): none coalesced", S.rosterCoalesce)
  else
    out("group updates (rostercoalesce %s): %d dispatched first in frame, %d repeats dropped, %d end-of-frame re-dispatches (%d windows); busiest window: %d dropped in %.0f s ending at %.0f s",
      S.rosterCoalesce, p, d, tr, table.getn(N), worst.dropped, worst.win, worst.t)
  end
end

-- ---------------------------------------------------------------- GPU-bound stretches
-- Seconds where the frame mostly waits for the graphics card (present = GPU sync + Present,
-- ducielperf >= 0.9.6): present >= 25 ms per frame and >= 40% of the time. Runs of them
-- (gaps up to 2 s) lasting 5 s or more are one problem, not hundreds of hitches.
local GPU = {}
-- S date is the clock time at login, when the first T line starts (same base as the viewer)
local function clockAt(t)
  local _, _, hh, mm, ss = string.find(S.date or "", "(%d+):(%d+):(%d+)")
  if not hh then return fmt("%.0fs", t) end
  local start = T[1] and (T[1].t - T[1].dur) or 0
  local s = math.mod(math.floor(tonumber(hh) * 3600 + tonumber(mm) * 60 + tonumber(ss) + t - start + 0.5), 86400)
  return fmt("%02d:%02d:%02d", math.floor(s / 3600), math.floor(math.mod(s, 3600) / 60), math.mod(s, 60))
end
do
  local cur, miss = nil, 0
  local function close() if cur and cur.t1 - cur.t0 >= 5 then table.insert(GPU, cur) end; cur = nil end
  for _, r in ipairs(T) do
    local ok = r.x and not r.loading and r.bg < 0.5 and r.frames > 0 and r.dur > 0
    local hot = ok and r.x.present / r.frames >= 25 and r.x.present >= 0.4 * r.dur * 1000
    if hot then
      if not cur then cur = { t0 = r.t - r.dur, n = 0, frames = 0, dur = 0, present = 0, world = 0, combat = 0 } end
      cur.t1 = r.t; cur.n = cur.n + 1; cur.frames = cur.frames + r.frames; cur.dur = cur.dur + r.dur
      cur.present = cur.present + r.x.present; cur.world = cur.world + (r.x.worldRender or 0)
      if r.combat then cur.combat = cur.combat + 1 end
      miss = 0
    elseif cur then
      miss = miss + 1
      if miss > 2 or r.loading then close() end
    end
  end
  close()
end
function gpuStretchAt(t)
  for _, g in ipairs(GPU) do if t > g.t0 and t <= g.t1 + 0.5 then return g end end
  return nil
end
if table.getn(GPU) > 0 then
  out("\n== GPU-bound stretches (the frame waits for the graphics card; the game's own work is normal)")
  for _, g in ipairs(GPU) do
    local n = 0
    for _, h in ipairs(H) do if h.t > g.t0 and h.t <= g.t1 + 0.5 then n = n + 1 end end
    local fms = g.dur * 1000 / g.frames
    out("%s-%s (%.0f s, %s): %.1f FPS, GPU wait %.0f ms/frame, CPU work %.0f ms/frame (world render %.1f), %d hitches",
      clockAt(g.t0), clockAt(g.t1), g.t1 - g.t0,
      g.combat == g.n and "in combat" or g.combat == 0 and "out of combat" or fmt("in combat %d of %d s", g.combat, g.n),
      g.frames / g.dur, g.present / g.frames, math.max(0, fms - g.present / g.frames), g.world / g.frames, n)
  end
end

-- ---------------------------------------------------------------- fights

out("\n== boss fights")
out("%-28s %-5s %5s %5s %6s %4s %4s %6s %7s %6s %6s %6s  %s | %s", "boss", "res", "dur", "fps", "worst", "hit", "gc", "gcMs", "allocKB", "lua", "disk", "world", "top garbage KB/s", "top CPU ms/s")
for _, b in ipairs(fights) do
  local s = range(b.t0, b.t1)
  local d = math.max(b.t1 - b.t0, 0.001)
  out("%-28s %-5s %5.0f %5.1f %6.0f %4d %4d %6.0f %7.1f %6.1f %6.0f %6s  %s | %s", string.sub(b.name, 1, 28), b.res, d,
    s.dur > 0 and s.frames / s.dur or 0, s.worst, hitchesIn(b.t0, b.t1), s.gc, s.gcMs, s.alloc / math.max(s.dur, 1), s.lua / math.max(s.dur, 1), s.disk,
    s.xf > 0 and s.world > 0 and fmt("%.1f", s.world / s.xf) or "-",
    topOf(addonG(b.t0, b.t1), 3, "", d), topOf(addonP(b.t0, b.t1), 3, "", d) .. (b.def and fmt("  [GC deferred %s, cap hits %s]", b.def, b.cap) or ""))
end

-- world render per boss fight (V lines of the fight's windows, PerfLog >= 1.15.0)
if table.getn(V) > 0 and table.getn(fights) > 0 then
  out("\n== world render per boss fight (ms/frame)")
  for _, b in ipairs(fights) do
    local tx = wrText(wrSum(function(v) return v.t > b.t0 + 0.002 and v.t <= b.t1 + 0.002 end))
    if tx then out("%-28s %s", string.sub(b.name, 1, 28), tx) end
  end
end

-- ---------------------------------------------------------------- addons over the session

local okG, okP, gdur = {}, {}, 0
local seenW = {}
for _, g in ipairs(G) do
  if g.win > 0 and windowOK(g.t, g.win) then okG[g.owner] = (okG[g.owner] or 0) + g.kb; if not seenW[g.t] then seenW[g.t] = true; gdur = gdur + g.win end end
end
local seenP, pdur = {}, 0
for _, p in ipairs(P) do
  if p.win > 0 then local o = ownerOf(p.id, p.key); okP[o] = (okP[o] or 0) + p.ms; if not seenP[p.t] then seenP[p.t] = true; pdur = pdur + p.win end end
end
for _, q in ipairs(Q) do if q.win > 0 then okP[q.owner] = (okP[q.owner] or 0) + q.ms end end
-- PerfLog's own allocations by job (Z lines, PerfLog >= 1.9.0)
if table.getn(Z) > 0 then
  local z, dur = {}, 0
  for _, r in ipairs(Z) do
    if windowOK(r[1], r[2]) then dur = dur + r[2]; for i = 3, 15 do z[i] = (z[i] or 0) + r[i] end end
  end
  if dur > 0 then
    local outp = z[5] + z[6] + z[8] + z[9]
    local wrap = z[3] - outp - z[4] - z[7] - z[10] - z[11] - z[15]
    local last = Z[table.getn(Z)]
    out("\n== PerfLog's own allocations (KB/s): total %.1f = log output %.1f (flush %.1f, window dump %.1f, tick lines %.1f, hitch lines %.1f) + handler wrappers %.1f + scanner %.1f + per-frame %.1f + events %.1f + CreateFrame hook %.1f + frames of other addons charged to PerfLog %.1f; %d handlers, %d stat entries",
      z[3] / dur, outp / dur, z[5] / dur, z[6] / dur, z[8] / dur, z[9] / dur, wrap / dur, z[7] / dur, z[4] / dur,
      z[10] / dur, z[11] / dur, z[15] / dur, last[13], last[14])
  end
end
out("\n== garbage by addon (exact, KB/s over %.0f min): %s", gdur / 60, topOf(okG, 15, "", gdur))
out("== CPU by addon (handlers, ms/s): %s", topOf(okP, 12, "", pdur))
-- top handlers by garbage? (P kb not in this struct) -> top handlers by CPU
local hp = {}
for _, p in ipairs(P) do local r = R[p.id]; local k = (r and (r.owner .. " " .. r.name) or p.id) .. ((r and r.script == "script") and "" or (" " .. p.key)); hp[k] = (hp[k] or 0) + p.ms end
out("== top handlers (ms/s): %s", topOf(hp, 10, "", pdur))

-- ---------------------------------------------------------------- memory
-- PerfLog < 1.11.0: its K line includes the frame tables other addons create through its
-- CreateFrame hook (Z createApiKB, summed since load): take them out
local function versionLess(a, b)
  local _, _, a1, a2, a3 = string.find(a or "", "^(%d+)%.(%d+)%.?(%d*)")
  local _, _, b1, b2, b3 = string.find(b, "^(%d+)%.(%d+)%.?(%d*)")
  if not a1 then return false end
  a1, a2, a3, b1, b2, b3 = tonumber(a1), tonumber(a2), tonumber(a3) or 0, tonumber(b1), tonumber(b2), tonumber(b3) or 0
  if a1 ~= b1 then return a1 < b1 end
  if a2 ~= b2 then return a2 < b2 end
  return a3 < b3
end
local framesFixed = 0
if table.getn(Z) > 0 and versionLess(S.addonVersion, "1.11.0") then
  for _, k in ipairs(K) do
    if k.owner == "!!PerfLog" then
      local api = 0
      for _, z in ipairs(Z) do if z[1] <= k.t + 1 then api = api + z[15] end end
      -- the first Z line comes a few seconds after the first snapshot at login
      if api == 0 and Z[1][1] < 30 then api = Z[1][15] end
      k.kb = math.max(0, k.kb - api)
      framesFixed = api
    end
  end
end
if table.getn(K) > 0 then
  local times, by = {}, {}
  for _, k in ipairs(K) do times[k.t] = true; by[k.owner] = by[k.owner] or {}; table.insert(by[k.owner], k) end
  local tl = {}; for t in pairs(times) do table.insert(tl, t) end; table.sort(tl)
  local first, last = tl[1], tl[table.getn(tl)]
  local l, sf, sl = {}, 0, 0
  for o, ks in pairs(by) do
    local f, la = 0, 0
    for _, k in ipairs(ks) do if k.t == first then f = k.kb end; if k.t == last then la = k.kb end end
    sf, sl = sf + f, sl + la
    table.insert(l, { o = o, f = f, l = la })
  end
  table.sort(l, function(a, b) return a.l > b.l end)
  out("\n== memory: %d snapshots, addons %.1f MB -> %.1f MB", table.getn(tl), sf / 1024, sl / 1024)
  if framesFixed > 0 then out("   (!!PerfLog: %.1f MB of other addons' frames, created through its CreateFrame hook, left out)", framesFixed / 1024) end
  for i = 1, math.min(12, table.getn(l)) do out("   %-26s %7.1f MB -> %7.1f MB", l[i].o, l[i].f / 1024, l[i].l / 1024) end
  for _, m in ipairs(M) do if m.type == "mem" then out("   mem @%.0f: %s", m.t, m.text) end end
end

-- ---------------------------------------------------------------- hitches
local hs = {}
for _, h in ipairs(H) do table.insert(hs, h) end
table.sort(hs, function(a, b) return a.ms > b.ms end)
local cls = {}
for _, h in ipairs(H) do
  local c = classify(h); local k = string.gsub(c, " [%d.]+ms.*$", ""); k = string.gsub(k, "^Lua (%S+) .*$", "Lua %1")
  -- hitches inside a GPU-bound stretch are one problem, counted apart (see "GPU-bound stretches")
  if gpuStretchAt(h.t) then k = "in a GPU-bound stretch" end
  cls[k] = (cls[k] or 0) + 1
end
local cl = {}; for k, v in pairs(cls) do table.insert(cl, { k = k, v = v }) end; table.sort(cl, function(a, b) return a.v > b.v end)
local cs = {}; for i = 1, math.min(14, table.getn(cl)) do table.insert(cs, cl[i].k .. "=" .. cl[i].v) end
out("\n== hitch causes: %s", table.concat(cs, ", "))
out("== 25 worst hitches")
local function bossAt(t) for _, b in ipairs(fights) do if t >= b.t0 and t <= b.t1 then return b.name end end return "" end
for i = 1, math.min(25, table.getn(hs)) do
  local h = hs[i]
  out("  %8.1f %6.0fms lua %5.0f %s %-55s alloc[%s] %s", h.t, h.ms, h.lua, h.combat and "C" or " ", classify(h), string.sub(h.allocTop or "", 1, 60), bossAt(h.t))
end
-- freezes
for _, m in ipairs(M) do if m.type == "framelevel" then out("framelevel @%.0f %s", m.t, m.text) end end
out("\n== markers dp_freeze:")
for _, m in ipairs(M) do if m.type == "dp_freeze" then out("  %8.1f %s", m.t, m.text) end end
