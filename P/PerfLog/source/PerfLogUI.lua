--[[ PerfLog - in-game panel
  Minimap button: left-click opens the panel, right-click adds a "lag" marker to
  the log, drag moves it around the minimap.
  Panel: settings (same effect as the /perflog commands, saved) and a summary of
  the current session with the likely issues.
  Commands: /perflog ui (panel), /perflog minimap (show/hide the button).
  Nothing here runs while the panel is closed (no OnUpdate, no event).
]]

local format, tconcat, floor = string.format, table.concat, math.floor
local API = PerfLog_API
if not API then return end

local panel, button
local S = {}          -- reused by PerfLog_API.State
local lines = {}      -- summary text, reused

local function Color(c, s) return "|cff" .. c .. s .. "|r" end
local RED, YELLOW, GREEN, GREY, WHITE, GOLD = "ff5555", "ffd040", "40e040", "999999", "ffffff", "ffd100"

local function UICfg()
  if type(PerfLogConfig) ~= "table" then PerfLogConfig = {} end
  return PerfLogConfig
end

local function Clock(t)
  -- t = seconds since PerfLog loaded; shown as the time of day
  return date("%H:%M", time() - floor((S.up or 0) - t))
end

local function Owner(o)
  if o == "FrameXML" then return "Blizzard UI" end
  if o == "?" or o == "(unknown)" then return "unknown" end
  return o
end

------------------------------------------------------------------------
-- Session summary
------------------------------------------------------------------------
local function Add(s) lines[table.getn(lines) + 1] = s end

local function Issues(min)
  local n0 = table.getn(lines)
  if not S.enabled then Add(Color(RED, "- Logging is off: nothing is written to the log.")) end
  local hpm = S.hitches / min
  if S.hitches > 0 and hpm >= 0.5 then
    Add(Color(hpm >= 2 and RED or YELLOW, format("- %d hitches (%.1f per minute), worst frame %.0f ms.", S.hitches, hpm, S.worst)))
  end
  if S.gc > 0 and S.gcMs / S.gc >= 80 then
    Add(Color(YELLOW, format("- Each garbage collection freezes the game about %.0f ms (%d so far, Lua memory %.0f MB).",
      S.gcMs / S.gc, S.gc, S.mem / 1024)))
  end
  for i = 1, S.nhOwners do
    local e = S.hOwners[i]
    if e.v >= 3 then Add(Color(YELLOW, format("- %s caused %d hitches.", Owner(e.name), e.v))) end
  end
  local up = math.max(S.up, 1)
  for i = 1, S.ncpu do
    local e = S.cpu[i]
    if e.v / up >= 10 then Add(Color(YELLOW, format("- %s uses %.1f ms of CPU per second (%.1f%%).", Owner(e.name), e.v / up, e.v / up / 10))) end
  end
  if S.garbSec > 10 then
    for i = 1, S.ngarb do
      local e = S.garb[i]
      local kbs = e.v / 1024 / S.garbSec
      if kbs >= 20 then Add(Color(YELLOW, format("- %s creates %.0f KB of garbage per second.", Owner(e.name), kbs))) end
    end
  end
  if S.freezes > 0 then
    Add(Color(YELLOW, format("- %d freeze report(s) in Logs\\ducielperf_freezes.log.", S.freezes)))
  end
  if S.dll == "absent" then
    Add(Color(GREY, "- ducielperf not found: GC, garbage and engine figures are estimates."))
  else
    if S.gcExact and not S.gcDefer then Add(Color(GREY, "- GC deferral is off (gcdefer=1 in ducielperf.cfg): collections can hit during fights.")) end
    if not S.frameLevel then Add(Color(GREY, "- Fast frame raising is off (ducielperf 0.8.0+): opening panels can freeze the game.")) end
    if S.allocAvail and not S.allocOn then Add(Color(GREY, "- Exact allocations per addon are off.")) end
  end
  if table.getn(lines) == n0 then Add(Color(GREEN, "- Nothing worth worrying about so far.")) end
end

local function TopLine(label, list, n, div, unit)
  if n == 0 or div <= 0 then return end
  local parts = {}
  for i = 1, n do parts[i] = format("%s %.1f", Owner(list[i].name), list[i].v / div) end
  Add(Color(GOLD, label) .. " " .. tconcat(parts, ", ") .. " " .. unit)
end

local function SummaryText()
  API.State(S)
  for i = table.getn(lines), 1, -1 do lines[i] = nil end
  local dur = math.max(S.dur, 1)
  local min = dur / 60
  Add(Color(GOLD, "Issues"))
  Issues(min)
  Add(" ")
  Add(Color(GOLD, "This session") .. Color(GREY, format("  (%.0f min played, loading screens left out)", min)))
  Add(format("FPS %.1f on average, worst frame %.0f ms%s", S.frames / dur, S.worst,
    S.worst > 0 and (" at " .. Clock(S.worstT)) or ""))
  Add(format("Hitches over %d ms: %d (%.1f/min)", S.hitchMs, S.hitches, S.hitches / min))
  if S.hitches > 0 then
    Add(Color(GREY, format("   GC %d, one addon %d, many handlers %d, not Lua %d", S.hGC, S.hLua, S.hMany, S.hEng)))
  end
  if S.gc > 0 then
    Add(format("Garbage collections: %d, %.0f ms on average, %.0f ms longest%s", S.gc, S.gcMs / S.gc, S.gcMax,
      S.deferred > 0 and format(", %d postponed after fights", S.deferred) or ""))
  else
    Add("Garbage collections: none" .. (S.gcExact and "" or " seen (estimate)"))
  end
  Add(format("Addons: %.1f ms CPU/s, %.0f KB garbage/s, Lua memory %.1f MB", S.lua / dur, S.alloc / dur, S.mem / 1024))
  Add(Color(GREY, format("PerfLog itself: %.1f ms CPU/s", S.self / dur)))
  TopLine("CPU (ms/s):", S.cpu, S.ncpu, math.max(S.up, 1), "")
  TopLine("Garbage (KB/s):", S.garb, S.ngarb, S.garbSec * 1024, "")
  if S.nRecent > 0 then
    Add(" ")
    Add(Color(GOLD, "Last hitches"))
    for i = 1, S.nRecent do
      local r = S.recent[i]
      Add(format("%s  %4.0f ms  %s", Clock(r.t), r.ms, r.cause))
    end
  end
  Add(" ")
  Add(Color(GREY, format("v%s, log: %s%s", S.version, tostring(S.file),
    S.writeMode == "sv" and " (SavedVariables)" or "")))
  return tconcat(lines, "\n")
end

------------------------------------------------------------------------
-- Panel
------------------------------------------------------------------------
local checks, sliders = {}, {}

local function Tip(f, text)
  f:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText(this.tipTitle or "", 1, 1, 1)
    GameTooltip:AddLine(this.tipText or "", nil, nil, nil, 1)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.tipText = text
end

local function RefreshSettings()
  API.State(S)
  local cfg = API.cfg
  local avail = { alloc = S.allocAvail, frameStats = S.fsAvail, memSnap = S.memAvail }
  local value = { enabled = cfg.enabled, profile = S.profile, alloc = S.allocOn, frameStats = S.fsOn,
                  memSnap = cfg.memSnap, minimap = not UICfg().mmHide }
  for _, c in ipairs(checks) do
    c:SetChecked(value[c.key] and 1 or nil)
    local text = getglobal(c:GetName() .. "Text")
    if avail[c.key] == false then
      c:Disable(); text:SetTextColor(0.5, 0.5, 0.5)
    else
      c:Enable(); text:SetTextColor(1, 1, 1)
    end
  end
  for _, s in ipairs(sliders) do
    s.updating = true
    s:SetValue(cfg[s.key] or 0)
    s.updating = nil
    getglobal(s:GetName() .. "Text"):SetText(format(s.label, cfg[s.key] or 0))
  end
end

local function RefreshSummary()
  panel.summary:SetText(SummaryText())
end

local function MakeCheck(key, label, tip, y)
  local c = CreateFrame("CheckButton", "PerfLogPanelCheck_" .. key, panel, "UICheckButtonTemplate")
  c:SetWidth(24); c:SetHeight(24)
  c:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, y)
  getglobal(c:GetName() .. "Text"):SetText(label)
  c.key, c.tipTitle = key, label
  Tip(c, tip)
  c:SetScript("OnClick", function()
    local on = this:GetChecked() and true or false
    if this.key == "minimap" then
      UICfg().mmHide = not on
      if on then button:Show() else button:Hide() end
    else
      API.Set(this.key, on)
    end
    RefreshSettings()
    RefreshSummary()
  end)
  table.insert(checks, c)
end

local function MakeSlider(key, label, lo, hi, step, y, tip)
  local s = CreateFrame("Slider", "PerfLogPanelSlider_" .. key, panel, "OptionsSliderTemplate")
  s:SetWidth(220); s:SetHeight(16)
  s:SetPoint("TOPLEFT", panel, "TOPLEFT", 26, y)
  s:SetMinMaxValues(lo, hi)
  s:SetValueStep(step)
  getglobal(s:GetName() .. "Low"):SetText(lo)
  getglobal(s:GetName() .. "High"):SetText(hi)
  s.key, s.label, s.step, s.tipTitle = key, label, step, string.gsub(label, ":.*", "")
  Tip(s, tip)
  s:SetScript("OnValueChanged", function()
    if this.updating then return end
    local v = floor(this:GetValue() / this.step + 0.5) * this.step
    API.Set(this.key, v)
    getglobal(this:GetName() .. "Text"):SetText(format(this.label, API.cfg[this.key] or v))
  end)
  table.insert(sliders, s)
end

local function MakeButton(label, w, x, y, tip, fn)
  local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  b:SetWidth(w); b:SetHeight(22)
  b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
  b:SetText(label)
  b.tipTitle = label
  Tip(b, tip)
  b:SetScript("OnClick", fn)
  return b
end

local function Cmd(s) SlashCmdList["PERFLOG"](s) end

local function AddMarker()
  local text = panel.markBox:GetText()
  if not text or text == "" then text = "lag" end
  Cmd("mark " .. text)
  panel.markBox:ClearFocus()
  RefreshSummary()
end

local function CreatePanel()
  panel = CreateFrame("Frame", "PerfLogPanel", UIParent)
  panel:SetWidth(700); panel:SetHeight(470)
  panel:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  panel:SetFrameStrata("DIALOG")
  panel:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 } })
  panel:EnableMouse(true)
  panel:SetMovable(true)
  panel:SetClampedToScreen(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function() this:StartMoving() end)
  panel:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
  panel:Hide()
  table.insert(UISpecialFrames, "PerfLogPanel") -- Escape closes it

  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOP", panel, "TOP", 0, -18)
  title:SetText("PerfLog")
  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -6)

  local h = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  h:SetPoint("TOPLEFT", panel, "TOPLEFT", 22, -44)
  h:SetText("Settings")

  MakeCheck("enabled", "Write the log", "Write CustomData\\PerfLog_*.log. Off: nothing is recorded.", -62)
  MakeCheck("profile", "Profile addons", "CPU time, calls and garbage of every OnEvent/OnUpdate/OnShow/OnHide handler. Off is lighter; FPS, GC and hitches are still logged.", -86)
  MakeCheck("alloc", "Exact garbage per addon", "ducielperf allocation tracking: every Lua allocation charged to the addon that made it.", -110)
  MakeCheck("frameStats", "Engine counters", "ducielperf: disk reads, model and texture loads, network packets and GC time per second and per hitch.", -134)
  MakeCheck("memSnap", "Memory per addon at loading screens", "Lua memory held by each addon, measured at each loading screen (ClassicAPI). Takes ~100 ms, hidden by the loading screen.", -158)
  MakeCheck("minimap", "Minimap button", "Hide it here or with /perflog minimap; /perflog ui opens this panel.", -182)

  MakeSlider("hitchMs", "Hitch threshold: %d ms", 30, 200, 10, -228, "A frame longer than this is logged as a hitch with its likely cause.")
  MakeSlider("window", "Profile window: %d s", 10, 120, 5, -270, "How often the CPU and garbage of each handler are written to the log.")
  MakeSlider("pMinMs", "Summed below: %.2f ms", 0, 1, 0.05, -312, "Handlers costing less than this in a window are summed per addon instead of listed one by one (smaller log, less garbage).")

  local mb = CreateFrame("EditBox", "PerfLogPanelMarkBox", panel, "InputBoxTemplate")
  mb:SetWidth(120); mb:SetHeight(20)
  mb:SetPoint("TOPLEFT", panel, "TOPLEFT", 28, -350)
  mb:SetAutoFocus(false)
  mb:SetMaxLetters(60)
  mb:SetText("lag")
  mb:SetScript("OnEnterPressed", AddMarker)
  mb:SetScript("OnEscapePressed", function() this:ClearFocus() end)
  panel.markBox = mb
  MakeButton("Add marker", 110, 156, -349, "Adds this text to the log at the current time, to find the moment in the viewer.", AddMarker)
  MakeButton("Write log now", 110, 24, -380, "Writes the log to disk now (otherwise every 10 seconds).", function() Cmd("flush"); RefreshSummary() end)
  MakeButton("Memory per addon", 120, 140, -380, "Lua memory held by each addon after a collection, in chat and in the log. Freezes ~100 ms; not in combat.", function() Cmd("mem"); RefreshSummary() end)
  MakeButton("Top addons", 110, 24, -408, "Top 10 addons and handlers by CPU since login, in chat.", function() Cmd("top") end)
  MakeButton("Status", 120, 140, -408, "PerfLog status in chat.", function() Cmd("status") end)

  -- summary (right side)
  local sh = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  sh:SetPoint("TOPLEFT", panel, "TOPLEFT", 290, -44)
  sh:SetText("Session")
  local line = panel:CreateTexture(nil, "ARTWORK")
  line:SetTexture(1, 1, 1, 0.15)
  line:SetWidth(1); line:SetHeight(380)
  line:SetPoint("TOPLEFT", panel, "TOPLEFT", 276, -44)
  local s = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  s:SetPoint("TOPLEFT", panel, "TOPLEFT", 290, -64)
  s:SetWidth(385); s:SetHeight(380)
  s:SetJustifyH("LEFT"); s:SetJustifyV("TOP")
  panel.summary = s

  -- refresh the summary every 2 s while the panel is open
  panel.next = 0
  panel:SetScript("OnShow", function() RefreshSettings(); RefreshSummary(); this.next = GetTime() + 2 end)
  panel:SetScript("OnUpdate", function()
    local now = GetTime()
    if now >= this.next then this.next = now + 2; RefreshSummary() end
  end)
end

local function TogglePanel()
  if not panel then CreatePanel() end
  if panel:IsShown() then panel:Hide() else panel:Show() end
end

------------------------------------------------------------------------
-- Minimap button
------------------------------------------------------------------------
local function PlaceButton()
  local a = math.rad(UICfg().mmAngle or 200)
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
end

local function DragUpdate()
  local x, y = GetCursorPosition()
  local s = Minimap:GetEffectiveScale()
  local cx, cy = Minimap:GetCenter()
  UICfg().mmAngle = math.deg(math.atan2(y / s - cy, x / s - cx))
  PlaceButton()
end

local function CreateButton()
  button = CreateFrame("Button", "PerfLogMinimapButton", Minimap)
  button:SetWidth(31); button:SetHeight(31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = button:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
  icon:SetWidth(20); icon:SetHeight(20)
  icon:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -5)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetWidth(53); border:SetHeight(53)
  border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnClick", function()
    if arg1 == "RightButton" then
      Cmd("mark lag (minimap)")
    else
      TogglePanel()
    end
  end)
  button:SetScript("OnDragStart", function() this:SetScript("OnUpdate", DragUpdate) end)
  button:SetScript("OnDragStop", function() this:SetScript("OnUpdate", nil) end)
  button:SetScript("OnEnter", function()
    API.State(S)
    local dur = math.max(S.dur, 1)
    GameTooltip:SetOwner(this, "ANCHOR_LEFT")
    GameTooltip:SetText("PerfLog " .. S.version, 1, 1, 1)
    GameTooltip:AddLine(format("FPS %.1f, %d hitches, %d garbage collections", S.frames / dur, S.hitches, S.gc), 1, 0.82, 0)
    if not S.enabled then GameTooltip:AddLine("Logging is off", 1, 0.3, 0.3) end
    GameTooltip:AddLine("Left-click: settings and session summary", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Right-click: add a \"lag\" marker to the log", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Drag: move the button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  PlaceButton()
  if UICfg().mmHide then button:Hide() end
end

-- /perflog ui | config | minimap  (called by the slash handler in PerfLog.lua)
function PerfLogUI_Command(cmd)
  if cmd == "minimap" then
    if not button then CreateButton() end
    local c = UICfg()
    c.mmHide = not c.mmHide
    if c.mmHide then button:Hide() else button:Show() end
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99PerfLog|r minimap button " .. (c.mmHide and "hidden (/perflog minimap to show it)" or "shown"))
    if panel and panel:IsShown() then RefreshSettings() end
  else
    TogglePanel()
  end
end

-- the saved position is known once the SavedVariables are loaded
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
  this:UnregisterEvent("PLAYER_LOGIN")
  if not button then CreateButton() end
end)
