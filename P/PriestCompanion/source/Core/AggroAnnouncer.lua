-- Priest Companion - Aggro / Near Death / Death Announcer.
-- Vanilla 1.12.1 / Lua 5.0; no mandatory optional DLL.
local PC = PriestCompanion
PC.Modules.AggroAnnouncer = PC.Modules.AggroAnnouncer or {}
local Aggro = PC.Modules.AggroAnnouncer

local CHANNELS = { "SAY", "PARTY", "RAID", "YELL", "SELF" }
local DEFAULT_MESSAGES = {
    aggro = "Aggro on me!",
    near = "Low health: {percent}% ({health}/{maxhealth}).",
    death = "Healer down!"
}
-- The rearm condition is strictly > threshold + margin.
-- 84 + 15 = 99, so full health (100%) can still rearm.
local NEAR_REARM_MARGIN = 15
local MAX_NEAR_THRESHOLD = 100 - NEAR_REARM_MARGIN - 1

local DEFAULTS = {
    enabled = false,
    aggroEnabled = true,
    damageOnly = false,
    nearEnabled = true,
    deathEnabled = true,
    deathDiagnostics = false,
    threshold = 30,
    cooldown = 15
}
local function NewSettings()
    local result, key, value = {}, nil, nil
    for key, value in pairs(DEFAULTS) do result[key] = value end
    result.channels = {
        SAY = true, PARTY = false, RAID = false,
        YELL = false, SELF = false
    }
    result.messages = {
        aggro = DEFAULT_MESSAGES.aggro,
        near = DEFAULT_MESSAGES.near,
        death = DEFAULT_MESSAGES.death
    }
    return result
end
local settings = NewSettings()
local loaded = false
local inCombat = false
local dead = false
local sampledHealth = false
local nearArmed = true
local aggroActive = false
local aggroHits = 0
local aggroMisses = 0
local lastAggroAlert = nil
local aggroElapsed = 0
local lastAggroObservation
local eventFrame
local UpdateActivityEvents
-- Pair a hostile combat-log hit with a real player health decrease.
-- They may arrive in either order on Vanilla.
local lastObservedHealth = nil
local lastObservedMaxHealth = nil
local hostileHitAt = nil
local healthLossAt = nil
local lastDamageAt = nil
local DAMAGE_PAIR_WINDOW = 1
local DAMAGE_REARM_SECONDS = 4

-- Read only the explicit ID delivered with our death; never replay the default
-- recap (which may belong to a previous death). Diagnostics stay in local chat.
local lastRecapID
local function ReportDeathRecap()
    if not settings.enabled or not settings.deathDiagnostics
    or type(CombatLogGetCurrentEventInfo) ~= "function"
    or type(UnitGUID) ~= "function" or type(C_DeathRecap) ~= "table"
    or type(C_DeathRecap.GetRecapEvents) ~= "function" then return end
    local data = { CombatLogGetCurrentEventInfo() }
    local id = data[12]
    if data[2] ~= "UNIT_DIED" or data[8] ~= UnitGUID("player")
    or type(id) ~= "number" or id < 0 or id == lastRecapID then return end
    lastRecapID = id
    local ok, hits = pcall(C_DeathRecap.GetRecapEvents, id)
    if not ok or type(hits) ~= "table" or not DEFAULT_CHAT_FRAME then return end
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffPriest Companion: Death recap (newest first)|r")
    local i
    for i = 1, math.min(5, table.getn(hits)) do
        local hit = hits[i]
        if type(hit) == "table" then
            DEFAULT_CHAT_FRAME:AddMessage(tostring(hit.sourceName or "Environment") ..
                " - " .. tostring(hit.spellName or hit.environmentalType or hit.event or "Damage") ..
                ": " .. tostring(hit.amount or 0) ..
                (tonumber(hit.overkill) and hit.overkill > 0 and (" (overkill " .. hit.overkill .. ")") or ""))
        end
    end
end

local function Clamp(value, minValue, maxValue)
    value = math.floor((tonumber(value) or minValue) + 0.5)
    if value < minValue then return minValue end
    if value > maxValue then return maxValue end
    return value
end

local function NormalizeMessage(value, defaultText)
    if type(value) ~= "string" then return defaultText end
    value = string.gsub(value, "[%c]", " ")
    value = string.gsub(value, "^%s+", "")
    value = string.gsub(value, "%s+$", "")
    value = string.sub(value, 1, 140)
    value = string.gsub(value, "%s+$", "")
    if value == "" then return defaultText end
    return value
end

local function GetHealth()
    if type(UnitHealth) ~= "function"
    or type(UnitHealthMax) ~= "function" then return nil, nil end
    local maximum = tonumber(UnitHealthMax("player"))
    local health = tonumber(UnitHealth("player"))
    if not maximum or maximum <= 0 or not health then
        return nil, nil
    end
    if health < 0 then health = 0 end
    if health > maximum then health = maximum end
    return health, maximum
end

local function FormatMessage(kind, draft, enemy)
    local text = NormalizeMessage(draft, DEFAULT_MESSAGES[kind])
    local health, maximum = GetHealth()
    if not health then health, maximum = 0, 0 end
    local percent = 0
    if maximum > 0 then
        percent = math.floor(100 * health / maximum + 0.5)
    end
    local name = type(UnitName) == "function"
        and (UnitName("player") or "Priest") or "Priest"
    text = string.gsub(text, "{name}", function() return name end)
    text = string.gsub(text, "{percent}", function()
        return tostring(percent)
    end)
    text = string.gsub(text, "{health}", function()
        return tostring(health)
    end)
    text = string.gsub(text, "{maxhealth}", function()
        return tostring(maximum)
    end)
    text = string.gsub(text, "{enemy}", function()
        return enemy or "an enemy"
    end)
    return text
end

local function CanUse(channel)
    if channel == "SELF" or channel == "SAY"
    or channel == "YELL" then return true end
    if channel == "RAID" and type(GetNumRaidMembers) == "function" then
        return (GetNumRaidMembers() or 0) > 0
    end
    if channel == "PARTY" and type(GetNumPartyMembers) == "function" then
        return (GetNumPartyMembers() or 0) > 0
    end
    return false
end

local function Announce(kind, enemy)
    local message = FormatMessage(kind, settings.messages[kind], enemy)
    local i
    for i = 1, table.getn(CHANNELS) do
        local channel = CHANNELS[i]
        if settings.channels[channel] and CanUse(channel) then
            if channel == "SELF" then
                if DEFAULT_CHAT_FRAME then
                    DEFAULT_CHAT_FRAME:AddMessage(
                        "|cff66ccffPriest Companion:|r " .. message)
                end
            elseif type(SendChatMessage) == "function" then
                pcall(SendChatMessage, message, channel)
            end
        end
    end
end

local function SaveSettings()
    PriestCompanionCharDB = PriestCompanionCharDB or {}
    local channels, messages = {}, {}
    local key
    for key in pairs(settings.channels) do
        channels[key] = settings.channels[key]
    end
    for key in pairs(DEFAULT_MESSAGES) do
        messages[key] = settings.messages[key]
    end
    PriestCompanionCharDB.aggroAnnouncer = {
        enabled = settings.enabled,
        aggroEnabled = settings.aggroEnabled,
        damageOnly = settings.damageOnly,
        nearEnabled = settings.nearEnabled,
        deathEnabled = settings.deathEnabled,
        threshold = settings.threshold,
        cooldown = settings.cooldown,
        channels = channels,
        messages = messages
    }
end

local function ResetAggroState()
    lastAggroObservation = nil
    aggroActive = false
    aggroHits = 0
    aggroMisses = 0
    aggroElapsed = 0
    lastAggroAlert = nil
    hostileHitAt = nil
    healthLossAt = nil
    lastDamageAt = nil
end

local function DamageModeEnabled()
    return loaded and settings.enabled and settings.aggroEnabled
        and settings.damageOnly and inCombat and not dead
end

local function GetNow()
    return type(GetTime) == "function" and GetTime() or 0
end

-- Damage-only mode does not need a hostile target or a polling loop:
-- combat-log damage and lost player HP are both required.
local function ConfirmIncomingDamage()
    if not DamageModeEnabled() or not hostileHitAt
    or not healthLossAt then return end
    local elapsed = math.abs(hostileHitAt - healthLossAt)
    if elapsed > DAMAGE_PAIR_WINDOW then return end

    local now = GetNow()
    -- Consume both observations to avoid a duplicate event reusing the hit.
    hostileHitAt = nil
    healthLossAt = nil
    local wasQuiet = lastDamageAt == nil
        or now - lastDamageAt >= DAMAGE_REARM_SECONDS
    lastDamageAt = now
    if wasQuiet and (lastAggroAlert == nil
    or now - lastAggroAlert >= settings.cooldown) then
        -- No verified enemy identity is available from generic Vanilla
        -- incoming-damage notifications. {enemy} uses its safe fallback.
        Announce("aggro")
        lastAggroAlert = now
    end
end

local function BaselineHealth()
    local health, maximum = GetHealth()
    if not health then
        sampledHealth = false
        return
    end
    sampledHealth = true
    lastObservedHealth = health
    lastObservedMaxHealth = maximum
    hostileHitAt = nil
    healthLossAt = nil
    nearArmed = (100 * health / maximum) > settings.threshold
end

local function Rebaseline()
    ResetAggroState()
    dead = type(UnitIsDeadOrGhost) == "function"
        and UnitIsDeadOrGhost("player") or false
    BaselineHealth()
end

local function InspectHealth()
    if dead then return end
    local health, maximum = GetHealth()
    if not health then
        sampledHealth = false
        lastObservedHealth = nil
        lastObservedMaxHealth = nil
        return
    end
    -- A zero-health update belongs to PLAYER_DEAD, not Near Death.
    if health <= 0 then return end
    local percent = 100 * health / maximum
    if not sampledHealth then
        BaselineHealth()
        return
    end
    if lastObservedHealth and lastObservedMaxHealth == maximum
    and health < lastObservedHealth and DamageModeEnabled() then
        healthLossAt = GetNow()
        ConfirmIncomingDamage()
    end
    lastObservedHealth = health
    lastObservedMaxHealth = maximum
    if percent > settings.threshold + NEAR_REARM_MARGIN then
        nearArmed = true
    end
    if percent <= settings.threshold then
        if nearArmed and settings.enabled and settings.nearEnabled then
            Announce("near")
        end
        nearArmed = false
    end
end

-- Seeing a hostile target-of-target proves a mob is targeting the player.
-- Vanilla cannot expose the server threat list; do not claim exact threat.
local function TargetIsOnPlayer(unit)
    if type(UnitExists) ~= "function"
    or not UnitExists(unit) then return false end
    if type(UnitCanAttack) == "function" then
        if not UnitCanAttack("player", unit) then return false end
    elseif type(UnitIsFriend) == "function"
    and UnitIsFriend("player", unit) then
        return false
    end
    return UnitExists(unit .. "target")
        and type(UnitIsUnit) == "function"
        and UnitIsUnit(unit .. "target", "player")
end

local function AggroEvidence()
    -- Some custom clients expose a native or server-specific threat API;
    -- >=2 means actively tanking rather than merely gaining threat.
    if type(UnitThreatSituation) == "function" then
        local ok, status = pcall(UnitThreatSituation, "player")
        if ok and type(status) == "number" and status >= 2 then
            return true, nil
        end
    end
    if TargetIsOnPlayer("target") then
        return true, UnitName("target")
    end
    local raid = type(GetNumRaidMembers) == "function"
        and (GetNumRaidMembers() or 0) or 0
    local count = raid
    local prefix = "raid"
    if raid == 0 then
        count = type(GetNumPartyMembers) == "function"
            and (GetNumPartyMembers() or 0) or 0
        prefix = "party"
    end
    local i, unit
    for i = 1, count do
        unit = prefix .. i .. "target"
        if TargetIsOnPlayer(unit) then
            return true, UnitName(unit)
        end
    end
    return false, nil
end

local function InspectAggro()
    if settings.damageOnly then return end
    if not settings.enabled or not settings.aggroEnabled
    or not inCombat or dead then
        ResetAggroState()
        return
    end
    local observationTime = GetNow()
    -- Alias events and the periodic check must not count one observation twice.
    if lastAggroObservation and observationTime - lastAggroObservation < 0.1 then return end
    lastAggroObservation = observationTime
    local seen, enemy = AggroEvidence()
    if seen then
        aggroMisses = 0
        aggroHits = math.min(2, aggroHits + 1)
        if aggroHits >= 2 and not aggroActive then
            aggroActive = true
            local now = type(GetTime) == "function" and GetTime() or 0
            if lastAggroAlert == nil
            or now - lastAggroAlert >= settings.cooldown then
                Announce("aggro", enemy)
                lastAggroAlert = now
            end
        end
    else
        aggroHits = 0
        aggroMisses = math.min(2, aggroMisses + 1)
        if aggroMisses >= 2 then aggroActive = false end
    end
end

local tickFrame = CreateFrame("Frame")
local function UpdatePolling()
    if settings.enabled and settings.aggroEnabled
    and not settings.damageOnly then
        tickFrame:SetScript("OnUpdate", function()
            if not inCombat or dead then return end
            aggroElapsed = aggroElapsed + (arg1 or 0)
            if aggroElapsed >= 0.75 then
                aggroElapsed = 0
                InspectAggro()
            end
        end)
    else
        tickFrame:SetScript("OnUpdate", nil)
        ResetAggroState()
    end
end

local function LoadSettings()
    PriestCompanionCharDB = PriestCompanionCharDB or {}
    local saved = PriestCompanionCharDB.aggroAnnouncer
    if type(saved) == "table" then
        local key, value
        for key, value in pairs(DEFAULTS) do
            if type(value) == "boolean"
            and type(saved[key]) == "boolean" then
                settings[key] = saved[key]
            end
        end
        settings.threshold = Clamp(
            saved.threshold or DEFAULTS.threshold, 1, MAX_NEAR_THRESHOLD)
        -- Normalize legacy 85-99% settings so future /reloads retain 84%.
        if saved.threshold ~= nil and saved.threshold ~= settings.threshold then
            saved.threshold = settings.threshold
        end
        settings.cooldown = Clamp(
            saved.cooldown or DEFAULTS.cooldown, 5, 120)
        if type(saved.channels) == "table" then
            for key in pairs(settings.channels) do
                if type(saved.channels[key]) == "boolean" then
                    settings.channels[key] = saved.channels[key]
                end
            end
        end
        if type(saved.messages) == "table" then
            for key, value in pairs(DEFAULT_MESSAGES) do
                settings.messages[key] = NormalizeMessage(
                    saved.messages[key], value)
            end
        end
    end
    loaded = true
    Rebaseline()
    UpdateActivityEvents()
    UpdatePolling()
end

function Aggro.GetOption(key)
    if DEFAULTS[key] ~= nil then return settings[key] end
    return nil
end
function Aggro.SetOption(key, value)
    if DEFAULTS[key] == nil then return false end
    if key == "threshold" then
        settings.threshold = Clamp(value, 1, MAX_NEAR_THRESHOLD)
    elseif key == "cooldown" then
        settings.cooldown = Clamp(value, 5, 120)
    else
        settings[key] = value and true or false
    end
    SaveSettings()
    -- Combat events may have been unsubscribed while disabled.
    if type(UnitAffectingCombat) == "function" then
        inCombat = UnitAffectingCombat("player") and true or false
    end
    Rebaseline()
    UpdateActivityEvents()
    UpdatePolling()
    return true
end
function Aggro.GetChannel(channel)
    return settings.channels[channel] == true
end
function Aggro.SetChannel(channel, value)
    if settings.channels[channel] == nil then return false end
    settings.channels[channel] = value and true or false
    SaveSettings()
    return true
end
function Aggro.GetMessage(kind)
    return settings.messages[kind]
end
function Aggro.GetDefaultMessage(kind)
    return DEFAULT_MESSAGES[kind]
end
function Aggro.SetMessage(kind, value)
    if DEFAULT_MESSAGES[kind] == nil then return nil end
    settings.messages[kind] = NormalizeMessage(
        value, DEFAULT_MESSAGES[kind])
    SaveSettings()
    return settings.messages[kind]
end
function Aggro.PreviewMessage(kind, draft)
    if DEFAULT_MESSAGES[kind] == nil then return nil end
    return FormatMessage(kind, draft, "Example Enemy")
end
function Aggro.ResetDefaults()
    settings = NewSettings()
    SaveSettings()
    Rebaseline()
    UpdateActivityEvents()
    UpdatePolling()
end

eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("VARIABLES_LOADED")
local aggroEvents = {
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS",
    "CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE",
    "CHAT_MSG_COMBAT_HOSTILEPLAYER_HITS",
    "CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE"
}
UpdateActivityEvents = function()
    local active = loaded and settings.enabled
    local aggroActiveNow = active and settings.aggroEnabled
    local healthActive = active and (settings.nearEnabled
        or (aggroActiveNow and settings.damageOnly))
    local lifeActive = active and (settings.deathEnabled
        or settings.nearEnabled or settings.aggroEnabled)
    local function Switch(name, enable)
        if enable then
            eventFrame:RegisterEvent(name)
        else
            eventFrame:UnregisterEvent(name)
        end
    end
    if aggroActiveNow and not settings.damageOnly and PC.Capabilities.SupportsEvent("UNIT_TARGET", 11810) then
        pcall(eventFrame.RegisterEvent, eventFrame, "UNIT_TARGET")
    else pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_TARGET") end
    local recapActive = active and settings.deathDiagnostics
        and type(C_DeathRecap) == "table" and type(C_DeathRecap.GetRecapEvents) == "function"
        and type(CombatLogGetCurrentEventInfo) == "function"
    if recapActive then pcall(eventFrame.RegisterEvent, eventFrame, "COMBAT_LOG_EVENT_UNFILTERED")
    else pcall(eventFrame.UnregisterEvent, eventFrame, "COMBAT_LOG_EVENT_UNFILTERED") end
    Switch("PLAYER_ENTERING_WORLD", active)
    Switch("UNIT_HEALTH", healthActive)
    Switch("UNIT_MAXHEALTH", healthActive)
    Switch("PLAYER_DEAD", lifeActive)
    Switch("PLAYER_ALIVE", lifeActive)
    Switch("PLAYER_UNGHOST", lifeActive)
    local i
    for i = 1, table.getn(aggroEvents) do
        local name = aggroEvents[i]
        local needed = aggroActiveNow
        if string.find(name, "CHAT_MSG_", 1, true) then
            needed = aggroActiveNow and settings.damageOnly
        end
        Switch(name, needed)
    end
end
eventFrame:SetScript("OnEvent", function()
    if event == "VARIABLES_LOADED" then
        LoadSettings()
    elseif event == "PLAYER_ENTERING_WORLD" then
        inCombat = type(UnitAffectingCombat) == "function"
            and UnitAffectingCombat("player") or false
        Rebaseline()
    elseif not loaded then
        return
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        ReportDeathRecap()
    elseif event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        ResetAggroState()
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
        ResetAggroState()
    elseif event == "UNIT_TARGET" then
        if settings.enabled and settings.aggroEnabled and not settings.damageOnly then InspectAggro() end
    elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        if arg1 == "player" then InspectHealth() end
    elseif event == "CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS"
    or event == "CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE"
    or event == "CHAT_MSG_COMBAT_HOSTILEPLAYER_HITS"
    or event == "CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE" then
        if DamageModeEnabled() then
            hostileHitAt = GetNow()
            ConfirmIncomingDamage()
        end
    elseif event == "PLAYER_DEAD" then
        if not dead and settings.enabled and settings.deathEnabled then
            Announce("death")
        end
        dead = true
        sampledHealth = false
        ResetAggroState()
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        dead = false
        Rebaseline()
    end
end)
