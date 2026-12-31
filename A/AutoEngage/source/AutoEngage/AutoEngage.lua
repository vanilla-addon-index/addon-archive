-- AutoEngage (OctoVanilla 1.12.1 / Lua 5.0) by Tin
-- Press a chosen melee ability from your action bars:
--   * no live enemy targeted -> target the closest enemy (UnitXP_SP3 "nearestEnemy" if installed, otherwise Tab target)
--   * not auto-attacking     -> start auto-attack (never while stealthed or prowling, so openers still work)
-- then the ability goes off as normal. Works on your action bars and keybinds, including macros that /cast a ticked ability.
-- /ae opens a window to tick which abilities it works on.

local P = "|cffc79c6eAutoEngage|r: "
local function say(m) DEFAULT_CHAT_FRAME:AddMessage(P .. m) end

-- Melee abilities per class: always shown in the list for that class, learned or not (other spec, not yet trained).
-- Nothing is ticked by default. Add anything else with /ae add NAME.
local CLASS_MELEE = {
  WARRIOR = {"Heroic Strike", "Cleave", "Rend", "Hamstring", "Thunder Clap", "Overpower", "Revenge", "Sunder Armor",
    "Mortal Strike", "Bloodthirst", "Whirlwind", "Execute", "Slam", "Shield Bash", "Shield Slam", "Pummel",
    "Disarm", "Mocking Blow", "Concussion Blow", "Charge", "Intercept"},
  ROGUE = {"Sinister Strike", "Backstab", "Eviscerate", "Gouge", "Kick", "Hemorrhage", "Ghostly Strike", "Riposte",
    "Kidney Shot", "Expose Armor", "Rupture", "Garrote", "Ambush", "Cheap Shot"},
  PALADIN = {"Crusader Strike", "Holy Strike", "Judgement"},
  DRUID = {"Maul", "Swipe", "Claw", "Rake", "Shred", "Ferocious Bite", "Rip", "Bash", "Ravage", "Pounce",
    "Feral Charge", "Savage Bite"},
  HUNTER = {"Raptor Strike", "Mongoose Bite", "Wing Clip", "Counterattack"},
  SHAMAN = {"Stormstrike"},
}
local MELEE = {}   -- filled in for your class at login

local DB
local attacking = false
local nameCache = {}   -- action slot -> list of ability names it casts (false = empty / nothing usable)

local tip = CreateFrame("GameTooltip", "AutoEngageTip", nil, "GameTooltipTemplate")
tip:SetOwner(WorldFrame, "ANCHOR_NONE")

local function trim(t) return (string.gsub(t, "^%s*(.-)%s*$", "%1")) end

-- Spell names a macro casts: every /cast or /castsequence-free spell, plus #showtooltip.
-- Conditionals like [myrawpower:>=80] and "(Rank 3)" are stripped.
local function macroSpells(macroName)
  local idx = GetMacroIndexByName(macroName)
  if not idx or idx == 0 then return false end
  local _, _, body = GetMacroInfo(idx)
  if not body then return false end
  local list = {}
  for line in string.gfind(body .. "\n", "([^\n]*)\n") do
    local _, _, cmd, rest = string.find(line, "^%s*([/#]%a+)%s*(.*)$")
    cmd = cmd and string.lower(cmd)
    if cmd == "/cast" or cmd == "#showtooltip" then
      for rawpart in string.gfind(rest .. ";", "([^;]*);") do
        local part = string.gsub(rawpart, "%b[]", "")
        part = string.gsub(part, "%(.-%)", "")
        part = trim(part)
        if part ~= "" then table.insert(list, part) end
      end
    end
  end
  if table.getn(list) == 0 then return false end
  return list
end

local function slotName(slot)
  local c = nameCache[slot]
  if c ~= nil then return c end
  local result = false
  if HasAction(slot) then
    local macro = GetActionText(slot)            -- set only for macros
    if macro then
      result = macroSpells(macro)
    else
      tip:SetOwner(WorldFrame, "ANCHOR_NONE")
      tip:ClearLines()
      tip:SetAction(slot)
      local t = getglobal("AutoEngageTipTextLeft1")
      local txt = t and t:GetText()
      if txt and txt ~= "" then result = { txt } end
    end
  end
  nameCache[slot] = result
  return result
end

local function hasUnitXP()
  return type(UnitXP) == "function"
end

local function stealthed()
  local i = 1
  while true do
    local tex = UnitBuff("player", i)
    if not tex then return false end
    if string.find(tex, "Ability_Stealth") or string.find(tex, "Ability_Ambush") then return true end
    i = i + 1
  end
end

local function goodTarget()
  return UnitExists("target") and not UnitIsDead("target") and UnitCanAttack("player", "target")
end

-- ========= target marker: shows which mob AutoEngage just picked =========
-- Draws on that mob's nameplate (nameplates must be on). With SuperWoW the plate is matched by the mob's
-- exact ID; without it, by name plus the game's target-plate alpha.
local MARK_STYLES = { "arrow", "chevrons" }
local MARK_LABELS = { arrow = "Arrow", chevrons = "Chevrons" }
local mark = { active = false, guid = nil, name = nil, untilT = 0 }
local markFrame, markParts = nil, {}

local function solid(parent, layer)
  local t = parent:CreateTexture(nil, layer or "OVERLAY")
  t:SetTexture(1, 1, 1, 1)
  return t
end

local function partsFor(style)
  if markParts[style] then return markParts[style] end
  local p = {}
  if style == "arrow" then
    -- pixel arrow pointing down: shaft + 5 rows of head
    local rows = { {6, 7}, {6, 7}, {22, 4}, {16, 4}, {10, 4}, {5, 4} }
    local y = 0
    for i = 1, table.getn(rows) do
      local t = solid(markFrame)
      t:SetWidth(rows[i][1]); t:SetHeight(rows[i][2])
      t:SetPoint("TOP", markFrame, "TOP", 0, -y)
      y = y + rows[i][2]
      table.insert(p, t)
    end
  elseif style == "chevrons" then
    -- two ">>" on the left and two "<<" on the right, made of small squares
    for side = -1, 1, 2 do
      for c = 0, 1 do
        for k = -2, 2 do
          local t = solid(markFrame)
          t:SetWidth(3); t:SetHeight(3)
          local x = side * (7 + c * 6 + math.abs(k) * 2.5)
          t:SetPoint("CENTER", markFrame, side == -1 and "LEFT" or "RIGHT", x, k * 2.5)
          table.insert(p, t)
        end
      end
    end
  elseif style == "brackets" then
    local L, Wd = 12, 3
    local corners = { {"TOPLEFT", 1, 1}, {"TOPRIGHT", -1, 1}, {"BOTTOMLEFT", 1, -1}, {"BOTTOMRIGHT", -1, -1} }
    for i = 1, 4 do
      local pt, sx, sy = corners[i][1], corners[i][2], corners[i][3]
      local h = solid(markFrame); h:SetWidth(L); h:SetHeight(Wd)
      h:SetPoint(pt, markFrame, pt, -sx * 6, sy * 5)
      local v = solid(markFrame); v:SetWidth(Wd); v:SetHeight(L)
      v:SetPoint(pt, markFrame, pt, -sx * 6, sy * 5)
      table.insert(p, h); table.insert(p, v)
    end
  elseif style == "plate" then
    local fill = solid(markFrame, "BACKGROUND")
    fill:SetPoint("TOPLEFT", markFrame, "TOPLEFT", -3, 3)
    fill:SetPoint("BOTTOMRIGHT", markFrame, "BOTTOMRIGHT", 3, -3)
    fill.isFill = true
    table.insert(p, fill)
    local function edge(p1, x1, y1, p2, x2, y2, w, h)
      local e = solid(markFrame)
      e:SetPoint(p1, markFrame, p1, x1, y1)
      e:SetPoint(p2, markFrame, p2, x2, y2)
      if w then e:SetWidth(w) end
      if h then e:SetHeight(h) end
      table.insert(p, e)
    end
    edge("TOPLEFT", -3, 3, "TOPRIGHT", 3, 3, nil, 2)
    edge("BOTTOMLEFT", -3, -3, "BOTTOMRIGHT", 3, -3, nil, 2)
    edge("TOPLEFT", -3, 3, "BOTTOMLEFT", -3, -3, 2, nil)
    edge("TOPRIGHT", 3, 3, "BOTTOMRIGHT", 3, -3, 2, nil)
  end
  markParts[style] = p
  return p
end

-- In melee range? Uses an action slot holding one of your class's melee abilities (IsActionInRange),
-- falling back to the game's ~10 yard interact check. Returns nil when it can't tell.
local rangeSlot
-- These reach farther than a normal swing (or need no target), so they never decide "in range".
local NOT_MELEE_RANGE = {
  ["Charge"] = true, ["Intercept"] = true, ["Whirlwind"] = true, ["Thunder Clap"] = true,
  ["Feral Charge"] = true, ["Demoralizing Shout"] = true, ["Demoralizing Roar"] = true,
  ["Challenging Shout"] = true, ["Challenging Roar"] = true, ["Intimidating Shout"] = true,
  ["Piercing Howl"] = true, ["Blade Flurry"] = true, ["Consecration"] = true,
}

-- A plain (non-macro) action slot holding one of your class's single-target melee abilities.
local function findRangeSlot()
  local want = {}
  for _, n in ipairs(MELEE) do if not NOT_MELEE_RANGE[n] then want[n] = true end end
  for slot = 1, 120 do
    if HasAction(slot) and not GetActionText(slot) then
      local names = slotName(slot)
      if names and want[names[1]] then return slot end
    end
  end
  return false
end

-- UnitXP_SP3 measures the real melee distance (it accounts for both units' size).
local function unitXPMelee()
  if not hasUnitXP() then return nil end
  local ok, d = pcall(UnitXP, "distanceBetween", "player", "target", "meleeAutoAttack")
  if ok and type(d) == "number" then return d <= 5, d end
  return nil
end

-- Returns true / false / nil, plus a short note of how it decided (for /ae range).
local function inRange()
  if rangeSlot == nil then rangeSlot = findRangeSlot() end
  if rangeSlot then
    local r = IsActionInRange(rangeSlot)
    local n = slotName(rangeSlot)
    if r == 1 then return true, "slot " .. rangeSlot .. " (" .. (n and n[1] or "?") .. ") says in range"
    elseif r == 0 then return false, "slot " .. rangeSlot .. " (" .. (n and n[1] or "?") .. ") says out of range" end
  end
  local near, d = unitXPMelee()
  if near ~= nil then return near, string.format("UnitXP melee distance %.1f", d) end
  if CheckInteractDistance then
    return CheckInteractDistance("target", 3) and true or false, "fallback 10 yard check (no plain melee ability on bars)"
  end
  return nil, "can't tell"
end

local function showStyle(style)
  for st, parts in pairs(markParts) do
    for _, t in ipairs(parts) do if st == style then t:Show() else t:Hide() end end
  end
  local c = DB.markColor or { 0.25, 0.9, 1 }
  if DB.markRange ~= false and inRange() == false then c = DB.markFarColor or { 1, 0.25, 0.2 } end
  for _, t in ipairs(partsFor(style)) do
    t:SetVertexColor(c[1], c[2], c[3], t.isFill and 0.3 or 1)
    t:Show()
  end
end

-- Is this WorldFrame child a nameplate? pfUI and other plate addons blank out the original
-- border texture, so also accept an unnamed frame that holds a status bar (the health bar).
local function isPlate(f)
  if f.aePlate ~= nil then return f.aePlate end
  local yes = false
  if not f:GetName() then
    local regions = { f:GetRegions() }
    for i = 1, table.getn(regions) do
      local rg = regions[i]
      if rg and rg:GetObjectType() == "Texture" and rg:GetTexture() == "Interface\\Tooltips\\Nameplate-Border" then yes = true end
    end
    if not yes then
      local kids = { f:GetChildren() }
      for i = 1, table.getn(kids) do
        if kids[i]:GetObjectType() == "StatusBar" then yes = true end
      end
    end
  end
  if yes then f.aePlate = true end     -- only cache a yes; a plate can be caught before it's built
  return yes
end

local function plateName(f)
  local regions = { f:GetRegions() }
  for i = 1, table.getn(regions) do
    local rg = regions[i]
    if rg and rg:GetObjectType() == "FontString" then
      local t = rg:GetText()
      if t and not tonumber(t) then return t end
    end
  end
end

local function findPlate(report)
  local kids = { WorldFrame:GetChildren() }
  local nPlates, nGuid, fallback = 0, 0, nil
  for i = 1, table.getn(kids) do
    local f = kids[i]
    if f:IsVisible() then
      -- SuperWoW: a nameplate's GetName(1) returns its mob's ID, so no other check is needed
      if mark.guid then
        local ok, g = pcall(f.GetName, f, 1)
        if ok and type(g) == "string" and string.sub(g, 1, 2) == "0x" then
          nGuid = nGuid + 1
          if g == mark.guid then
            if report then say("marker: found plate by ID (" .. nGuid .. " ID plates seen)") end
            return f
          end
        end
      end
      if isPlate(f) then
        nPlates = nPlates + 1
        if plateName(f) == mark.name and f:GetAlpha() == 1 then fallback = fallback or f end
      end
    end
  end
  if report then
    say("marker: " .. table.getn(kids) .. " world frames, " .. nGuid .. " with IDs, " .. nPlates ..
      " plates, target ID " .. tostring(mark.guid) .. ", name match " .. (fallback and "yes" or "no"))
  end
  return fallback
end

local function hideMark()
  mark.active = false
  if markFrame then markFrame:Hide() end
end

local function startMark(persistent)
  if not DB.mark then return end
  mark.persistent = persistent
  local _, guid = UnitExists("target")
  mark.guid = (type(guid) == "string") and guid or nil
  mark.name = UnitName("target")
  mark.untilT = persistent and (GetTime() + 86400) or (GetTime() + (DB.markTime or 5))
  mark.active = true
  mark.reported = false
end

local markTicker = CreateFrame("Frame")
local markAcc = 0
markTicker:SetScript("OnUpdate", function()
  if not mark.active then return end
  markAcc = markAcc + arg1
  local now = GetTime()
  local stillOk
  if mark.persistent then stillOk = UnitExists("target") and not UnitIsDead("target")
  else stillOk = goodTarget() end
  if now > mark.untilT or not stillOk or UnitName("target") ~= mark.name then hideMark() return end
  if not markFrame then
    markFrame = CreateFrame("Frame", "AutoEngageMarker", UIParent)
    markFrame:SetFrameStrata("HIGH")
  end
  if markAcc > 0.05 then
    markAcc = 0
    local plate = findPlate(DB.debug and not mark.reported)
    mark.reported = true
    if not plate then markFrame:Hide() return end
    local style = MARK_LABELS[DB.markStyle or ""] and DB.markStyle or "arrow"
    markFrame:ClearAllPoints()
    local w = plate:GetWidth() or 100
    if style == "arrow" then
      markFrame:SetWidth(22); markFrame:SetHeight(26)
      markFrame:SetPoint("BOTTOM", plate, "TOP", 0, 6)
    else
      markFrame:SetWidth(math.max(w * 0.8, 60)); markFrame:SetHeight(14)
      markFrame:SetPoint("CENTER", plate, "CENTER", 0, -2)
    end
    markFrame.style = style
    markFrame.plate = plate
    showStyle(style)
    markFrame:Show()
  end
  -- motion: arrow bobs, chevrons and plate pulse
  if markFrame:IsShown() then
    if markFrame.style == "arrow" then
      if markFrame.plate then
        markFrame:ClearAllPoints()
        markFrame:SetPoint("BOTTOM", markFrame.plate, "TOP", 0, 6 + math.abs(math.sin(now * 5)) * 6)
      end
      markFrame:SetAlpha(1)
    elseif markFrame.style == "chevrons" or markFrame.style == "plate" then
      markFrame:SetAlpha(0.45 + 0.55 * math.abs(math.sin(now * 4)))
    else
      markFrame:SetAlpha(1)
    end
  end
end)

-- ========= kill order (raid marks) + lowest-health fallback: needs SuperWoW =========
-- SuperWoW adds unit tokens mark1..mark8 for mobs wearing raid icons, and lets a nameplate's
-- GetName(1) and most unit functions work with a mob's ID.
local MARK_NAMES = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local function hasSuperWoW() return SUPERWOW_VERSION ~= nil or (SetAutoloot ~= nil) end

local function goodUnit(u)
  return UnitExists(u) and not UnitIsDead(u) and UnitCanAttack("player", u)
end

local function killOrderTarget()
  for _, id in ipairs(DB.killOrder or {}) do
    if DB.killOn[id] then
      local u = "mark" .. id
      if goodUnit(u) then
        TargetUnit(u)
        if goodTarget() then return true end
      end
    end
  end
  return false
end

-- Among enemies within about 10 yards (the game's interact range), the lowest health % wins,
-- closest breaks ties. Reads enemies from visible nameplates, so nameplates must be on.
local function lowestHealthTarget()
  local kids = { WorldFrame:GetChildren() }
  local best, bestPct, bestDist
  for i = 1, table.getn(kids) do
    local f = kids[i]
    if f:IsVisible() then
      local ok, g = pcall(f.GetName, f, 1)
      if ok and type(g) == "string" and string.sub(g, 1, 2) == "0x" and goodUnit(g) then
        local near = CheckInteractDistance(g, 3)
        if near then
          local maxh = UnitHealthMax(g) or 0
          local pct = maxh > 0 and (UnitHealth(g) / maxh) or 1
          local dist = 0
          if hasUnitXP() then
            local ok2, d = pcall(UnitXP, "distanceBetween", "player", g)
            if ok2 and type(d) == "number" then dist = d end
          end
          if not best or pct < bestPct - 0.001 or (math.abs(pct - bestPct) <= 0.001 and dist < bestDist) then
            best, bestPct, bestDist = g, pct, dist
          end
        end
      end
    end
  end
  if best then
    TargetUnit(best)
    return goodTarget()
  end
  return false
end

-- ========= Training wheels: stop hitting when you're about to pull threat (reads TWThreat's server data) =========
-- What training wheels say when they stop you. One is picked at random each time.
TW_MESSAGES = {
  "Pulling threat isn't a DPS cooldown.",
  "Whoa there. That's the tank's mob, not your audition.",
  "Not today. The healer already has enough problems.",
  "Breathe. Big numbers mean nothing from the graveyard.",
  "Your repair bill thanks me.",
  "The meter says top DPS. The mob says next victim.",
  "Calm down, Leeroy.",
  "That mob was about to fall in love with you. I said no.",
  "Bold move. Wrong move. Stopped it.",
}

local threat = { danger = false, pct = 0, pull = 110, last = 0 }

local function parseThreat(msg)
  local s0 = string.find(msg, "TWTv4=", 1, true)
  if not s0 then return end
  local data = string.sub(msg, s0 + 6)
  local hash = string.find(data, "#", 1, true)
  if hash then data = string.sub(data, 1, hash - 1) end
  local me = UnitName("player")
  local tankThreat, myThreat, iAmTank, melee = 0, nil, false, true
  for entry in string.gfind(data .. ";", "([^;]*);") do
    local _, _, name, tank, thr, perc, mel = string.find(entry, "^([^:]*):([^:]*):([^:]*):([^:]*):([^:]*)")
    if name then
      thr = tonumber(thr) or 0
      if tank == "1" then tankThreat = thr end
      if name == me then myThreat = thr; iAmTank = (tank == "1"); melee = (mel == "1") end
    end
  end
  threat.last = GetTime()
  threat.pull = melee and 110 or 130
  if not myThreat or iAmTank or tankThreat <= 0 then
    threat.pct = 0
  else
    threat.pct = myThreat / tankThreat * 100
  end
end

local twOverride = false     -- held override key (Key Bindings > AutoEngage)

-- Hold this modifier while pressing an ability to let it through (WoW can't bind a bare modifier key)
local TW_KEYS = { "alt", "ctrl", "shift", "none" }
local TW_KEYNAMES = { alt = "Alt", ctrl = "Ctrl", shift = "Shift", none = "None" }
local function modHeld()
  local k = DB.twKey or "alt"
  if k == "alt" then return IsAltKeyDown()
  elseif k == "ctrl" then return IsControlKeyDown()
  elseif k == "shift" then return IsShiftKeyDown() end
  return false
end

local function inDanger()
  if not DB.fixStupid or twOverride or modHeld() then return false end
  if GetTime() - threat.last > 3 then return false end       -- no fresh threat data
  return threat.latched
end

-- Latch: engage at (pull - margin), and stay engaged until threat falls another 10% below that,
-- so it doesn't flicker on and off right at the line.
local function updateLatch()
  if not DB.fixStupid or GetTime() - threat.last > 3 then threat.latched = false return end
  local stop = threat.pull - (DB.fixMargin or 5)
  if threat.pct >= stop then threat.latched = true
  elseif threat.pct < stop - (DB.resumeGap or 10) then threat.latched = false end
end

local warnedAt = 0
local fixFrame = CreateFrame("Frame")
fixFrame:RegisterEvent("CHAT_MSG_ADDON")
fixFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
fixFrame:SetScript("OnEvent", function()
  if event == "CHAT_MSG_ADDON" then
    if arg2 and string.find(arg2, "TWTv4=", 1, true) then parseThreat(arg2) end
  else
    threat.pct = 0
    threat.latched = false
  end
end)
local fixAcc = 0
fixFrame:SetScript("OnUpdate", function()
  fixAcc = fixAcc + arg1
  if fixAcc < 0.1 then return end
  fixAcc = 0
  if not DB or not DB.enabled then return end
  updateLatch()
  local d = inDanger()
  if d and attacking then
    AttackTarget()                                           -- toggles auto-attack off
    attacking = false                                        -- don't toggle it back on next tick
  end
  if d and GetTime() - warnedAt > 3 then
    warnedAt = GetTime()
    local msgs = TW_MESSAGES
    local line = msgs[math.random(table.getn(msgs))]
    UIErrorsFrame:AddMessage("Training wheels: " .. line .. " (" .. math.floor(threat.pct + 0.5) .. "% threat)", 1, 0.2, 0.2, 1, 4)
    PlaySound("RaidWarning")
  end
  threat.danger = d
end)

-- Key bindings (Bindings.xml): hold to let everything through, or toggle training wheels
BINDING_HEADER_AUTOENGAGE = "AutoEngage"
BINDING_NAME_AUTOENGAGE_TW_OVERRIDE = "Training wheels: hold to override"
BINDING_NAME_AUTOENGAGE_TW_TOGGLE = "Training wheels: turn on/off"

function AutoEngage_TWOverride(state)
  twOverride = (state == "down")
  if twOverride and DB and DB.fixStupid then
    UIErrorsFrame:AddMessage("Training wheels off while held", 1, 0.8, 0.2, 1, 2)
  end
end

function AutoEngage_TWToggle()
  if not DB then return end
  DB.fixStupid = not DB.fixStupid
  say("Training wheels " .. (DB.fixStupid and "|cff00ff00on|r" or "|cffff4444off|r"))
  if AutoEngageOptFix then AutoEngageOptFix:SetChecked(DB.fixStupid) end
end

local function engage()
  local picked = false
  if DB.target and not goodTarget() then
    local done = false
    if DB.killOrderOn and hasSuperWoW() then
      done = killOrderTarget()
      if not done then done = lowestHealthTarget() end
    end
    if not done and DB.useUnitXP and hasUnitXP() then
      local ok, res = pcall(UnitXP, "target", "nearestEnemy")
      done = ok and goodTarget()
    end
    if not done then TargetNearestEnemy() end
    picked = goodTarget()
  end
  if picked and not DB.markAll then startMark() end
  if DB.attack and not attacking and goodTarget() and not stealthed() and not inDanger() then
    AttackTarget()
  end
end

local origUseAction = UseAction
UseAction = function(slot, checkCursor, onSelf)
  if DB and DB.enabled and slot then
    local names = slotName(slot)
    local hit = false
    if names then for _, n in ipairs(names) do if DB.on[n] then hit = true end end end
    if hit then
      local ok, err = pcall(engage)
      if not ok and DB.debug then say("error: " .. tostring(err)) end
      if inDanger() then return end        -- Training wheels: AutoEngage and your ticked abilities wait until threat drops
    end
  end
  return origUseAction(slot, checkCursor, onSelf)
end

-- ========= saved settings =========
local function setup()
  AutoEngageDB = AutoEngageDB or {}
  DB = AutoEngageDB
  if DB.enabled == nil then DB.enabled = true end
  if DB.target == nil then DB.target = true end
  if DB.attack == nil then DB.attack = true end
  if DB.useUnitXP == nil then DB.useUnitXP = true end
  if DB.mark == nil then DB.mark = true end
  DB.markStyle = DB.markStyle or "arrow"
  DB.markTime = DB.markTime or 5
  if not MARK_LABELS[DB.markStyle] then DB.markStyle = "arrow" end
  DB.killOrder = DB.killOrder or { 8, 7, 6, 5, 4, 3, 2, 1 }
  DB.killOn = DB.killOn or { [8] = true, [7] = true }
  if DB.fixStupid == nil then DB.fixStupid = false end
  DB.fixMargin = DB.fixMargin or 5
  DB.twKey = DB.twKey or "alt"
  DB.resumeGap = DB.resumeGap or 10
  DB.on = DB.on or {}
  DB.custom = DB.custom or {}
  DB.known = DB.known or {}
  local _, myClass = UnitClass("player")
  MELEE = CLASS_MELEE[myClass or ""] or {}
  if not DB.allOffV2 then DB.on = {}; DB.allOffV2 = true end   -- nothing ticked by default
  local i = 1
  while MELEE[i] do
    local n = MELEE[i]
    DB.known[n] = true
    i = i + 1
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("VARIABLES_LOADED")
f:RegisterEvent("PLAYER_ENTER_COMBAT")   -- auto-attack started
f:RegisterEvent("PLAYER_LEAVE_COMBAT")   -- auto-attack stopped
f:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterEvent("UPDATE_MACROS")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:SetScript("OnEvent", function()
  if event == "VARIABLES_LOADED" then
    setup()
    say("loaded" .. (hasUnitXP() and " (closest enemy via UnitXP)" or " (UnitXP not found: using Tab target)") .. ". /ae")
  elseif event == "PLAYER_TARGET_CHANGED" then
    if DB and DB.mark and DB.markAll then
      if UnitExists("target") and not UnitIsUnit("target", "player") then startMark(true) else hideMark() end
    end
  elseif event == "PLAYER_ENTER_COMBAT" then attacking = true
  elseif event == "PLAYER_LEAVE_COMBAT" then attacking = false
  elseif event == "ACTIONBAR_SLOT_CHANGED" and arg1 then nameCache[arg1] = nil; rangeSlot = nil
  elseif event == "SPELLS_CHANGED" then
    if AutoEngageFrame and AutoEngageFrame:IsShown() then AutoEngageFrame:Hide(); SlashCmdList["AUTOENGAGE"]("") end
  else nameCache = {}; rangeSlot = nil end
end)

-- IsPassiveSpell isn't in the plain 1.12 client (ClassicAPI adds it), so fall back to the tooltip.
local function isPassive(i)
  if IsPassiveSpell then return IsPassiveSpell(i, BOOKTYPE_SPELL) end
  tip:SetOwner(WorldFrame, "ANCHOR_NONE")
  tip:ClearLines()
  tip:SetSpell(i, BOOKTYPE_SPELL)
  for l = 1, 3 do
    for _, side in ipairs({"Left", "Right"}) do
      local fs = getglobal("AutoEngageTipText" .. side .. l)
      local t = fs and fs:GetText()
      if t == "Passive" then return true end
    end
  end
  return false
end

-- A spellbook spell counts as melee if its tooltip says "Melee Range".
local meleeCache = {}
local function isMeleeSpell(i)
  local name, rank = GetSpellName(i, BOOKTYPE_SPELL)
  local key = (name or "") .. (rank or "")
  if meleeCache[key] ~= nil then return meleeCache[key] end
  local found = false
  tip:SetOwner(WorldFrame, "ANCHOR_NONE")
  tip:ClearLines()
  tip:SetSpell(i, BOOKTYPE_SPELL)
  for l = 2, 4 do
    for _, side in ipairs({"Left", "Right"}) do
      local fs = getglobal("AutoEngageTipText" .. side .. l)
      local t = fs and fs:GetText()
      if t and string.find(t, "Melee Range") then found = true end
    end
  end
  meleeCache[key] = found
  return found
end

-- ========= ability list (spellbook + defaults + your adds) =========
local learned = {}
local function sortedNames()
  local seen, t = {}, {}
  learned = {}
  local function add(n) if n and not seen[n] then seen[n] = true; table.insert(t, n) end end
  local i = 1
  while true do
    local name = GetSpellName(i, BOOKTYPE_SPELL)
    if not name then break end
    learned[name] = true
    i = i + 1
  end
  for _, n in ipairs(MELEE) do add(n) end
  i = 1
  while true do
    local name = GetSpellName(i, BOOKTYPE_SPELL)
    if not name then break end
    if not isPassive(i) and (DB.showAll or DB.known[name] or DB.on[name] or isMeleeSpell(i)) then
      add(name)
    end
    i = i + 1
  end
  for n in pairs(DB.custom) do add(n) end
  table.sort(t)
  return t
end

local function findName(input)
  local low = string.lower(input)
  for _, n in ipairs(sortedNames()) do if string.lower(n) == low then return n end end
  for n in pairs(DB.known) do if string.lower(n) == low then return n end end
  return nil
end

local function onoff(v) return v and "|cff00ff00on|r" or "|cffff4444off|r" end

-- ========= window =========
local ROWH, ROWS_SHOWN, W = 20, 16, 330
local win, scroll, content
local rows = {}
local opts = {}

local function makeCheck(parent, name, label, x, y, onClick)
  local cb = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
  cb:SetWidth(24); cb:SetHeight(24)
  cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  getglobal(name .. "Text"):SetText(label)
  cb:SetScript("OnClick", onClick)
  return cb
end

-- Mouseover help: title in white, description wrapped in gold.
local function addTip(frame, title, text)
  if not frame then return end
  frame:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1)
    GameTooltip:AddLine(text, 1, 0.82, 0, 1)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function refreshOpts()
  opts.enabled:SetChecked(DB.enabled)
  opts.target:SetChecked(DB.target)
  opts.attack:SetChecked(DB.attack)
  opts.unitxp:SetChecked(DB.useUnitXP)
  opts.showAll:SetChecked(DB.showAll)
  opts.mark:SetChecked(DB.mark)
  for _, st in ipairs(MARK_STYLES) do opts["style_" .. st]:SetChecked(DB.markStyle == st) end
  opts.markAll:SetChecked(DB.markAll)
  opts.colorNear.paint(); opts.colorFar.paint()
  opts.killOrder:SetChecked(DB.killOrderOn)
  opts.fixStupid:SetChecked(DB.fixStupid)
  opts.twKey.showKey()
  opts.stopSlider:SetValue(110 - (DB.fixMargin or 5)); opts.stopSlider.update()
  opts.resumeSlider:SetValue(110 - (DB.fixMargin or 5) - (DB.resumeGap or 10)); opts.resumeSlider.update()
end

local function refreshList()
  local names = sortedNames()
  local n = table.getn(names)
  for i = 1, n do
    local row = rows[i]
    if not row then
      row = CreateFrame("CheckButton", "AutoEngageRow" .. i, content, "UICheckButtonTemplate")
      row:SetWidth(22); row:SetHeight(22)
      row:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -(i - 1) * ROWH)
      row:SetScript("OnClick", function()
        DB.on[this.spell] = this:GetChecked() and true or false
      end)
      addTip(row, "Ability", "Ticked: pressing this ability, from your bars or from a macro that casts it, auto-targets an enemy and starts auto-attack when you need it.")
      rows[i] = row
    end
    local name = names[i]
    row.spell = name
    local txt = getglobal(row:GetName() .. "Text")
    if learned[name] then txt:SetText(name); txt:SetTextColor(1, 1, 1)
    else txt:SetText(name .. "  (not learned)"); txt:SetTextColor(0.6, 0.6, 0.6) end
    row:SetChecked(DB.on[name])
    row:Show()
  end
  for i = n + 1, table.getn(rows) do rows[i]:Hide() end
  content:SetHeight(math.max(n * ROWH, 1))
  win.count:SetText(n .. " abilities  (tick the ones you want)")
end

local toggleKillWindow

-- ========= kill order window =========
local killWin
local killRows = {}

local function iconCoords(tex, id)
  local col = math.mod(id - 1, 4)
  local row = math.floor((id - 1) / 4)
  tex:SetTexCoord(col * 0.25, (col + 1) * 0.25, row * 0.25, (row + 1) * 0.25)
end

local function refreshKill()
  for i, id in ipairs(DB.killOrder) do
    local row = killRows[i]
    row.id = id
    iconCoords(row.icon, id)
    row.label:SetText(i .. ".  " .. MARK_NAMES[id])
    row.check:SetChecked(DB.killOn[id])
  end
end

local function moveMark(i, dir)
  local j = i + dir
  if j < 1 or j > 8 then return end
  DB.killOrder[i], DB.killOrder[j] = DB.killOrder[j], DB.killOrder[i]
  refreshKill()
end

local function buildKillWindow()
  killWin = CreateFrame("Frame", "AutoEngageKillFrame", UIParent)
  killWin:SetWidth(230); killWin:SetHeight(300)
  killWin:SetPoint("TOPLEFT", win, "TOPRIGHT", -4, 0)
  killWin:SetFrameStrata("DIALOG")
  killWin:SetBackdrop({bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
    insets = {left = 11, right = 12, top = 12, bottom = 11}})
  killWin:EnableMouse(true)
  table.insert(UISpecialFrames, "AutoEngageKillFrame")
  local title = killWin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", killWin, "TOP", 0, -16)
  title:SetText("Kill order")
  local close = CreateFrame("Button", "AutoEngageKillClose", killWin, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", killWin, "TOPRIGHT", -6, -6)
  for i = 1, 8 do
    local idx = i
    local y = -40 - (i - 1) * 28
    local row = {}
    row.check = CreateFrame("CheckButton", "AutoEngageKillCheck" .. i, killWin, "UICheckButtonTemplate")
    row.check:SetWidth(22); row.check:SetHeight(22)
    row.check:SetPoint("TOPLEFT", killWin, "TOPLEFT", 16, y)
    row.check:SetScript("OnClick", function() DB.killOn[killRows[idx].id] = this:GetChecked() and true or false end)
    row.icon = killWin:CreateTexture(nil, "ARTWORK")
    row.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    row.icon:SetWidth(18); row.icon:SetHeight(18)
    row.icon:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
    row.label = killWin:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    local up = CreateFrame("Button", "AutoEngageKillUp" .. i, killWin, "UIPanelButtonTemplate")
    up:SetWidth(26); up:SetHeight(20); up:SetText("^")
    up:SetPoint("TOPRIGHT", killWin, "TOPRIGHT", -46, y)
    up:SetScript("OnClick", function() moveMark(idx, -1) end)
    local dn = CreateFrame("Button", "AutoEngageKillDown" .. i, killWin, "UIPanelButtonTemplate")
    dn:SetWidth(26); dn:SetHeight(20); dn:SetText("v")
    dn:SetPoint("LEFT", up, "RIGHT", 2, 0)
    dn:SetScript("OnClick", function() moveMark(idx, 1) end)
    killRows[i] = row
  end
  local hint = killWin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOM", killWin, "BOTTOM", 0, 18)
  hint:SetText("Ticked marks, top first. Then lowest health nearby.")
  hint:SetWidth(200)
  killWin:Hide()
end

toggleKillWindow = function()
  if not killWin then buildKillWindow() end
  if killWin:IsShown() then killWin:Hide() else refreshKill(); killWin:Show() end
end

local function buildWindow()
  win = CreateFrame("Frame", "AutoEngageFrame", UIParent)
  win:SetWidth(W); win:SetHeight(406 + ROWS_SHOWN * ROWH)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  win:SetFrameStrata("DIALOG")
  win:SetBackdrop({bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
    insets = {left = 11, right = 12, top = 12, bottom = 11}})
  win:EnableMouse(true); win:SetMovable(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function() this:StartMoving() end)
  win:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
  table.insert(UISpecialFrames, "AutoEngageFrame")   -- Esc closes it

  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOP", win, "TOP", 0, -16)
  title:SetText("AutoEngage")

  local close = CreateFrame("Button", "AutoEngageClose", win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -6)

  opts.enabled = makeCheck(win, "AutoEngageOptEnabled", "Enabled", 18, -40, function() DB.enabled = this:GetChecked() and true or false end)
  opts.target = makeCheck(win, "AutoEngageOptTarget", "Auto-target enemy", 150, -40, function() DB.target = this:GetChecked() and true or false end)
  opts.attack = makeCheck(win, "AutoEngageOptAttack", "Start auto-attack", 18, -64, function() DB.attack = this:GetChecked() and true or false end)
  opts.unitxp = makeCheck(win, "AutoEngageOptUnitXP", hasUnitXP() and "Use UnitXP (closest)" or "Use UnitXP (not installed: Tab)", 150, -64,
    function() DB.useUnitXP = this:GetChecked() and true or false end)
  opts.showAll = makeCheck(win, "AutoEngageOptShowAll", "Show all my spells (not just melee)", 18, -88,
    function() DB.showAll = this:GetChecked() and true or false; refreshList() end)

  scroll = CreateFrame("ScrollFrame", "AutoEngageScroll", win, "UIPanelScrollFrameTemplate")
  opts.mark = makeCheck(win, "AutoEngageOptMark", "Target marker on (needs nameplates on)", 18, -112,
    function() DB.mark = this:GetChecked() and true or false; if not DB.mark then hideMark() end end)
  for i, st in ipairs(MARK_STYLES) do
    local style = st
    opts["style_" .. st] = makeCheck(win, "AutoEngageStyle" .. st, MARK_LABELS[st], 30 + (i - 1) * 100, -136, function()
      DB.markStyle = style; refreshOpts()
      if UnitExists("target") then startMark(DB.markAll) end   -- preview it on your current target
    end)
  end
  opts.markAll = makeCheck(win, "AutoEngageOptMarkAll", "Keep a marker on whatever I target", 30, -160, function()
    DB.markAll = this:GetChecked() and true or false
    if DB.markAll and UnitExists("target") then startMark(true) elseif not DB.markAll then hideMark() end
  end)

  -- marker colors: click a swatch to open the color picker
  local function swatch(key, default, label, x)
    local fs = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", win, "TOPLEFT", x, -190)
    fs:SetText(label)
    local b = CreateFrame("Button", "AutoEngageSwatch" .. key, win)
    b:SetWidth(18); b:SetHeight(18)
    b:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    local edge = b:CreateTexture(nil, "BACKGROUND"); edge:SetAllPoints(b); edge:SetTexture(0, 0, 0, 1)
    local tex = b:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2); tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    local function cur() return DB[key] or default end
    local function paint() local c = cur(); tex:SetTexture(c[1], c[2], c[3], 1) end
    b.paint = paint
    b:SetScript("OnClick", function()
      local c = cur()
      ColorPickerFrame.hasOpacity = false
      ColorPickerFrame.previousValues = { c[1], c[2], c[3] }
      ColorPickerFrame.func = function()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        DB[key] = { nr, ng, nb }; paint()
      end
      ColorPickerFrame.cancelFunc = function(prev)
        prev = prev or ColorPickerFrame.previousValues
        if prev then DB[key] = { prev[1], prev[2], prev[3] }; paint() end
      end
      ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
      ColorPickerFrame:Hide(); ColorPickerFrame:Show()
    end)
    paint()
    return b
  end
  opts.colorNear = swatch("markColor", { 0.25, 0.9, 1 }, "In range color", 30)
  opts.colorFar = swatch("markFarColor", { 1, 0.25, 0.2 }, "Out of range color", 170)

  -- kill order + Training wheels
  opts.killOrder = makeCheck(win, "AutoEngageOptKill", hasSuperWoW() and "Use kill order (raid marks)" or "Use kill order (needs SuperWoW)", 18, -214,
    function() DB.killOrderOn = this:GetChecked() and true or false end)
  local kb = CreateFrame("Button", "AutoEngageKillButton", win, "UIPanelButtonTemplate")
  kb:SetWidth(90); kb:SetHeight(20)
  kb:SetPoint("TOPRIGHT", win, "TOPRIGHT", -20, -216)
  kb:SetText("Set order...")
  kb:SetScript("OnClick", function() toggleKillWindow() end)
  opts.fixStupid = makeCheck(win, "AutoEngageOptFix", "Training wheels", 18, -238,
    function() DB.fixStupid = this:GetChecked() and true or false end)
  -- click, then press a key to bind "Training wheels: turn on/off" (right-click clears it)
  local keyBtn = CreateFrame("Button", "AutoEngageTWKey", win, "UIPanelButtonTemplate")
  keyBtn:SetWidth(130); keyBtn:SetHeight(20)
  keyBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -20, -240)
  keyBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local function showKey()
    local k = GetBindingKey("AUTOENGAGE_TW_TOGGLE")
    keyBtn:SetText(k and ("On/off key: " .. k) or "Set on/off key")
  end
  keyBtn.showKey = showKey
  local catcher = CreateFrame("Frame", "AutoEngageKeyCatcher", win)
  catcher:SetAllPoints(keyBtn)
  catcher:EnableKeyboard(false)
  catcher:SetScript("OnKeyDown", function()
    local key = arg1
    if key == "SHIFT" or key == "CTRL" or key == "ALT" or key == "LSHIFT" or key == "RSHIFT"
      or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then return end   -- wait for the real key
    if key ~= "ESCAPE" then
      local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
      local taken = GetBindingAction(combo)
      if taken and taken ~= "" and taken ~= "AUTOENGAGE_TW_TOGGLE" and catcher.confirm ~= combo then
        catcher.confirm = combo
        keyBtn:SetText(combo .. " is used. Again = replace")
        say(combo .. " is already bound to " .. (getglobal("BINDING_NAME_" .. taken) or taken) ..
          ". Press it again to replace that, or press a different key (Esc cancels).")
        return
      end
      catcher.confirm = nil
      catcher:EnableKeyboard(false)
      local old = GetBindingKey("AUTOENGAGE_TW_TOGGLE")
      if old then SetBinding(old) end
      SetBinding(combo, "AUTOENGAGE_TW_TOGGLE")
      SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1)
      say("training wheels on/off key: " .. combo)
    else
      catcher.confirm = nil
      catcher:EnableKeyboard(false)
    end
    showKey()
  end)
  keyBtn:SetScript("OnClick", function()
    if arg1 == "RightButton" then
      local old = GetBindingKey("AUTOENGAGE_TW_TOGGLE")
      if old then SetBinding(old); SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1); say("on/off key cleared") end
      showKey()
      return
    end
    this:SetText("Press a key... (Esc cancels)")
    catcher:EnableKeyboard(true)
  end)
  opts.twKey = keyBtn

  -- training wheels sliders
  local function slider(name, y, minV, maxV, getV, setV, label)
    local sl = CreateFrame("Slider", name, win, "OptionsSliderTemplate")
    sl:SetWidth(W - 60); sl:SetHeight(16)
    sl:SetPoint("TOPLEFT", win, "TOPLEFT", 30, y)
    sl:SetMinMaxValues(minV, maxV)
    sl:SetValueStep(1)
    getglobal(name .. "Low"):SetText(minV .. "%")
    getglobal(name .. "High"):SetText(maxV .. "%")
    sl.update = function()
      local v = getV()
      getglobal(name .. "Text"):SetText(label(v))
    end
    sl:SetScript("OnValueChanged", function()
      setV(math.floor(this:GetValue() + 0.5))
      this.update()
    end)
    return sl
  end
  -- shown as % of the tank's threat (melee scale; ranged pulls 20% later and is adjusted automatically)
  local pullNote = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pullNote:SetPoint("TOPLEFT", win, "TOPLEFT", 30, -264)
  pullNote:SetText("Melee pulls threat at 110%, ranged at 130%")
  opts.stopSlider = slider("AutoEngageStopSlider", -296, 70, 110,
    function() return 110 - (DB.fixMargin or 5) end,
    function(v) DB.fixMargin = 110 - v end,
    function(v) return "Stop at " .. v .. "% threat" end)
  opts.resumeSlider = slider("AutoEngageResumeSlider", -334, 50, 105,
    function() return 110 - (DB.fixMargin or 5) - (DB.resumeGap or 10) end,
    function(v)
      local stop = 110 - (DB.fixMargin or 5)
      if v >= stop then v = stop - 1 end
      DB.resumeGap = stop - v
    end,
    function(v) return "Resume at " .. v .. "% threat" end)
  opts.stopSlider:SetScript("OnValueChanged", function()
    local stop = math.floor(this:GetValue() + 0.5)
    local resumeAt = 110 - (DB.fixMargin or 5) - (DB.resumeGap or 10)
    DB.fixMargin = 110 - stop
    if resumeAt >= stop then resumeAt = stop - 1 end
    DB.resumeGap = stop - resumeAt
    this.update()
    opts.resumeSlider:SetValue(resumeAt); opts.resumeSlider.update()
  end)
  opts.resumeSlider:SetScript("OnValueChanged", function()
    local stop = 110 - (DB.fixMargin or 5)
    local v = math.floor(this:GetValue() + 0.5)
    if v >= stop then v = stop - 1; this:SetValue(v) end
    DB.resumeGap = stop - v
    this.update()
  end)

  scroll:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -372)
  scroll:SetWidth(W - 60); scroll:SetHeight(ROWS_SHOWN * ROWH)
  content = CreateFrame("Frame", "AutoEngageContent", scroll)
  content:SetWidth(W - 60); content:SetHeight(1)
  scroll:SetScrollChild(content)

  local function button(name, label, x, fn)
    local b = CreateFrame("Button", name, win, "UIPanelButtonTemplate")
    b:SetWidth(80); b:SetHeight(22)
    b:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", x, 16)
    b:SetText(label)
    b:SetScript("OnClick", fn)
  end
  button("AutoEngageAll", "All", 18, function() for _, n in ipairs(sortedNames()) do DB.on[n] = true end; refreshList() end)
  button("AutoEngageNone", "None", 102, function() for _, n in ipairs(sortedNames()) do DB.on[n] = false end; refreshList() end)

  -- mouseover help for every option
  addTip(opts.enabled, "Enabled", "Turns AutoEngage on or off completely.")
  addTip(opts.target, "Auto-target enemy", "When you press a ticked ability and have no living enemy targeted, AutoEngage picks one for you: your kill order marks first (if that's on), then the closest enemy.")
  addTip(opts.attack, "Start auto-attack", "When you press a ticked ability, AutoEngage starts your auto-attack on the target if it isn't already running. Skipped while you're stealthed or Training wheels is holding you back.")
  addTip(opts.unitxp, "Use UnitXP", "Picks the physically closest enemy using UnitXP_SP3. When this is off or UnitXP isn't installed, it uses the normal Tab target instead, which picks roughly whatever is in front of you.")
  addTip(opts.showAll, "Show all my spells", "Lists every spell in your spellbook below, not just melee abilities, so you can tick anything you want to trigger AutoEngage.")
  addTip(opts.mark, "Target marker", "Master switch for the nameplate marker. When this is on, a marker shows over the mob AutoEngage just targeted for you, for a few seconds, so you can see which one it picked in a crowd. The options below change its style, colors, and whether it stays on whatever you target.\n\nUntick it to turn all marking off. Enemy nameplates must be turned on (V key).")
  for _, st in ipairs(MARK_STYLES) do
    addTip(opts["style_" .. st], MARK_LABELS[st] .. " marker", "Marker style. Clicking it shows a preview on your current target.")
  end
  addTip(opts.markAll, "Keep a marker on whatever I target", "Shows the marker on anything you target, not just mobs AutoEngage picked, including when you click or Tab to it yourself. It stays for as long as that mob is your target.\n\nWhen this is off, the marker only shows for a few seconds after AutoEngage picks a mob.")
  addTip(opts.colorNear, "In range color", "Marker color when you're in melee range of the target. Click to change it.")
  addTip(opts.colorFar, "Out of range color", "Marker color when the target is out of melee range. Click to change it.")
  addTip(opts.killOrder, "Use kill order", "Needs SuperWoW. When AutoEngage picks a target, it goes for raid-marked mobs in your kill order first. If none of those are left, it picks the lowest-health enemy within about 10 yards, then the closest one.")
  addTip(kb, "Set order", "Choose which raid marks count and the order to kill them in.")
  addTip(opts.fixStupid, "Training wheels", "Needs TWThreat, with a tank in the group. When your threat gets close to pulling, it turns off your auto-attack, holds your ticked abilities, and gives you a warning. It lets you go again once your threat drops to the Resume level.\n\nHold Alt (or the key set with /ae twkey) to ignore it for a moment.")
  addTip(keyBtn, "On/off key", "Click, then press a key to bind turning Training wheels on and off. Right-click clears the key.")
  addTip(opts.stopSlider, "Stop at", "Training wheels stops you when your threat reaches this percent of the tank's. Melee pulls at 110%. Ranged pulls at 130%, which is adjusted for automatically.")
  addTip(opts.resumeSlider, "Resume at", "After stopping you, Training wheels lets you attack again once your threat falls to this percent.")
  addTip(getglobal("AutoEngageAll"), "All", "Ticks every ability in the list.")
  addTip(getglobal("AutoEngageNone"), "None", "Unticks every ability in the list.")

  win.count = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  win.count:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 20, 44)
  win:Hide()
end

local function toggleWindow()
  if not win then buildWindow() end
  if win:IsShown() then win:Hide(); if killWin then killWin:Hide() end return end
  refreshOpts(); refreshList(); win:Show()
end

-- ========= commands =========
SLASH_AUTOENGAGE1 = "/ae"
SLASH_AUTOENGAGE2 = "/autoengage"
SlashCmdList["AUTOENGAGE"] = function(msg)
  if not DB then setup() end
  msg = msg or ""
  local _, _, cmd, rest = string.find(msg, "^%s*(%S*)%s*(.-)%s*$")
  cmd = string.lower(cmd or "")
  rest = rest or ""
  if cmd == "" then toggleWindow() return end
  if cmd == "on" or cmd == "off" then
    DB.enabled = (cmd == "on"); say("AutoEngage " .. onoff(DB.enabled))
  elseif cmd == "toggle" and rest ~= "" then
    local n = findName(rest)
    if not n then say("not found: " .. rest .. ". Add it with /ae add " .. rest) return end
    DB.on[n] = not DB.on[n]; say(n .. " " .. onoff(DB.on[n]))
  elseif cmd == "add" and rest ~= "" then
    local n = findName(rest) or rest
    DB.custom[n] = true; DB.on[n] = true; say("added " .. n .. " " .. onoff(true) .. " (use the exact spell name)")
  elseif cmd == "remove" and rest ~= "" then
    local n = findName(rest)
    if n and DB.custom[n] then DB.custom[n] = nil; DB.on[n] = nil; say("removed " .. n)
    elseif n then DB.on[n] = false; say(n .. " " .. onoff(false))
    else say("not found: " .. rest) end
  elseif cmd == "list" then
    local on = {}
    for _, n in ipairs(sortedNames()) do if DB.on[n] then table.insert(on, n) end end
    say("|cff00ff00ON:|r " .. (table.getn(on) > 0 and table.concat(on, ", ") or "none"))
  elseif cmd == "marker" then
    DB.mark = not DB.mark; if not DB.mark then hideMark() end; say("target marker " .. onoff(DB.mark))
  elseif cmd == "style" and rest ~= "" then
    local st = string.lower(rest)
    if MARK_LABELS[st] then DB.markStyle = st; say("marker style: " .. MARK_LABELS[st]) else say("styles: arrow, chevrons") end
  elseif cmd == "killorder" then
    DB.killOrderOn = not DB.killOrderOn; say("kill order " .. onoff(DB.killOrderOn) .. (hasSuperWoW() and "" or " (needs SuperWoW)"))
  elseif cmd == "trainingwheels" or cmd == "tw" or cmd == "fixstupid" then
    DB.fixStupid = not DB.fixStupid; say("Training wheels " .. onoff(DB.fixStupid))
  elseif cmd == "twkey" and TW_KEYNAMES[string.lower(rest)] then
    DB.twKey = string.lower(rest); say("training wheels override key: " .. TW_KEYNAMES[DB.twKey])
  elseif cmd == "resume" and tonumber(rest) then
    DB.resumeGap = tonumber(rest); say("Training wheels release after threat drops " .. DB.resumeGap .. "% more")
  elseif cmd == "fixmargin" and tonumber(rest) then
    DB.fixMargin = tonumber(rest); say("Training wheels kick in " .. DB.fixMargin .. "% before pulling")
  elseif cmd == "threat" then
    say("threat: " .. math.floor(threat.pct + 0.5) .. "% of tank, pull at " .. threat.pull .. "%, data " ..
      (GetTime() - threat.last < 3 and "fresh" or "none/stale") .. ", danger " .. onoff(inDanger()))
  elseif cmd == "markall" then
    DB.markAll = not DB.markAll; say("mark every target " .. onoff(DB.markAll))
    if DB.markAll and UnitExists("target") then startMark(true) elseif not DB.markAll then hideMark() end
  elseif cmd == "markrange" then
    DB.markRange = (DB.markRange == false); say("out-of-range color " .. onoff(DB.markRange))
  elseif cmd == "markfarcolor" then
    local _, _, cr, cg, cb = string.find(rest, "([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)")
    if cr then DB.markFarColor = { tonumber(cr), tonumber(cg), tonumber(cb) }; say("out-of-range color set")
    else say("usage: /ae markfarcolor R G B (0 to 1 each)") end
  elseif cmd == "marktime" and tonumber(rest) then
    DB.markTime = tonumber(rest); say("marker shows for " .. DB.markTime .. " seconds")
  elseif cmd == "markcolor" then
    local _, _, cr, cg, cb = string.find(rest, "([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)")
    if cr then DB.markColor = { tonumber(cr), tonumber(cg), tonumber(cb) }; say("marker color set")
    else say("usage: /ae markcolor R G B (0 to 1 each, e.g. 1 0.2 0.2 for red)") end
  elseif cmd == "range" then
    rangeSlot = nil
    if not UnitExists("target") then say("target something first")
    else local r, how = inRange(); say("range: " .. (r == true and "IN" or r == false and "OUT" or "unknown") .. " - " .. (how or "")) end
  elseif cmd == "debug" then
    DB.debug = not DB.debug; say("debug " .. onoff(DB.debug))
  else
    say("/ae opens the window.  Also: /ae on | off | list | toggle NAME | add NAME | remove NAME")
    say("Kill order: /ae killorder   Training wheels: /ae tw | twkey alt|ctrl|shift|none | fixmargin N | threat")
    say("Marker: /ae marker (on/off) | style arrow|chevrons | markall | marktime SECONDS | markcolor R G B | markrange | markfarcolor R G B")
  end
  if win and win:IsShown() then refreshOpts(); refreshList() end
end
