-- Actual aura cache, event routing and renderer code; Lua 5.0 mock client APIs.
local function loadIn(path, env)
    local f = assert(loadfile(path)) setfenv(f, env) f()
end
local function extract(path, first, after)
    local f = assert(io.open(path, "r")) local source = f:read("*a") f:close()
    local a = assert(string.find(source, first, 1, true))
    local b = assert(string.find(source, after, a + string.len(first), true))
    return string.sub(source, a, b - 1)
end
local function run(code, env)
    local f = assert(loadstring(code)) setfenv(f, env) f()
end
local function newEnvironment(instanceAPI, classic)
    local env = setmetatable({}, {__index = getfenv(0)})
    local calls = {slots = 0, positional = 0, instance = 0}
    env.rows = {
        {name = "Renew", spellId = 1, auraInstanceID = 101, isHelpful = true,
            icon = "renew", applications = 1, dispelName = "", duration = 20, expirationTime = 120, sourceUnit = "player"},
        {name = "Fortitude", spellId = 2, auraInstanceID = 102, isHelpful = true,
            icon = "fort", applications = 1, dispelName = "", duration = 60, expirationTime = 160},
        {name = "Curse", spellId = 3, auraInstanceID = 103, isHarmful = true,
            icon = "curse", applications = 1, dispelName = "Curse", duration = 30, expirationTime = 130, sourceUnit = "player"}
    }
    env.now = 100
    env.GetTime = function() return env.now end
    env.UnitName = function(unit) return unit end
    env.UnitIsUnit = function(a, b) return a == b and 1 or nil end
    env.UnitExists = function() return 1 end
    env.UnitIsVisible = function() return true end
    env.UnitIsPVP = function() return nil end
    env.UnitBuff = function() end
    env.UnitDebuff = function() end
    env.PTUtil = {
        IsSuperWowPresent = function() return false end,
        CanClientGetAuraIDs = function() return false end,
        IsClassicAPIActive = function(feature)
            return classic ~= false and (feature == "AuraSlots" or feature == "AuraDelta"
                or (feature == "AuraInstance" and instanceAPI ~= false))
        end,
        AllUnits = {}, AllRealUnits = {}, AllUnitsSet = {}, AllRealUnitsSet = {party1 = true},
        IsReallyInInstance = function() return false end,
        GetDistanceTo = function() return 20 end, IsInSight = function() return true end,
        ClearTable = function(t) for k in pairs(t) do t[k] = nil end end,
        MarkSpellCostCacheDirty = function() end
    }
    env.PTUtil.SetEnvironment = function(t)
        setmetatable(t, {__index = env}) setfenv(2, t)
    end
    env.Puppeteer = {StartTiming = function() end, EndTiming = function() end}
    env.PuppeteerSettings = {TrackedHealingBuffs = {}, TrackedHealingDebuffs = {},
        ImportantDebuffs = {}, IgnoredDispellableDebuffs = {}}
    env.C_UnitAuras = {}
    env.C_UnitAuras.GetAuraSlots = function(unit, filter, maxSlots, token, buf)
        calls.slots = calls.slots + 1
        local n = 0
        for slot, row in ipairs(env.rows) do
            if (filter == "HELPFUL" and row.isHelpful) or (filter == "HARMFUL" and row.isHarmful) then
                n = n + 1 buf[n] = slot
            end
        end
        return nil, n
    end
    env.C_UnitAuras.UnitAuraBySlot = function(unit, slot)
        calls.positional = calls.positional + 1
        local r = env.rows[slot]
        return r.name, r.icon, r.applications, r.dispelName, r.duration, r.expirationTime,
            r.sourceUnit, nil, nil, r.spellId
    end
    local firstBuffer
    env.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id, buf)
        calls.instance = calls.instance + 1
        if firstBuffer then assert(firstBuffer == buf) else firstBuffer = buf end
        for _, row in ipairs(env.rows) do
            if row.auraInstanceID == id then
                for k in pairs(buf) do buf[k] = nil end
                for k, v in pairs(row) do buf[k] = v end
                return buf
            end
        end
    end
    loadIn("libs/Pool.lua", env)
    loadIn("libs/PTUnit.lua", env)
    env.PTUnit.ApplyClassicAPIOptions()
    local cache = env.PTUnit:New("party1")
    return env, cache, calls
end

do
    local env, cache, calls = newEnvironment()
    assert(calls.slots == 2 and calls.positional == 3)
    local renew, fort = cache.Buffs[1], cache.Buffs[2]
    local oldFortTime = fort.time
    env.rows[1].applications = 3
    env.rows[1].expirationTime = 125
    assert(cache:RefreshClassicAuras({101}))
    assert(calls.slots == 2 and calls.positional == 3 and calls.instance == 1)
    assert(renew.stacks == 3 and renew.time.endTime == 125)
    assert(cache.UpdatedAuras[renew] and not cache.UpdatedAuras[fort])
    assert(fort.time == oldFortTime and fort.time.endTime == 160)
    assert(cache.AuraInstances[101] == renew and not cache.AuraSortChanged)
    env.rows[1].sourceUnit = nil
    assert(cache:RefreshClassicAuras({101}) and renew.time.owner == nil)
    env.rows[3].expirationTime = 140
    assert(cache:RefreshClassicAuras({103}) and cache.AuraSortChanged)
    env.rows[3].applications = 2
    assert(cache:RefreshClassicAuras({103}) and not cache.AuraSortChanged)
    env.rows[3].sourceUnit = "party2"
    assert(cache:RefreshClassicAuras({103}) and cache.AuraSortChanged)
    assert(cache:RefreshClassicAuras({}) and not next(cache.UpdatedAuras))
    assert(not cache:RefreshClassicAuras(nil))
    assert(not cache:RefreshClassicAuras({999}))

    -- Loss of native timing falls back through a full scan to the tracked time.
    local tracked = {startTime = 90, duration = 40, endTime = 130, owner = "player"}
    cache.AuraTimes = {[1] = {player = tracked}}
    env.rows[1].duration = 0 env.rows[1].expirationTime = 0
    assert(not cache:RefreshClassicAuras({101}))
    cache:UpdateAuras()
    assert(cache.Buffs[1].time == tracked and not next(cache.AuraInstances))
    cache.AuraTimes = {}
    cache:UpdateAuras()
    assert(cache.Buffs[1].time == nil)
    env.rows[1].applications = 5
    local beforeSlots = calls.slots
    assert(cache:RefreshClassicAuras({101}) and cache.Buffs[1].stacks == 5)
    assert(calls.slots == beforeSlots) -- An aura which never had a timer needs no full scan.

    -- Duplicate spell IDs must not silently assign a delta to the wrong caster.
    env.rows[2].spellId = 1
    env.rows[1].duration = 20 env.rows[1].expirationTime = 125
    cache:UpdateAuras()
    assert(cache.AuraSpellEntries[1] == false)
    assert(not cache:RefreshClassicAuras({101}))
    env.rows[2].spellId = 2
    cache:UpdateAuras()
    assert(cache:RefreshClassicAuras({101}))
    env.rows[1].auraInstanceID = 201
    assert(not cache:RefreshClassicAuras({201})) -- Removed/replaced identity needs a scan.
    cache:UpdateAuras()
    assert(cache:RefreshClassicAuras({201}))
    env.rows[1].icon = "changed"
    assert(not cache:RefreshClassicAuras({201}))
    cache:UpdateAuras()
    env.rows[1].isHelpful = nil env.rows[1].isHarmful = true
    assert(not cache:RefreshClassicAuras({201}))
    cache:UpdateAuras()
    assert(table.getn(cache.Debuffs) == 2)
end
print("PASS: one changed-ID read, buffer reuse, source clearing, sort keys, duplicates and full-scan fallbacks")

do
    local env, cache, calls = newEnvironment(false)
    assert(not cache:RefreshClassicAuras({101}) and calls.instance == 0)
    cache:UpdateAuras()
    assert(table.getn(cache.Buffs) == 2)
    env, cache, calls = newEnvironment(true, false)
    assert(not cache:RefreshClassicAuras({101}) and calls.instance == 0 and calls.slots == 0)
    assert(cache.AuraInstances == nil and cache.UpdatedAuras == nil)
    -- A callable API which ignores its buffer must not stay on the allocating path.
    env, cache, calls = newEnvironment()
    env.C_UnitAuras.GetAuraDataByAuraInstanceID = function() return {} end
    env.PTUnit.ApplyClassicAPIOptions()
    assert(not cache:RefreshClassicAuras({101}))
    assert(not cache:RefreshClassicAuras({101}))
end
print("PASS: older ClassicAPI, disabled ClassicAPI, unsupported fill-form fallback")

do
    local env, cache = newEnvironment()
    env.rows[4] = {name = "Other Curse", spellId = 4, auraInstanceID = 104, isHarmful = true,
        icon = "other", applications = 1, dispelName = "Curse", duration = 20, expirationTime = 125,
        sourceUnit = "player"}
    cache:UpdateAuras()
    run(extract("PTUnitFrame.lua", "local enemyDebuffSorter =", "function PTUnitFrame:UpdateAuras()")
        .. "\nTestSort = enemyDebuffSorter", env)
    local ordered = {cache.Debuffs[1], cache.Debuffs[2]}
    table.sort(ordered, env.TestSort)
    assert(ordered[1].id == 4)
    env.rows[4].expirationTime = 150
    assert(cache:RefreshClassicAuras({104}) and cache.AuraSortChanged)
    table.sort(ordered, env.TestSort)
    assert(ordered[1].id == 3)
    env.rows[3].sourceUnit = "party2"
    assert(cache:RefreshClassicAuras({103}) and cache.AuraSortChanged)
    table.sort(ordered, env.TestSort)
    assert(ordered[1].id == 4) -- Player ownership takes priority over expiration.
end
print("PASS: actual enemy comparator reorders by refreshed expiration and ownership")

-- Render actual changed icons. Unexpected geometry/texture calls fail via missing methods.
do
    local env, cache = newEnvironment()
    env.PTUnitFrame = {}
    env.PTOptions = {ShowAuraTimesAt = {Short = 20, Medium = 30, Long = 60}}
    env.selfBorderedBuffs = {Renew = true}
    env.debuffTypeBorderColors = {Other = {1, 0, 0}, Curse = {1, 0, 1}}
    env.util = {CallWithThis = function(frame, fn) fn() end}
    local timerSets, starts, resets, fonts, texts, clears, rebuilds, legacy = 0, 0, 0, 0, 0, 0, 0, 0
    env.CooldownFrame_SetTimer = function() timerSets = timerSets + 1 end
    env.StartNativeTimer = function() starts = starts + 1 end
    env.ClearAuraTimer = function(c) clears = clears + 1 c.hasTimer = nil end
    run(extract("PTUnitFrame.lua", "function PTUnitFrame:RefreshAuraContent(", "-- \"Tooltip Behavior\" option."), env)
    local function component(aura)
        return {frame = {auraData = aura}, size = 16, auraKind = "Buff",
            stackText = {SetFont = function() fonts = fonts + 1 end, SetText = function() texts = texts + 1 end},
            border = {Show = function() end, Hide = function() end, SetVertexColor = function() end},
            duration = {native = true}, durationText = {SetSeconds = function() resets = resets + 1 end}}
    end
    local c, other = component(cache.Buffs[1]), component(cache.Buffs[2])
    local ui = setmetatable({auraIcons = {c, other}}, {__index = env.PTUnitFrame})
    function ui:GetCache() return cache end
    function ui:IsEnemy() return self.enemy end
    function ui:UpdateAuras() rebuilds = rebuilds + 1 end
    ui:RefreshAuraContent(c, cache.Buffs[1], true)
    assert(timerSets == 1 and starts == 1)
    env.rows[1].applications = 3
    cache:RefreshClassicAuras({101})
    ui:RefreshAuras()
    assert(timerSets == 1 and starts == 1 and resets == 1 and fonts == 1)
    assert(other.stacks == nil) -- Unchanged icon is untouched.
    local before = texts
    env.rows[1].expirationTime = 125
    cache:RefreshClassicAuras({101}) ui:RefreshAuras()
    assert(timerSets == 2 and starts == 2 and texts == before and fonts == 1)
    env.rows[1].applications = 10
    cache:RefreshClassicAuras({101}) ui:RefreshAuras()
    assert(fonts == 2 and timerSets == 2)
    cache.Buffs[1].time = nil
    ui:RefreshAuraContent(c, cache.Buffs[1])
    assert(clears == 1)
    cache:UpdateAuras()
    c.duration = {GetScript = function() return function() legacy = legacy + 1 end end}
    ui:RefreshAuraContent(c, cache.Buffs[1], true)
    assert(legacy == 1) -- Legacy Model timer support remains intact.
    ui.enemy = true
    env.rows[3].expirationTime = 150
    cache:RefreshClassicAuras({103}) ui:RefreshAuras()
    assert(rebuilds == 1)
    ui.enemy = false
    ui:RefreshAuras()
    assert(rebuilds == 1)
end
print("PASS: no layout calls on refresh, untouched icons skipped, stack/font thresholds, timer reuse and enemy rebuild")

do
    local env, cache, calls = newEnvironment()
    local handlers = {}
    local renderDriver
    env.CreateFrame = function(kind, name)
        local frame = {scripts = {}}
        function frame:RegisterEvent(event) self.event = self.event or event end
        function frame:SetScript(script, handler)
            self.scripts[script] = handler
            if self.event then handlers[self.event] = handler end
        end
        function frame:GetScript(script) return self.scripts[script] end
        if name == "PTRenderQueue" then renderDriver = frame end
        return frame
    end
    loadIn("core/RenderQueue.lua", env)
    local function flush()
        local update = renderDriver:GetScript("OnUpdate")
        if update then update() end
    end
    local full, refreshed, health = 0, 0, 0
    local ui = {IsActive = function(self) return not self.hidden end,
        UpdateAuras = function() full = full + 1 end,
        UpdateHealth = function() health = health + 1 end,
        RefreshAuras = function() refreshed = refreshed + 1 end}
    env.Puppeteer.IsRelevantUnit = function(unit) return unit == "party1" end
    env.Puppeteer.UnitFrames = function()
        local done = false
        return function() if not done then done = true return ui end end
    end
    loadIn("core/EventHandler.lua", env)
    env.Puppeteer.RegisterClassicAPIEvents()
    local info = {updatedAuraInstanceIDs = {101}}
    env.arg1, env.arg2 = "party1", info
    env.rows[1].applications = 2
    handlers.UNIT_AURA_DELTA()
    assert(refreshed == 0 and cache.Buffs[1].stacks == 2)
    flush()
    assert(refreshed == 1 and full == 0 and health == 0)
    info.updatedAuraInstanceIDs[1] = 103 -- The caller can immediately reuse borrowed lists.
    assert(cache.Buffs[1].stacks == 2)
    for _, key in ipairs({"isFullUpdate", "addedAuraInstanceIDs", "removedAuraInstanceIDs"}) do
        env.arg2 = {[key] = true}
        handlers.UNIT_AURA_DELTA()
        flush()
    end
    assert(full == 3 and health == 3)
    env.rows[1].applications = 3
    env.arg2 = {updatedAuraInstanceIDs = {101, 999}}
    handlers.UNIT_AURA_DELTA()
    flush()
    assert(full == 4 and health == 4 and cache.Buffs[1].stacks == 3)
    assert(not next(cache.UpdatedAuras)) -- Partial delta failure is replaced by the full scan.
    ui.hidden = true
    env.rows[1].applications = 4
    env.arg2 = {updatedAuraInstanceIDs = {101}}
    handlers.UNIT_AURA_DELTA()
    assert(cache.Buffs[1].stacks == 4 and refreshed == 1)
    env.arg2 = {updatedAuraInstanceIDs = {999}}
    handlers.UNIT_AURA_DELTA()
    assert(full == 4) -- Cache scanned but hidden UI remains untouched.
end
print("PASS: delta routing, full/add/remove routing, borrowed payload lifetime and hidden cache updates")

do
    local env, cache, calls = newEnvironment()
    local raid = {}
    for i = 1, 40 do raid[i] = env.PTUnit:New("raid" .. i) end
    local slots, positional, instance = calls.slots, calls.positional, calls.instance
    env.rows[1].applications = 2
    for i = 1, 40 do assert(raid[i]:RefreshClassicAuras({101})) end
    assert(calls.slots == slots and calls.positional == positional and calls.instance == instance + 40)
    for i = 1, 40 do assert(raid[i].Buffs[1].stacks == 2 and raid[i].Buffs[2].stacks == 1) end
end
print("PASS: 40-unit refresh burst uses 40 instance reads and no full slot enumerations")
