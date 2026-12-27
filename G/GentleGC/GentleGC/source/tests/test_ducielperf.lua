-- Native telemetry, deferral ownership, diagnostics-only mode, and the option panel.
format = string.format
local now, combat = 1000, false
function GetTime() return now end
function UnitAffectingCombat() return combat end
function UnitIsAFK() return false end

local log, frames, controls = {}, {}, {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(log, msg) end }
SlashCmdList = {}
local panel
function InterfaceOptions_AddCategory(category) panel = category end
local function Noop() end
function CreateFrame(_, name)
  local f = { scripts = {}, RegisterEvent = Noop, UnregisterEvent = Noop,
    SetPoint = Noop, SetWidth = Noop, SetHeight = Noop, SetAutoFocus = Noop }
  function f:SetScript(key, fn) self.scripts[key] = fn end
  function f:SetText(value) self.text = value end
  function f:GetText() return self.text end
  function f:SetChecked(value) self.checked = value end
  function f:GetChecked() return self.checked end
  function f:CreateFontString() return { SetPoint = Noop, SetText = Noop } end
  table.insert(frames, f)
  if name then controls[name] = f end
  return f
end

local heap, threshold = 12000, 15000
local cycles, ms, freed, attempts, writes, deferred = 40, 500, 0, 0, 0, 0
local combatDefer, loading = true, true
function gcinfo() return heap, threshold end
local function NativeCycle(reclaim, duration)
  heap = heap - reclaim
  threshold = math.floor(heap * 1.25)
  cycles, ms, freed = cycles + 1, ms + duration, freed + reclaim * 1024
end
function DucielPerf_GetGCStats(stats)
  stats.totalFreed, stats.deferred = freed, deferred
  stats.loading, stats.loadOn = loading and 1 or 0, 1
  return cycles, ms
end
function DucielPerf_GCDefer() return combatDefer and 1 or nil end
function collectgarbage(value)
  if type(value) == "table" then error("expected number") end
  if value and value ~= 0 then
    writes, threshold = writes + 1, value
  else
    attempts = attempts + 1
    if loading then deferred = deferred + 1; threshold = heap + 8192
    else NativeCycle(0, 24) end
  end
end

local function Fire(name, addon)
  event, arg1 = name, addon
  frames[1].scripts.OnEvent()
end
local function Has(pattern)
  for _, line in ipairs(log) do if string.find(line, pattern) then return true end end
  return false
end
local function Check(name, ok)
  print((ok and "PASS " or "FAIL ") .. name)
  if not ok then failed = true end
end

dofile(arg[1])
Fire("ADDON_LOADED", "GentleGC")
local cmd = SlashCmdList.GENTLEGC
cmd("now")
Check("loading deferral prevents an explicit GentleGC collection", attempts == 0)
collectgarbage()
Check("an external deferred request is forwarded and not counted", attempts == 1 and cycles == 40)
loading = false

cmd("debug 2")
heap = heap - 100
cmd("status")
Check("a heap drop does not count as a collection", Has("DucielPerf: 0 collections") and not Has("collection by unknown addon"))

combat = true
Fire("PLAYER_REGEN_DISABLED")
Check("DucielPerf owns the combat threshold", writes == 0)
NativeCycle(300, 35)
NativeCycle(0, 15)
combat = false
Fire("PLAYER_REGEN_ENABLED")
cmd("now")
Check("GentleGC leaves combat-exit deferral to DucielPerf", attempts == 1 and writes == 0)
cmd("status")
Check("unwrapped native collections are counted in combat", Has("2 native unwrapped %(2 observed in combat%)"))

now = now + 6
cmd("now")
cmd("status")
Check("a completed zero-byte collection uses native timing", Has("session: 1 collections,.*avg 24ms") and Has("3 collections in 74%.0ms"))

combatDefer = false
combat = true
Fire("PLAYER_REGEN_DISABLED")
Check("GentleGC retains combat headroom when native deferral is off", writes == 1)
cmd("collect off")
Check("switching off restores a threshold that is still safely above the heap", writes == 2)
combat = false
Fire("PLAYER_REGEN_ENABLED")
Fire("PLAYER_ENTERING_WORLD")
cmd("now")
Check("diagnostics-only mode suppresses automatic and manual GentleGC collections", attempts == 2 and GentleGCDB.collectEnabled == false)
NativeCycle(0, 9)
cmd("status")
Check("diagnostics-only mode still counts native collections", Has("4 collections in 83%.0ms"))

cmd("hitch 100")
local hitch = frames[2].scripts.OnUpdate
hitch()
threshold = threshold + 512
now = now + 0.15
hitch()
Check("a threshold change alone does not make a hitch a GC hitch", Has("no garbage collection"))
NativeCycle(0, 114)
now = now + 0.15
hitch()
Check("a zero-byte native collection can still be reported in a hitch", Has("DucielPerf recorded 1 garbage collection%(s%) taking 114%.0ms"))

Check("ClassicAPI panel registered with all 12 numeric settings", panel and panel.name == "GentleGC" and controls.GentleGCOptionsField12)
local edit = controls.GentleGCOptionsField1
panel.refresh()
edit:SetText("45")
panel.cancel()
Check("Cancel discards options edits", GentleGCDB.minInterval == 30)
panel.refresh()
edit:SetText("45")
controls.GentleGCOptionsCollect:SetChecked(1)
panel.okay()
Check("Okay commits both numerical settings and scheduling", GentleGCDB.minInterval == 45 and GentleGCDB.collectEnabled)
panel.refresh()
panel.default()
panel.okay()
Check("Defaults use the same values as the slash commands", GentleGCDB.minInterval == 30)

os.exit(failed and 1 or 0)
