-- Player school-specific absorbs. Presence is authoritative; capacity is an
-- estimate, and ambiguous combat-log attribution invalidates that estimate.
local PC = PriestCompanion
local tracker = PC.Modules.ShieldTracker
local M = {}
PC.Modules.SchoolAbsorbs = M
local frame = CreateFrame("Frame")
local states, listeners, pending = {}, {}, {}
local active, combatLog, elapsed = false, false, 0
local scratch = {}
local UpdateTicker
local specs, names = {}, {}
local function Define(school, name, ranks)
    names[name] = school
    for id, capacity in pairs(ranks) do
        specs[id] = { school = school, name = name, base = capacity }
    end
end
Define(4, "Fire Protection", { [7233]=1300, [17543]=2600 })
Define(16, "Frost Protection", { [7239]=1800, [17544]=2600 })
Define(8, "Nature Protection", { [7254]=1800, [17546]=2600 })
Define(32, "Shadow Protection", { [7242]=900, [17548]=2600 })
Define(64, "Arcane Protection", { [17549]=2600 })
Define(2, "Holy Protection", { [7245]=400, [17545]=2600 })
Define(4, "Fire Ward", { [543]=165, [8457]=290, [8458]=470, [10223]=675, [10225]=920 })
Define(16, "Frost Ward", { [6143]=165, [8461]=290, [8462]=470, [10177]=675, [28609]=920 })
Define(32, "Shadow Ward", { [6229]=290, [11739]=470, [11740]=675, [28610]=920 })
Define(4, "Fire Resistance", { [4057]=500 })
Define(16, "Frost Resistance", { [4077]=600 })
local schoolNames = { [2]="Holy", [4]="Fire", [8]="Nature", [16]="Frost", [32]="Shadow", [64]="Arcane" }
local function Notify()
    for _, callback in ipairs(listeners) do callback() end
end
local function SameSchool(mask, school)
    return type(mask) == "number" and math.mod(math.floor(mask / school), 2) == 1
end
local function Normalize(guid)
    if type(guid) ~= "string" then return end
    return string.gsub(string.gsub(string.lower(guid), "^0x", ""), "^0+", "")
end
local function IsPlayer(guid)
    local fn = UnitGUID or GetUnitGUID
    if type(fn) ~= "function" then return false end
    local ok, player = pcall(fn, "player")
    return ok and player and Normalize(guid) == Normalize(player)
end
-- Native tooltip fallback identifies names rather than guessing from shared icons.
local tooltip
local function BuffName(index)
    if not tooltip then
        tooltip = CreateFrame("GameTooltip", "PriestCompanionSchoolAbsorbTooltip", nil, "GameTooltipTemplate")
        tooltip:SetOwner(UIParent, "ANCHOR_NONE")
    end
    tooltip:ClearLines()
    tooltip:SetPlayerBuff(index)
    local line = getglobal("PriestCompanionSchoolAbsorbTooltipTextLeft1")
    local absorbs = false
    for i=2,10 do
        local textLine = getglobal("PriestCompanionSchoolAbsorbTooltipTextLeft" .. i)
        local text = textLine and textLine:GetText()
        if text and string.find(string.lower(text), "absorb", 1, true) then absorbs=true end
    end
    return absorbs and line and line:GetText()
end
local function Snapshot()
    local result, other = {}, false
    local function Add(id, name, icon, expiry, instance)
        if type(expiry) ~= "number" or expiry <= 0 then expiry=nil end
        local spec = specs[tonumber(id)]
        local school = spec and spec.school or (not id and names[name])
        if school then
            local key = tonumber(id) or name
            result[key] = { id=tonumber(id), name=spec and spec.name or name, school=school,
                icon=icon, expiresAt=expiry, instance=instance }
        elseif type(icon) == "string" then
            -- Existing tracker knows possible competing universal absorbs.
            local lower = string.lower(icon)
            if string.find(lower, "powerwordshield", 1, true)
            or string.find(lower, "spell_ice_lament", 1, true)
            or string.find(lower, "detectlesserinvisibility", 1, true)
            or string.find(lower, "sacrificialshield", 1, true)
            or string.find(lower, "inv_misc_shell_", 1, true) then other = true end
        end
    end
    if type(C_UnitAuras) == "table" and type(C_UnitAuras.GetBuffDataByIndex) == "function" then
        for i=1,64 do
            local ok, aura = pcall(C_UnitAuras.GetBuffDataByIndex, "player", i, nil, scratch)
            if not ok then ok, aura = pcall(C_UnitAuras.GetBuffDataByIndex, "player", i) end
            if not ok or (aura ~= nil and type(aura) ~= "table") then break end
            if not aura then return result, other end
            Add(aura.spellId, aura.name, aura.icon, aura.expirationTime, aura.auraInstanceID)
        end
        -- Discard a partial modern snapshot before trying native player buffs.
        result, other = {}, false
    end
    if type(GetPlayerBuff) ~= "function" or type(GetPlayerBuffTexture) ~= "function" then return nil end
    for i=0,31 do
        local index = GetPlayerBuff(i, "HELPFUL")
        if not index or index < 0 then break end
        local ok, name = pcall(BuffName, index)
        local seconds = type(GetPlayerBuffTimeLeft) == "function" and GetPlayerBuffTimeLeft(index)
        Add(nil, ok and name, GetPlayerBuffTexture(index),
            type(seconds) == "number" and seconds > 0 and (GetTime()+seconds) or nil)
    end
    return result, other
end
local otherAbsorb = false
local function Refresh()
    local now = GetTime()
    for id, observation in pairs(pending) do
        if observation.untilTime < now then pending[id]=nil end
    end
    local snapshot, other = Snapshot()
    if not snapshot then
        for _, row in pairs(states) do row.remaining=nil; row.reason="Aura data unavailable" end
        if UpdateTicker then UpdateTicker() end
        Notify(); return
    end
    otherAbsorb = other
    for key, row in pairs(snapshot) do
        local old = states[key]
        local fresh = not old or (row.instance and old.instance ~= row.instance)
            or (old.expiresAt and row.expiresAt and row.expiresAt > old.expiresAt+0.5)
        if old and not fresh then
            row.remaining, row.maximum, row.reason = old.remaining, old.maximum, old.reason
        else
            row.reason = "Capacity unknown (aura observed without its application)"
        end
        local observed = pending[row.id]
        if observed and observed.untilTime >= now and (fresh or observed.confirmed) then
            local spec = specs[row.id]
            row.maximum = spec.base
            if observed.uncertain then
                row.remaining = nil
                row.reason = "Absorption before aura confirmation; remaining unknown"
            else
                row.remaining = spec.base
                row.reason = "Base estimate; protection potion rolls and modifiers may differ"
            end
            pending[row.id] = nil
        end
    end
    for id, observation in pairs(pending) do if observation.untilTime < now then pending[id]=nil end end
    states = snapshot
    if UpdateTicker then UpdateTicker() end
    Notify()
end
local function Absorb(amount, school)
    if type(amount) ~= "number" or amount <= 0 then return end
    for id, observation in pairs(pending) do
        if SameSchool(school, specs[id].school) then observation.uncertain=true end
    end
    local count, candidate = 0, nil
    local universal = otherAbsorb or (type(tracker.GetState) == "function" and tracker.GetState().active)
    for _, row in pairs(states) do
        if SameSchool(school, row.school) then count=count+1; candidate=row end
    end
    if count == 1 and not universal then
        if candidate.remaining then
            candidate.remaining = math.max(0, candidate.remaining-amount)
            if candidate.remaining == 0 then
                candidate.remaining=nil; candidate.reason="Estimate exhausted; aura still present"
            end
        end
    elseif count > 0 then
        for _, row in pairs(states) do
            if SameSchool(school, row.school) then
                row.remaining=nil; row.reason="Multiple eligible absorbs; attribution unknown"
            end
        end
    end
    Notify()
end
local function HandleCombat()
    local d = { CombatLogGetCurrentEventInfo() }
    if not IsPlayer(d[8]) then return end
    local sub, id = d[2], tonumber(d[12])
    if (sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_REFRESH") and specs[id] then
        pending[id]={untilTime=GetTime()+1}
        Refresh()
    elseif sub == "SPELL_AURA_REMOVED" and specs[id] then
        states[id], pending[id] = nil, nil; UpdateTicker(); Notify()
    elseif sub == "SPELL_DISPEL" and specs[tonumber(d[15])] then
        states[tonumber(d[15])], pending[tonumber(d[15])] = nil, nil; UpdateTicker(); Notify()
    elseif type(sub) == "string" then
        local offset = sub == "SWING_DAMAGE" and 11 or (sub == "ENVIRONMENTAL_DAMAGE" and 12 or 14)
        if string.find(sub, "_DAMAGE$", 1) or sub == "DAMAGE_SHIELD" or sub == "DAMAGE_SPLIT" then
            Absorb(d[offset+6], d[offset+3])
        elseif string.find(sub, "_MISSED$", 1) then
            offset = sub == "SWING_MISSED" and 11 or 14
            if d[offset+1] == "ABSORB" then Absorb(d[offset+3], sub == "SWING_MISSED" and 1 or d[14]) end
        end
    end
end
local tickerRunning = false
UpdateTicker = function()
    local needed = active and next(pending) ~= nil
    if not needed and active then
        for _, row in pairs(states) do
            if row.expiresAt and row.expiresAt > GetTime() then needed=true;break end
        end
    end
    if needed == tickerRunning then return end
    tickerRunning=needed; elapsed=0
    if not needed then frame:SetScript("OnUpdate", nil);return end
    frame:SetScript("OnUpdate", function()
        elapsed=elapsed+(arg1 or 0)
        if elapsed < 0.2 then return end
        elapsed=0
        if next(pending) then Refresh()
        else
            for key, row in pairs(states) do
                if row.expiresAt and row.expiresAt <= GetTime() then states[key]=nil end
            end
            UpdateTicker();Notify()
        end
    end)
end
local function UpdateActivity()
    local enabled = tracker.GetOption("enabled") and tracker.GetOption("schoolAbsorbs")
    if enabled == active then return end
    active = enabled
    frame:UnregisterAllEvents(); frame:SetScript("OnUpdate", nil); tickerRunning=false
    states, pending, elapsed = {}, {}, 0
    if active then
        frame:RegisterEvent("PLAYER_AURAS_CHANGED")
        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        frame:RegisterEvent("PLAYER_DEAD")
        pcall(frame.RegisterEvent, frame, "UNIT_AURA")
        if PC.Capabilities.SupportsEvent("UNIT_AURA_DELTA", 11810) then
            pcall(frame.RegisterEvent, frame, "UNIT_AURA_DELTA")
        end
        if PC.Capabilities.classicAPISupported and type(CombatLogGetCurrentEventInfo) == "function" then
            combatLog = pcall(frame.RegisterEvent, frame, "COMBAT_LOG_EVENT_UNFILTERED")
        else combatLog=false end
        Refresh()
    else combatLog=false; UpdateTicker(); Notify() end
end
frame:SetScript("OnEvent", function()
    if not active then return end
    if (event == "UNIT_AURA" or event == "UNIT_AURA_DELTA") and arg1 ~= "player" then return end
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then HandleCombat()
    elseif event == "PLAYER_DEAD" then states, pending = {}, {}; UpdateTicker(); Notify()
    else
        if event == "PLAYER_ENTERING_WORLD" then states,pending={},{} end
        if event == "PLAYER_AURAS_CHANGED" or event == "UNIT_AURA" or event == "UNIT_AURA_DELTA" then
            for _, observation in pairs(pending) do observation.confirmed=true end
        end
        Refresh()
    end
end)
function M.AddListener(fn) table.insert(listeners, fn) end
function M.GetRows()
    local rows={}
    for _, row in pairs(states) do
        if not row.expiresAt or row.expiresAt > GetTime() then
            local copy={}
            for k,v in pairs(row) do copy[k]=v end
            copy.schoolName=schoolNames[row.school]
            copy.timeLeft=row.expiresAt and math.max(0,row.expiresAt-GetTime())
            table.insert(rows,copy)
        end
    end
    table.sort(rows,function(a,b)
        if a.school==b.school then return (a.id or 0)<(b.id or 0) end
        return a.school<b.school
    end)
    return rows
end
tracker.AddListener(UpdateActivity)
