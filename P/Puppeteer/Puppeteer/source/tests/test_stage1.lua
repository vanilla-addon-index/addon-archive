-- Run from the repository root with a real Lua 5.0 interpreter.
local function loadIn(path, env)
    local f = assert(loadfile(path))
    setfenv(f, env)
    f()
end

local function extract(path, first, after)
    local f = assert(io.open(path, "r"))
    local source = f:read("*a")
    f:close()
    local a = assert(string.find(source, first, 1, true))
    local b = assert(string.find(source, after, a + string.len(first), true))
    return string.sub(source, a, b - 1)
end

local function run(source, env)
    local f = assert(loadstring(source))
    setfenv(f, env)
    f()
end

local function environment(superwow)
    local env = setmetatable({}, {__index = getfenv(0)})
    env.now = 0
    env.GetTime = function() return env.now end
    env.PTOptions = {Debug = false}
    env.frames = {}
    env.CreateFrame = function(kind, name)
        local frame = {scripts = {}, events = {}}
        function frame:SetScript(k, v) self.scripts[k] = v end
        function frame:GetScript(k) return self.scripts[k] end
        function frame:RegisterEvent(k) self.events[k] = true end
        function frame:UnregisterEvent(k) self.events[k] = nil end
        function frame:UnregisterAllEvents() self.events = {} end
        if name then env.frames[name] = frame end
        return frame
    end
    env.PTUtil = {
        IsSuperWowPresent = function() return superwow end,
        CanClientGetAuraIDs = function() return false end,
        IsClassicAPIActive = function() return false end,
        AllUnits = {}, AllRealUnits = {}, AllUnitsSet = {},
        ClearTable = function(t) for k in pairs(t) do t[k] = nil end end,
        ToSet = function(array)
            local t = {}
            for _, value in ipairs(array) do t[value] = true end
            return t
        end
    }
    env.PTUtil.SetEnvironment = function(t)
        setmetatable(t, {__index = env})
        setfenv(2, t)
    end
    env.PTLocale = {Keys = function() end, Translate = function(s) return s end}
    env.AceLibrary = function() return {} end
    env.Puppeteer = {StartTiming = function() end, EndTiming = function() end}
    loadIn("libs/Pool.lua", env)
    return env
end

-- Load the entire real cache module, with both token and GUID providers.
for _, superwow in ipairs({false, true}) do
    local env = environment(superwow)
    local selfToken = "target"
    local distance, sight = 45, false
    local pvp, instance, visible
    env.UnitIsUnit = function(unit) return unit == selfToken and 1 or nil end
    env.UnitExists = function() return 1 end
    env.UnitBuff = function() end
    env.UnitDebuff = function() end
    env.UnitIsPVP = function() return pvp end
    env.UnitIsVisible = function() return visible end
    env.PTUtil.IsReallyInInstance = function() return instance end
    env.PTUtil.GetDistanceTo = function() return distance end
    env.PTUtil.IsInSight = function() return sight end
    env.PuppeteerSettings = {TrackedHealingBuffs = {}, TrackedHealingDebuffs = {},
        ImportantDebuffs = {}, IgnoredDispellableDebuffs = {}}
    loadIn("libs/PTUnit.lua", env)
    local cache = env.PTUnit:New("target")
    assert(cache.Distance == 0 and cache.InSight)
    if not superwow then
        selfToken = "player"
        cache:UpdateSight() -- Sight must work even before a distance update.
        assert(cache.InSight == false)
        assert(cache:UpdateDistance() and cache.Distance == 45)
        assert(not cache:UpdateDistance())
        selfToken = "target"
        cache:UpdateAll()
        assert(cache.Distance == 0 and cache.InSight)
        local raid = env.PTUnit:New("raid3")
        assert(raid.Distance == 45)
        selfToken = "raid3"
        raid:UpdateAll()
        assert(raid.Distance == 0 and raid.InSight)
        selfToken = "player"
        raid:UpdateAll()
        assert(raid.Distance == 45 and not raid.InSight)
    else
        -- A GUID cache keeps its identity and must not need a fresh UnitIsUnit call.
        env.UnitIsUnit = function() error("GUID identity was unnecessarily queried") end
        cache:UpdateDistance()
        cache:UpdateSight()
        assert(cache.Distance == 0 and cache.InSight)
    end
    pvp, instance, visible = 1, false, true
    assert(cache:UpdatePVP() and cache.DisplayPVP == true)
    assert(not cache:UpdatePVP())
    pvp = nil
    assert(cache:UpdatePVP() and cache.DisplayPVP == false)
    assert(not cache:UpdatePVP())
    pvp = false
    assert(not cache:UpdatePVP())
    pvp, instance = true, true
    assert(not cache:UpdatePVP())
    visible = false
    assert(cache:UpdatePVP() and cache.DisplayPVP == true)
    assert(not cache:UpdatePVP())
end
print("PASS: mutable token identity, GUID identity, PvP state normalization")

-- Run the real startup prefix. A removed CVar would abort loading before target frames exist.
for _, version in ipairs({{2, 9}, {3, 0}, {4, 4}, {4, 5}, {5, 0}, {9999, 99}}) do
    local env = environment(false)
    env.QueueSpellByName = function() end
    env.GetNampowerVersion = function() return version[1], version[2], 0 end
    run(extract("libs/Util.lua", "Nampower = QueueSpellByName", "VanillaUtils ="), env)
    env.util = env
    local function noop() end
    env.ApplyClassicAPIOptions = noop
    env.PuppeteerSettings = {SetDefaults = noop}
    env.PTUnit = {ApplyClassicAPIOptions = noop}
    env.GenerateDefaultBindings = noop
    env.InitOverrideBindingsMapping = noop
    env.InitBindingDisplayCache = noop
    local legacy = version[1] == 3 or (version[1] == 4 and version[2] < 5)
    local writes = 0
    env.SetCVar = function(name, value)
        assert(legacy and value == 1)
        assert(name == (writes == 0 and "NP_EnableAuraCastEvents" or "NP_EnableSpellHealEvents"))
        writes = writes + 1
    end
    local startup = extract("Puppeteer.lua", "function OnAddonLoaded()", "    if util.IsSuperWowPresent() then\n        -- In case other addons")
    run(startup .. "end\nOnAddonLoaded()", env)
    assert(writes == (legacy and 2 or 0))
end
print("PASS: startup uses legacy Nampower event CVars only before 4.5 and skips removed CVars in 5.0")

-- Native cooldowns must fill with shade as time elapses. Older providers fall back to the model.
for _, hasReverse in ipairs({true, false}) do
    local env = environment(false)
    local cooldown = {
        SetCooldown = function() end,
        SetDrawBling = function() end,
        SetHideCountdownNumbers = function() end,
        Hide = function(self) self.hidden = true end
    }
    if hasReverse then
        function cooldown:SetReverse(reverse) self.reverse = reverse end
    end
    env.util = {IsClassicAPIActive = function() return true end}
    env.CreateFrame = function() return cooldown end
    local code = extract("PTUnitFrame.lua", "local nativeCooldownsUsable", "local activeAuraTimers")
    run(code .. [[
        local timer = CreateNativeCooldown({})
        if hasReverse then
            assert(timer and timer.native and timer.reverse == true)
        else
            assert(not timer and cooldown.hidden)
        end
    ]], setmetatable({hasReverse = hasReverse, cooldown = cooldown}, {__index = env}))
end
print("PASS: native aura sweep darkens over time and falls back without reverse support")

-- Exercise the native timer implementation without constructing the whole UI.
do
    local env = environment(false)
    env.floor = math.floor
    env.AURA_DURATION_TEXT_FLASH_THRESHOLD = 5
    env.AURA_DURATION_TEXT_LOW_THRESHOLD = 10
    env.durationTextFlashColorsRange = {}
    env.util = {InterpolateColorsNoTable = function() return 1, 0, 0 end}
    env.CooldownFrame_SetTimer = function() end
    local code = extract("PTUnitFrame.lua", "local activeAuraTimers =", "function GetMinutesText(")
    code = code .. [[
        local function component(expiration)
            local c = {visible = true, duration = {timerEnd = expiration, displayAt = 60}}
            c.frame = {IsVisible = function() return c.visible end}
            c.durationText = {
                SetSeconds = function(self, seconds) self.seconds = seconds end,
                SetTextColor = function() end
            }
            return c
        end
        local c = component(20)
        StartNativeTimer(c)
        assert(c.durationText.seconds == 20)
        c.visible = false -- A hidden group or Alt+Z.
        now = 10
        AuraTimerDriver_OnUpdate()
        assert(activeAuraTimers[c] and c.durationText.seconds == 20)
        c.visible = true
        AuraTimerDriver_OnUpdate()
        assert(c.durationText.seconds == 10)
        c.visible = false
        now = 21
        AuraTimerDriver_OnUpdate()
        assert(not activeAuraTimers[c] and c.durationText.seconds == nil)
        assert(not auraTimerDriver:GetScript("OnUpdate"))
        -- Showing/rebuilding or refreshing an expired aura can start a new timer.
        c.duration.timerEnd = 40
        c.visible = true
        StartNativeTimer(c)
        assert(auraTimerDriver:GetScript("OnUpdate") and c.durationText.seconds == 19)
        local other = component(22)
        StartNativeTimer(other)
        other.visible = false
        now = 23
        AuraTimerDriver_OnUpdate()
        assert(not activeAuraTimers[other] and activeAuraTimers[c])
        assert(auraTimerDriver:GetScript("OnUpdate"))
        ClearAuraTimer(c)
        AuraTimerDriver_OnUpdate()
        assert(not auraTimerDriver:GetScript("OnUpdate"))
    ]]
    run(code, env)
end
print("PASS: hidden expiry, Alt+Z/reshow, refresh/reuse, timer idle shutdown")

do
    local env = environment(false)
    env.compost = {GetTable = function() error("spell lookup allocated a table") end}
    env.spellRankString = "Rank "
    local spells = {{"Heal", "Rank 1"}, {"Other", ""}, {"Heal", "Rank 2"}, {"Heal", "Rank 3"}}
    env.GetNumSpellTabs = function() return 2 end
    env.GetSpellTabInfo = function() return nil, nil, 0, 2 end
    env.GetSpellName = function(slot) return unpack(spells[slot]) end
    run(extract("libs/Util.lua", "function ExtractSpellRank(", "local resourceCostPatterns"), env)
    run(extract("libs/Util.lua", "function GetSpellID(", "local costCache ="), env)
    assert(env.GetSpellID("Heal(Rank 1)") == 1)
    assert(env.GetSpellID("Heal(Rank 2)") == 3)
    assert(env.GetSpellID("Heal") == 4)
    assert(env.GetSpellID("Other") == 2)
    assert(env.GetSpellID("Unknown") == nil)
    assert(env.GetSpellID("Heal(Rank 9)") == 4) -- Preserve existing fallback behavior.
end
print("PASS: ranked, highest-rank, unranked and unknown spell lookup without a temporary table")

-- Full real HealPredict module and real pool: timeout and callbacks use their actual closures.
do
    local env = environment(true)
    loadIn("libs/HealPredict.lua", env)
    local heal, pool = env.PTHealPredict, env.PTPool
    local frame = env.frames.PTHealPredictCasts
    local function tick(at)
        env.now = at
        local update = frame:GetScript("OnUpdate")
        if update then update() end
    end
    local notifications = {}
    heal.HookUpdates(function(target, total) notifications[target] = total end)
    heal.AddIncomingMultiCast(pool:Acquire("a", "b"), "old", 1, 100, 2)
    env.now = 10
    heal.AddIncomingCast("a", "fresh", 2, 50, 2)
    tick(16)
    assert(not heal.Casts.old and heal.Casts.fresh)
    assert(heal.IncomingHeals.b == nil and heal.GetIncomingHealing("a") == 50)
    assert(notifications.a == 50 and notifications.b == 0)
    assert(frame:GetScript("OnUpdate"))
    heal.RemoveIncomingCast("fresh", true)
    assert(not next(heal.Casts) and not next(heal.IncomingHeals))
    heal.RemoveIncomingCast("fresh", false) -- Idempotent completion/failure.
    tick(27)
    assert(not frame:GetScript("OnUpdate"))

    heal.AddHot("a", "caster", 3, "Renew", 20)
    heal.RemoveHoT("Renew", "a") -- Preserve the overwrite-event grace period.
    assert(heal.IncomingHots.a)
    env.now = 28
    heal.RemoveHoT("Renew", "a")
    assert(not heal.IncomingHots.a)
    heal.AddHot("b", "caster", 3, "Renew", 20)
    tick(54)
    assert(not next(heal.IncomingHots) and not frame:GetScript("OnUpdate"))

    -- A missing receiver bucket must not break timeout/cancel/lookup.
    heal.Casts.orphan = pool:AcquireHash("targets", pool:Acquire("missing"), "startTime", 0)
    assert(heal.GetCurrentCast("orphan") == nil)
    heal.RemoveIncomingCast("orphan", false)
    assert(not heal.Casts.orphan)
    heal.AddIncomingMultiCast(pool:GetTable(), "empty", 4, 0, 2)
    assert(frame:GetScript("OnUpdate"))
    tick(70)
    assert(not heal.Casts.empty and not frame:GetScript("OnUpdate"))

    -- Listener re-entry must not clear a newly started cast with the same caster.
    local restart = false
    heal.HookUpdates(function(target, total)
        if restart and target == "a" and total == 0 then
            restart = false
            heal.AddIncomingCast("c", "reentrant", 5, 75, 2)
        end
    end)
    heal.AddIncomingMultiCast(pool:Acquire("a", "b"), "reentrant", 5, 100, 2)
    restart = true
    heal.RemoveIncomingCast("reentrant", false)
    assert(heal.Casts.reentrant and heal.GetIncomingHealing("c") == 75)
    assert(not heal.IncomingHeals.a and not heal.IncomingHeals.b)
    heal.RemoveIncomingCast("reentrant", false)

    -- Expiry must also notify only after all indexes are cleaned.
    heal.AddIncomingMultiCast(pool:Acquire("a", "b"), "reentrant", 5, 100, 2)
    restart = true
    tick(86)
    assert(heal.Casts.reentrant and heal.GetIncomingHealing("c") == 75)
    assert(frame:GetScript("OnUpdate"))
    heal.RemoveIncomingCast("reentrant", false)
    tick(97)
    assert(not frame:GetScript("OnUpdate"))

    -- Casts on many different receivers must not leave empty receiver maps behind.
    for i = 1, 100 do
        heal.AddIncomingCast("target" .. i, "caster", 1, 100, 2)
        heal.RemoveIncomingCast("caster", false)
        heal.AddHot("target" .. i, "caster", 3, "Renew", 20)
        env.now = env.now + 1
        heal.RemoveHoT("Renew", "target" .. i)
    end
    assert(not next(heal.Casts) and not next(heal.IncomingHeals) and not next(heal.IncomingHots))

    -- Preserve the existing per-caster resurrection timeout behavior.
    local started = env.now
    heal.ResurrectionTargets.dead = pool:AcquireHash(
        "old", pool:AcquireHash("startTime", started - 30),
        "fresh", pool:AcquireHash("startTime", started))
    heal.AddIncomingCast("wake", "caster", 1, 1, 2)
    heal.RemoveIncomingCast("caster", false)
    tick(started + 11)
    assert(not heal.ResurrectionTargets.dead.old and heal.ResurrectionTargets.dead.fresh)
    assert(frame:GetScript("OnUpdate"))
    tick(started + 22)
    assert(not heal.ResurrectionTargets.dead and not frame:GetScript("OnUpdate"))
end
print("PASS: cast/HoT cleanup, overlap, multi-target expiry, missing buckets, reentrant callbacks, churn")

do
    local env = environment(false)
    loadIn("libs/HealPredict.lua", env)
    assert(not env.PTHealPredict and not next(env.frames))
end
print("PASS: resurrection overlap and no-SuperWoW fallback")
