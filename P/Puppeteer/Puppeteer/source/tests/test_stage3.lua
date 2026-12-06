-- Lua 5.0: real scheduler, lifecycle methods and roster logic with mock game APIs.
local function extract(path, first, after)
    local f = assert(io.open(path, "r")) local source = f:read("*a") f:close()
    local a = assert(string.find(source, first, 1, true))
    local b = assert(string.find(source, after, a + string.len(first), true))
    return string.sub(source, a, b - 1)
end
local function run(source, env)
    local f = assert(loadstring(source)) setfenv(f, env) f()
end
local function loadIn(path, env)
    local f = assert(loadfile(path)) setfenv(f, env) f()
end
local function frame(shown)
    return {shown = shown, scripts = {},
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        IsShown = function(self) return self.shown end,
        SetScript = function(self, k, v) self.scripts[k] = v end,
        GetScript = function(self, k) return self.scripts[k] end}
end
local function setup()
    local env = setmetatable({}, {__index = getfenv(0)})
    env.Puppeteer = setmetatable({}, {__index = env})
    env.PTUtil = {SetEnvironment = function(t) setfenv(2, t) end}
    env.frames = {}
    env.CreateFrame = function(kind, name)
        local f = frame(true) env.frames[name] = f return f
    end
    env.PTOptions = {UseHealPredictions = true}
    env.heals = {}
    env.UnitExists = function(unit) return 1, unit end
    env.UnitName = function(unit) return unit end
    env.PTHealPredict = {GetIncomingHealing = function(unit)
        local h = env.heals[unit]
        return h and h[1] or 0, h and h[2] or 0
    end}
    loadIn("core/RenderQueue.lua", env)
    env.PTUnitFrame = {}
    run(extract("PTUnitFrame.lua", "function PTUnitFrame:Show(", "function PTUnitFrame:SetOwningGroup("), env)
    run(extract("PTUnitFrame.lua", "function PTUnitFrame:UpdateAll()", "function PTUnitFrame:GetShowDistanceThreshold()"), env)
    run(extract("PTUnitFrame.lua", "function PTUnitFrame:SetIncomingHealing(", "function PTUnitFrame:GetCurrentHealth()"), env)
    local function newUI(unit)
        local ui = setmetatable({unit = unit, rootContainer = frame(true), container = frame(true),
            owningGroup = {container = frame(true)}, counts = {}, incomingHealing = 0, incomingDirectHealing = 0},
            {__index = env.PTUnitFrame})
        function ui:GetUnit() return self.unit end
        function ui:IsFake() return false end
        for _, method in ipairs({"UpdateAuras", "UpdateHealth", "UpdatePower", "UpdateRange", "UpdateSight",
                "EvaluateTarget", "UpdateOutline", "UpdateRaidMark", "UpdatePVP"}) do
            local key = method
            ui[key] = function(self)
                self.counts[key] = (self.counts[key] or 0) + 1
                if key == "UpdateHealth" then self.renderedHeal = self.incomingHealing end
            end
        end
        function ui:RefreshAuras(changed, sortChanged)
            self.counts.RefreshAuras = (self.counts.RefreshAuras or 0) + 1
            self.seenChanges = {}
            for entry in pairs(changed) do self.seenChanges[entry] = true end
            self.seenSort = sortChanged
        end
        return ui
    end
    local function flush()
        local update = env.frames.PTRenderQueue:GetScript("OnUpdate")
        if update then update() end
    end
    return env, newUI, flush
end

do
    local env, newUI, flush = setup()
    local p, ui = env.Puppeteer, newUI("party1")
    for i = 1, 20 do p.QueueUnitRender(ui, "health") p.QueueUnitRender(ui, "power") end
    assert(ui.counts.UpdateHealth == nil) -- No synchronous redraw or 0.1s timer needed.
    ui:SetIncomingHealing(100, 60)
    assert(ui.incomingHealing == 100 and ui.renderedHeal == nil)
    flush()
    assert(ui.counts.UpdateHealth == 1 and ui.counts.UpdatePower == 1 and ui.renderedHeal == 100)
    assert(not env.frames.PTRenderQueue:GetScript("OnUpdate"))
    ui:SetIncomingHealing(100, 60)
    assert(not env.frames.PTRenderQueue:GetScript("OnUpdate"))
    -- Same total but different direct-heal portion still needs rendering.
    ui:SetIncomingHealing(100, 80) flush()
    assert(ui.counts.UpdateHealth == 2)
    p.QueueUnitRender(ui, "health") flush() -- Health itself changed, not the incoming total.
    assert(ui.counts.UpdateHealth == 3)

    local a, b = {}, {}
    local cache = {UpdatedAuras = {[a] = true}, AuraSortChanged = true}
    p.QueueUnitRender(ui, "auratime", cache)
    cache.UpdatedAuras[a] = nil cache.UpdatedAuras[b] = true cache.AuraSortChanged = false
    p.QueueUnitRender(ui, "auratime", cache)
    cache.UpdatedAuras[b] = nil
    flush()
    assert(ui.seenChanges[a] and ui.seenChanges[b] and ui.seenSort)
    cache.UpdatedAuras[a] = true
    p.QueueUnitRender(ui, "auratime", cache)
    p.QueueUnitRender(ui, "aura")
    p.QueueUnitRender(ui, "auratime", cache)
    p.QueueUnitRender(ui, "health")
    flush()
    assert(ui.counts.RefreshAuras == 1 and ui.counts.UpdateAuras == 1 and ui.counts.UpdateHealth == 4)

    -- Events arriving while this frame is drawing remain queued for the next frame.
    local original, again = ui.UpdateHealth, true
    ui.UpdateHealth = function(self)
        original(self)
        if again then again = false p.QueueUnitRender(self, "health") end
    end
    p.QueueUnitRender(ui, "health") flush()
    assert(ui.counts.UpdateHealth == 5 and env.frames.PTRenderQueue:GetScript("OnUpdate"))
    flush()
    assert(ui.counts.UpdateHealth == 6 and not env.frames.PTRenderQueue:GetScript("OnUpdate"))

    -- Old aura references must be discarded before a token is rebound/shown.
    p.QueueUnitRender(ui, "auratime", cache)
    ui.unit = "party2"
    env.heals.party2 = {75, 25}
    ui:UpdateAll()
    local count = ui.counts.UpdateHealth
    flush()
    assert(ui.counts.UpdateHealth == count and ui.incomingHealing == 75 and ui.renderedHeal == 75)
    assert(ui.counts.RefreshAuras == 1)

    -- Hide between event and flush; store heals while hidden and redraw on show.
    p.QueueUnitRender(ui, "health")
    ui.owningGroup.container:Hide()
    flush()
    assert(ui.counts.UpdateHealth == count)
    ui:SetIncomingHealing(50, 10)
    assert(ui.incomingHealing == 50 and not env.frames.PTRenderQueue:GetScript("OnUpdate"))
    env.heals.party2 = {90, 20}
    ui.owningGroup.container:Show()
    ui:Show()
    assert(ui.renderedHeal == 90 and ui.counts.UpdateHealth == count + 1)
    env.PTOptions.UseHealPredictions = false
    ui:UpdateAll()
    assert(ui.incomingHealing == 0 and ui.renderedHeal == 0)
    -- IsActive deliberately ignores effective UIParent visibility (Alt+Z).
    assert(ui:IsActive())
    p.QueueUnitRender(ui, "power") flush()
    p.QueueUnitRender(ui, "health") ui:Hide() flush()
    assert(not env.frames.PTRenderQueue:GetScript("OnUpdate"))

    env.PTHealPredict = nil
    env.Puppeteer.HealComm = {getHeal = function() return 25 end}
    env.PTOptions.UseHealPredictions = true
    ui:Show()
    assert(ui.renderedHeal == 25 and ui.incomingDirectHealing == 25)
    assert(not env.frames.PTRenderQueue:GetScript("OnUpdate"))
end
print("PASS: render coalescing, heal equality/direct totals, delta union, full dominance, re-entry, identity and show catch-up")

do
    local env, newUI, flush = setup()
    local uis = {}
    for i = 1, 40 do
        local ui = newUI("raid" .. i) uis[i] = ui
        for j = 1, 25 do
            env.Puppeteer.QueueUnitRender(ui, "health")
            env.Puppeteer.QueueUnitRender(ui, "power")
        end
    end
    flush()
    for _, ui in ipairs(uis) do assert(ui.counts.UpdateHealth == 1 and ui.counts.UpdatePower == 1) end
    assert(not env.frames.PTRenderQueue:GetScript("OnUpdate"))
end
print("PASS: 2,000 requests across 40 units produce 40 health and 40 power redraws")

do
    local env, newUI, flush = setup()
    local p, ui = env.Puppeteer, newUI("party1")
    local create = env.CreateFrame
    env.CreateFrame = function(kind, name)
        local f = create(kind, name)
        function f:RegisterEvent() end
        return f
    end
    p.IsRelevantUnit = function(unit) return unit == "party1" end
    p.UnitFrames = function()
        local done = false
        return function() if not done then done = true return ui end end
    end
    local manaRequests = 0
    p.UnitFrameGroups = {Raid = {RequestRaidManaUpdate = function() manaRequests = manaRequests + 1 end}}
    loadIn("core/EventHandler.lua", env)
    env.arg1 = "party1"
    for i = 1, 10 do
        env.frames.PTEventHandler_UNIT_HEALTH:GetScript("OnEvent")()
        env.frames.PTEventHandler_UNIT_MANA:GetScript("OnEvent")()
    end
    assert(ui.counts.UpdateHealth == nil and ui.counts.UpdatePower == nil)
    flush()
    assert(ui.counts.UpdateHealth == 1 and ui.counts.UpdatePower == 1 and manaRequests == 10)
end
print("PASS: actual health/power event handlers defer and coalesce presentation")

-- Real CheckGroup and group show/layout decisions with token or GUID caches.
for _, provider in ipairs({"classic", "superwow", "vanilla"}) do
    local env, newUI, flush = setup()
    local p = env.Puppeteer
    local units = {"raid1", "raid2", "raidpet1"}
    local data = {
        raid1 = {guid = "A", name = "First", class = "PRIEST", role = "Healer", subgroup = 1, online = true, visible = true},
        raid2 = {guid = "B", name = "Second", class = "WARRIOR", role = "Tank", subgroup = 1, online = true, visible = true},
        raidpet1 = {guid = "P", name = "Pet", class = "WARRIOR", online = true, visible = true}
    }
    local caches, snapshots = {}, {}
    env.GetNumRaidMembers = function() return 2 end
    env.GetRaidRosterInfo = function(i) local d = data[units[i]] return d.name, nil, d.subgroup end
    env.UnitExists = function(unit)
        local d = data[unit]
        if d then return 1, provider == "superwow" and d.guid or nil end
    end
    env.UnitGUID = function(unit) return data[unit] and data[unit].guid end
    env.UnitName = function(unit) return data[unit] and data[unit].name end
    env.UnitIsConnected = function(unit) return data[unit] and data[unit].online end
    env.UnitIsVisible = function(unit) return data[unit] and data[unit].visible end
    env.PTOptions.DisablePartyFrames = {InRaid = true, InParty = false}
    p.SetPartyFramesEnabled = function() end
    p.GetUnitAssignedRole = function(unit) return data[unit] and data[unit].role end
    p.RunTrackingScan = function() end
    p.util = {
        IsSuperWowPresent = function() return provider == "superwow" end,
        IsClassicAPIActive = function() return provider == "classic" end,
        GetClass = function(unit) return data[unit] and data[unit].class end,
        AllRealUnits = units, RaidUnits = {"raid1", "raid2"}
    }
    env.PTUnit = {Get = function(unit)
        local key = provider == "superwow" and data[unit] and data[unit].guid or unit
        if not caches[key] then
            caches[key] = {reads = 0, UpdateAll = function(self) self.reads = self.reads + 1 end}
        end
        return caches[key]
    end, UpdateGuidCaches = function() end}
    env.PTHealPredict.SetRelevantGUIDsFromMap = function() end
    p.GuidRoster = {ResetRoster = function() end, PopulateRoster = function() end, GuidUnitMap = {}}
    env.PTUnitFrameGroup = {}
    run(extract("PTUnitFrameGroup.lua", "function PTUnitFrameGroup:EvaluateShown(", "function PTUnitFrameGroup:ShowCondition()"), env)
    run(extract("PTUnitFrameGroup.lua", "function PTUnitFrameGroup:Show(", "function PTUnitFrameGroup:UpdateRaidMana()"), env)
    local group = setmetatable({container = frame(false), uis = {}, layouts = 0, manaRequests = 0},
        {__index = env.PTUnitFrameGroup})
    function group:CanShowInEnvironment() return true end
    function group:ShowCondition() return not self.hidden end
    function group:Hide() self.container:Hide() end
    function group:UpdateUIPositions() self.layouts = self.layouts + 1 end
    function group:UpdateReportManaButton() end
    function group:UpdateRaidMana() end
    function group:RequestRaidManaUpdate() self.manaRequests = self.manaRequests + 1 end
    p.UnitFrameGroups, p.AllUnitFrames = {Raid = group}, {}
    for _, unit in ipairs(units) do
        local ui = newUI(unit)
        ui.owningGroup = group ui.rootContainer:Hide()
        -- Check cache-first ordering before every actual full redraw.
        local original = ui.UpdateAll
        ui.UpdateAll = function(self)
            assert(env.PTUnit.Get(self.unit).reads > 0)
            original(self)
        end
        group.uis[unit] = ui table.insert(p.AllUnitFrames, ui)
    end
    p.UnitFrames = function(unit)
        local done = false
        return function() if not done then done = true return group.uis[unit] end end
    end
    run(extract("Puppeteer.lua", "local rosterState =", "function CheckTarget()"), p)
    p.CheckGroup()
    assert(group.layouts == 1)
    for _, ui in ipairs(p.AllUnitFrames) do assert(ui.counts.UpdateHealth == 1) end
    local first = group.uis.raid1
    p.CheckGroup(true)
    if provider == "vanilla" then
        assert(first.counts.UpdateHealth == 2) -- No stable identity: conservative redraw.
    else
        assert(first.counts.UpdateHealth == 1 and group.layouts == 1)
    end
    local before = first.counts.UpdateHealth
    data.raid1.online = false
    p.CheckGroup(true)
    assert(first.counts.UpdateHealth == before + 1 and group.layouts == 1)
    data.raid1.subgroup = 2
    p.CheckGroup(true)
    assert(group.layouts == 2)
    data.raid1.role = "Damage"
    p.CheckGroup(true)
    assert(group.layouts == 3)
    -- Same pet name/class but different GUID must refresh its frame.
    local pet = group.uis.raidpet1
    local petBefore = pet.counts.UpdateHealth
    data.raidpet1.guid = "P2"
    p.CheckGroup(true)
    assert(pet.counts.UpdateHealth == petBefore + 1)
    -- Hidden roster changes update caches without drawing; reshow catches up once.
    group.hidden = true p.CheckGroup(true)
    before = first.counts.UpdateHealth
    data.raid1.guid = "C" data.raid1.name = "Replacement"
    p.CheckGroup(true)
    assert(first.counts.UpdateHealth == before)
    group.hidden = false p.CheckGroup(true)
    assert(first.counts.UpdateHealth == before + 1)
    before = first.counts.UpdateHealth
    p.CheckGroup() -- Explicit /pt check/settings refresh must not be optimized away.
    assert(first.counts.UpdateHealth == before + 1)
    -- Departed pet hides immediately; return paints current data once.
    local savedPet = data.raidpet1 data.raidpet1 = nil
    p.CheckGroup(true)
    assert(not pet:IsShown())
    data.raidpet1 = savedPet petBefore = pet.counts.UpdateHealth
    p.CheckGroup(true)
    assert(pet:IsShown() and pet.counts.UpdateHealth == petBefore + 1)
    if provider == "superwow" then
        data.raid2.guid = data.raid1.guid
        local shared = env.PTUnit.Get("raid1")
        local reads = shared.reads
        p.CheckGroup()
        assert(env.PTUnit.Get("raid2") == shared and shared.reads == reads + 1)
    end
    flush()
end
print("PASS: ClassicAPI/SuperWoW/vanilla rosters, cache-first show, unchanged roster, subgroup/role/pet identity and hidden catch-up")
