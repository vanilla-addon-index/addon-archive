-- PallyPower, OctoWoW edition.
-- Based on PallyPower TW Edition 1.066 (Aznamir; originally Sneakyfoot; Turtle WoW update by Rake/Xerron).
-- Written for the 1.12 client (Lua 5.0): no '#', no '%' operator, no varargs.

BINDING_HEADER_PALLYPOWER_HEADER = "Pally Power";
BINDING_NAME_TOGGLE = "Toggle Buff Bar";
BINDING_NAME_REPORT = "Report Assignments";
BINDING_NAME_PALLYPOWER_BUFF = PALLYPOWER_BINDING_BUFF;
BINDING_NAME_PALLYPOWER_AUTO = PALLYPOWER_BINDING_AUTO;

-- Shared with other addons and saved per character; names kept from upstream.
AllPallys = {};
PallyPower_Assignments = {};
PP_PerUser = {
    scalemain = 1,
    scalebar = 1,
    scanfreq = 10,
    scanperframe = 1,
    smartbuffs = 1,
}

PallyPower = {};
local PP = PallyPower

PP.OctoBuild = 1                 -- raised with every OctoWoW release; sent in PPVER
PP.PREFIX = "PLPWR"
PP.Duration = 30 * 60            -- Greater Blessings last 30 minutes (OctoWoW spell data)
PP.RebuffWindow = 5 * 60         -- /pp buff refreshes a blessing with less than this left
PP.LesserDuration = 10 * 60      -- normal blessings: one player, 10 minutes (OctoWoW spell data)
PP.LesserRebuffWindow = 2 * 60   -- /pp buff refreshes a normal blessing with less than this left
PP.SymbolItem = "item:21177:"    -- Symbol of Kings, the Greater Blessing reagent
PP.SymbolLow = 10                -- fewer Symbols than this: the bar title turns red and a notice is shown
PP.SoloOrder = { 1, 4, 0, 5, 3, 2 } -- out of a group: the first of these I know blesses me, until I pick another

PP.GreaterIcon = {
    [0] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofWisdom",
    [1] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings",
    [2] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofSalvation",
    [3] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofLight",
    [4] = "Interface\\Icons\\Spell_Magic_GreaterBlessingofKings",
    [5] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofSanctuary",
}
PP.LesserIcon = {
    [0] = "Interface\\Icons\\Spell_Holy_SealOfWisdom",
    [1] = "Interface\\Icons\\Spell_Holy_FistOfJustice",
    [2] = "Interface\\Icons\\Spell_Holy_SealOfSalvation",
    [3] = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02",
    [4] = "Interface\\Icons\\Spell_Magic_MageArmor",
    [5] = "Interface\\Icons\\Spell_Nature_LightningShield",
}
-- lower-cased icon path -> blessing id; icons do not depend on the client language
PP.GreaterByIcon = {}
PP.LesserByIcon = {}
PP.AnyByIcon = {}
for id = 0, 5 do
    PP.GreaterByIcon[string.lower(PP.GreaterIcon[id])] = id
    PP.LesserByIcon[string.lower(PP.LesserIcon[id])] = id
    PP.AnyByIcon[string.lower(PP.GreaterIcon[id])] = id
    PP.AnyByIcon[string.lower(PP.LesserIcon[id])] = id
end
-- the Blessing of Sanctuary icon is also Lightning Shield (shamans) and Shadowguard (priests)
PP.SharedIcon = string.lower(PP.LesserIcon[5])
-- talents that raise a blessing, found by their icon
PP.TalentIcon = {
    ["interface\\icons\\spell_holy_spiritualguidence"] = { 0, 1 }, -- OctoWoW: Improved Blessings (Might and Wisdom)
    ["interface\\icons\\spell_holy_fistofjustice"] = { 1 },        -- 1.12: Improved Blessing of Might
    ["interface\\icons\\spell_holy_sealofwisdom"] = { 0 },         -- 1.12: Improved Blessing of Wisdom
}
-- UnitClass() second value -> class id used by the grid
PP.ClassToken = { WARRIOR = 0, ROGUE = 1, PRIEST = 2, DRUID = 3, PALADIN = 4, HUNTER = 5, MAGE = 6, WARLOCK = 7, SHAMAN = 8 }
PP.ClassKey = { [0] = "warrior", "rogue", "priest", "druid", "paladin", "hunter", "mage", "warlock", "shaman" }
PP.BlessingKey = { [0] = "wisdom", "might", "salvation", "light", "kings", "sanctuary" }
-- default auto-assign order per class (blessing ids, best first)
PP.DefaultPrio = {
    [0] = { 1, 4, 3, 2, 5 },    -- Warrior: Might, Kings, Light, Salvation, Sanctuary
    [1] = { 1, 4, 2, 3, 5 },    -- Rogue: Might, Kings, Salvation, Light, Sanctuary
    [2] = { 2, 0, 4, 3, 5 },    -- Priest: Salvation, Wisdom, Kings, Light, Sanctuary
    [3] = { 2, 0, 4, 3, 1, 5 }, -- Druid: Salvation, Wisdom, Kings, Light, Might, Sanctuary
    [4] = { 2, 0, 4, 3, 1, 5 }, -- Paladin
    [5] = { 2, 1, 4, 0, 3, 5 }, -- Hunter: Salvation, Might, Kings, Wisdom, Light, Sanctuary
    [6] = { 2, 0, 4, 3, 5 },    -- Mage
    [7] = { 2, 4, 0, 3, 5 },    -- Warlock: Salvation, Kings, Wisdom, Light, Sanctuary
    [8] = { 2, 0, 4, 3, 1, 5 }, -- Shaman
}

PallyPower_ClassTexture = {};
PallyPower_ClassTexture[0] = "Interface\\AddOns\\PallyPower\\Icons\\Warrior";
PallyPower_ClassTexture[1] = "Interface\\AddOns\\PallyPower\\Icons\\Rogue";
PallyPower_ClassTexture[2] = "Interface\\AddOns\\PallyPower\\Icons\\Priest";
PallyPower_ClassTexture[3] = "Interface\\AddOns\\PallyPower\\Icons\\Druid";
PallyPower_ClassTexture[4] = "Interface\\AddOns\\PallyPower\\Icons\\Paladin";
PallyPower_ClassTexture[5] = "Interface\\AddOns\\PallyPower\\Icons\\Hunter";
PallyPower_ClassTexture[6] = "Interface\\AddOns\\PallyPower\\Icons\\Mage";
PallyPower_ClassTexture[7] = "Interface\\AddOns\\PallyPower\\Icons\\Warlock";
PallyPower_ClassTexture[8] = "Interface\\AddOns\\PallyPower\\Icons\\Shaman";

-- runtime state
PP.initialized = false
PP.isPally = nil
PP.symbols = 0
PP.nextScan = 10
PP.scanInfo = nil
PP.scanners = nil
PP.currentBuffs = {}   -- [class][unit] = { name, visible, [blessing] = true }
PP.expiry = {}         -- ["blessing:class"] = GetTime() when my blessing runs out
PP.warned = {}         -- ["blessing:class"] = true once the expiry warning was shown
PP.recent = {}         -- ["blessing:class"] = { time, units = { [unit] = true } } for re-clicks
PP.skipUntil = {}      -- [class] = GetTime() before which /pp buff leaves the class alone
PP.pending = nil       -- the cast waiting for confirmation
PP.outQueue = {}
PP.sendWait = 0
PP.syncAt = nil
PP.syncAsk = nil
PP.versionDue = nil
PP.lastSelf = nil
PP.groupSize = 0
PP.newerSeen = nil
PP.tick = 1
PP.gridNext = 0
PP.lastLesserWarn = 0
PP.symbolState = nil   -- "ok", "low" or "out" once checked in this group
PP.debug = nil

local function PP_Debug(text)
    if PP.debug then
        DEFAULT_CHAT_FRAME:AddMessage("[PP] " .. (text or "(nil)"), 1, 0, 0);
    end
end

local function PP_Me()
    return UnitName("player")
end

-- in a battleground, RAID and PARTY messages go to the group you had before you entered; the battleground raid
-- is reached on BATTLEGROUND
local function PP_InBattleground()
    if not GetBattlefieldStatus then
        return false
    end
    for i = 1, (MAX_BATTLEFIELD_QUEUES or 3) do
        local status, mapName = GetBattlefieldStatus(i)
        if status == "active" and mapName ~= "Eastern Kingdoms" and mapName ~= "Kalimdor" then
            return true
        end
    end
    return false
end

local function PP_Channel()
    if GetNumRaidMembers() > 0 then
        if PP_InBattleground() then
            return "BATTLEGROUND"
        end
        return "RAID"
    end
    if GetNumPartyMembers() > 0 then
        return "PARTY"
    end
    return nil
end

-- a message from the group we are blessing (not from the group left outside a battleground)
local function PP_FromMyGroup(channel)
    if PP_InBattleground() then
        return channel == "BATTLEGROUND"
    end
    return channel == "PARTY" or channel == "RAID"
end

local function PP_CVar(name)
    if not GetCVar then
        return nil
    end
    local ok, value = pcall(GetCVar, name)
    if ok then
        return value
    end
    return nil
end

local function PP_InGroup()
    return PP_Channel() ~= nil
end

local function PP_IsLeaderOrAssist()
    if GetNumRaidMembers() > 0 then
        return IsRaidLeader() or IsRaidOfficer()
    end
    if GetNumPartyMembers() > 0 then
        return IsPartyLeader()
    end
    return false
end

local function PP_RankNumber(rank)
    local _, _, n = string.find(rank or "", "(%d+)")
    n = tonumber(n) or 1
    if n > 9 then
        n = 9
    end
    return n
end

local function PP_UnitClassID(unit)
    local _, token = UnitClass(unit)
    local id = token and PP.ClassToken[token]
    return id or -1
end

-- units of the current group; the player is part of it
local function PP_GroupUnits()
    local units = {}
    local n = GetNumRaidMembers()
    if n > 0 then
        for i = 1, n do
            table.insert(units, "raid" .. i)
        end
    else
        table.insert(units, "player")
        for i = 1, GetNumPartyMembers() do
            table.insert(units, "party" .. i)
        end
    end
    return units
end

local function PP_Key(buffID, classID)
    return buffID .. ":" .. classID
end

local function PP_LesserKey(buffID, classID, name)
    return buffID .. ":" .. classID .. ":" .. name
end

-- what a paladin can cast of a blessing: the Greater one, the normal one, or both
local function PP_Can(info, buffID)
    if not info then
        return nil, nil
    end
    return info[buffID], info.lesser and info.lesser[buffID]
end

-- my own: a Greater Blessing needs a Symbol of Kings, so with none left the normal blessing is used
local function PP_MyCan(buffID)
    local greater, lesser = PP_Can(AllPallys[PP_Me()], buffID)
    if greater and lesser and PP.symbols == 0 then
        greater = nil
    end
    return greater, lesser
end

-- a paladin who knows at least one Greater Blessing (level 52 and up) and so uses Symbols of Kings
local function PP_KnowsGreater(info)
    if not info then
        return false
    end
    for id = 0, 5 do
        if info[id] then
            return true
        end
    end
    return false
end

-- out of a group, with the option on, the buff bar shows the blessing I put on myself
local function PP_Solo()
    return PP.isPally and PP_PerUser.solobar and not PP_InGroup() and true or false
end

-- in a group, or alone with the bar shown: scan, update the bar, warn
local function PP_Active()
    return PP_InGroup() or PP_Solo()
end

-- the blessing I put on myself out of a group: the one I picked, if I know it, else the first I know of PP.SoloOrder
local function PP_SoloBlessing()
    local info = AllPallys[PP_Me()]
    local picked = tonumber(PP_PerUser.soloblessing)
    if picked then
        local greater, lesser = PP_Can(info, picked)
        if greater or lesser then
            return picked
        end
    end
    for k = 1, table.getn(PP.SoloOrder) do
        local greater, lesser = PP_Can(info, PP.SoloOrder[k])
        if greater or lesser then
            return PP.SoloOrder[k]
        end
    end
    return nil
end

-- my assignments: the group's in a group; alone, my own class gets my solo blessing
local function PP_MyAssign()
    if PP_InGroup() then
        return PallyPower_Assignments[PP_Me()]
    end
    local buffID = PP_SoloBlessing()
    local class = PP_UnitClassID("player")
    if not buffID or class < 0 then
        return nil
    end
    local assign = {}
    assign[class] = buffID
    return assign
end

local function PP_Remaining(buffID, classID)
    local ends = PP.expiry[PP_Key(buffID, classID)]
    if not ends then
        return nil
    end
    return ends - GetTime()
end

-- the earliest of my running normal blessings on players of a class who are in the group
local function PP_LesserLeft(buffID, classID)
    local members = PP.currentBuffs[classID]
    local now = GetTime()
    local soonest
    if members then
        for unit, stats in pairs(members) do
            local ends = PP.expiry[PP_LesserKey(buffID, classID, stats.name)]
            if ends and ends > now and (not soonest or ends < soonest) then
                soonest = ends
            end
        end
    end
    if not soonest then
        return nil
    end
    return soonest - now
end

-- what the buff bar shows: whichever of my blessings on the class runs out first
local function PP_ClassLeft(buffID, classID)
    local greater = PP_Remaining(buffID, classID)
    local lesser = PP_LesserLeft(buffID, classID)
    if greater and greater <= 0 then
        greater = nil
    end
    if greater and lesser then
        return math.min(greater, lesser)
    end
    return greater or lesser
end

local function PP_InClass(classID, name)
    local members = PP.currentBuffs[classID]
    if members then
        for unit, stats in pairs(members) do
            if stats.name == name then
                return true
            end
        end
    end
    return false
end

-- my normal blessings on these players were replaced (a paladin keeps one blessing per player)
local function PP_ClearLesser(classID, name)
    for key in pairs(PP.expiry) do
        local _, _, c, n = string.find(key, "^%d+:(%d+):(.+)$")
        if c and tonumber(c) == classID and (not name or n == name) then
            PP.expiry[key] = nil
            PP.warned[key] = nil
        end
    end
end

local function PP_ScheduleSync(delay, ask)
    local t = GetTime() + delay
    if not PP.syncAt or t < PP.syncAt then
        PP.syncAt = t
    end
    if ask then
        PP.syncAsk = true
    end
end

function PallyPower_ShowFeedback(msg, r, g, b, a)
    if PP_PerUser.chatfeedback then
        DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. msg, r, g, b, a)
    else
        UIErrorsFrame:AddMessage(msg, r, g, b, a)
    end
end

local function PP_Alert(msg)
    if RaidWarningFrame then
        RaidWarningFrame:AddMessage(msg, 1, 0.82, 0)
    else
        UIErrorsFrame:AddMessage(msg, 1, 0.82, 0, 1)
    end
    DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. msg, 1, 0.82, 0)
    if PP_PerUser.warnsound then
        PlaySound("RaidWarning")
    end
end

-- quieter than an alert: middle of the screen and chat, no sound
local function PP_Notice(msg)
    UIErrorsFrame:AddMessage(msg, 1, 0.5, 0.2, 1)
    DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. msg, 1, 0.5, 0.2)
end

--[[ Settings ]]--

local function PP_LoadSettings()
    if type(PP_PerUser) ~= "table" then
        PP_PerUser = {}
    end
    local base = { scalemain = 1, scalebar = 1, scanfreq = 10, scanperframe = 1 }
    for k, v in pairs(base) do
        if PP_PerUser[k] == nil then
            PP_PerUser[k] = v
        end
    end
    -- new options get their default once; afterwards nil means the player switched them off
    if not PP_PerUser.octo then
        PP_PerUser.octo = 1
        PP_PerUser.expirewarn = 1
        PP_PerUser.warnsecs = 60
        PP_PerUser.warnsound = 1
    end
    if not PP_PerUser.octo2 then
        PP_PerUser.octo2 = 1
        PP_PerUser.solobar = 1
    end
    -- my blessing timers survive a reload: GetTime() keeps counting while the computer runs
    local now = GetTime()
    local kept = {}
    if type(PP_PerUser.expiry) == "table" then
        for key, ends in pairs(PP_PerUser.expiry) do
            if type(ends) == "number" and ends > now and ends - now <= PP.Duration + 5 then
                kept[key] = ends
            end
        end
    end
    PP.expiry = kept
    PP_PerUser.expiry = kept
    if type(PallyPower_Assignments) ~= "table" then
        PallyPower_Assignments = {}
    end
    PP.nextScan = PP_PerUser.scanfreq
end

function PallyPower_SetOption(opt, value)
    PP_PerUser[opt] = value
end

--[[ Messages ]]--

function PallyPower_SendMessage(msg)
    if not PP_Channel() then
        return
    end
    table.insert(PP.outQueue, msg)
end

-- one message every 0.05 s so a full auto-assign does not leave in one burst
local function PP_FlushQueue(elapsed)
    PP.sendWait = PP.sendWait - elapsed
    if PP.sendWait > 0 then
        return
    end
    local msg = PP.outQueue[1]
    if not msg then
        return
    end
    table.remove(PP.outQueue, 1)
    local channel = PP_Channel()
    if channel then
        SendAddonMessage(PP.PREFIX, msg, channel)
        PP_Debug("sent " .. msg)
    end
    PP.sendWait = 0.05
end

local function PP_SendVersion()
    PallyPower_SendMessage("PPVER " .. PP.OctoBuild .. " " .. PallyPower_Version)
end

local function PP_SelfMessage()
    local me = PP_Me()
    local RankInfo = AllPallys[me]
    if not RankInfo then
        return nil
    end
    local msg = "SELF "
    for id = 0, 5 do
        local info = RankInfo[id]
        if not info then
            msg = msg .. "nn"
        else
            msg = msg .. math.min(info.rank, 9) .. math.min(info.talent, 9)
        end
    end
    msg = msg .. "@"
    local assign = PallyPower_Assignments[me]
    for id = 0, 8 do
        local a = assign and assign[id]
        if not a or a < 0 then
            msg = msg .. "n"
        else
            msg = msg .. a
        end
    end
    -- normal blessings after '#'; older versions stop reading at the '#'
    msg = msg .. "#"
    local lesser = RankInfo.lesser or {}
    for id = 0, 5 do
        local info = lesser[id]
        if not info then
            msg = msg .. "nn"
        else
            msg = msg .. math.min(info.rank, 9) .. math.min(info.talent or 0, 9)
        end
    end
    return msg
end

function PallyPower_SendSelf(force)
    if not PP.initialized then
        PallyPower_ScanSpells()
    end
    local msg = PP_SelfMessage()
    if not msg or not PP_Channel() then
        return
    end
    if force or msg ~= PP.lastSelf then
        PP.lastSelf = msg
        PallyPower_SendMessage(msg)
        PallyPower_SendMessage("SYMCOUNT " .. PP.symbols)
    end
end

function PallyPower_RequestSend()
    PallyPower_SendMessage("REQ")
end

function PallyPower_ParseMessage(sender, msg)
    if not sender or not msg or sender == PP_Me() then
        return
    end
    if msg == "REQ" then
        -- answer within a second; REQs that arrive together (a raid forming) get one answer
        PP_ScheduleSync(1, false)
        PP.versionDue = true
        return
    end
    if string.find(msg, "^SELF") then
        local _, _, numbers, assign, lesser = string.find(msg, "^SELF ([0-9n]*)@?([0-9n]*)#?([0-9n]*)")
        if not numbers then
            return
        end
        local info = {}
        if AllPallys[sender] then
            info.symbols = AllPallys[sender].symbols
        end
        for id = 0, 5 do
            local rank = string.sub(numbers, id * 2 + 1, id * 2 + 1)
            local talent = string.sub(numbers, id * 2 + 2, id * 2 + 2)
            if rank ~= "" and rank ~= "n" then
                info[id] = { rank = tonumber(rank) or 1, talent = tonumber(talent) or 0 }
            end
        end
        -- older versions do not send normal blessings
        if lesser and lesser ~= "" then
            info.lesser = {}
            for id = 0, 5 do
                local rank = string.sub(lesser, id * 2 + 1, id * 2 + 1)
                local talent = string.sub(lesser, id * 2 + 2, id * 2 + 2)
                if rank ~= "" and rank ~= "n" then
                    info.lesser[id] = { rank = tonumber(rank) or 1, talent = tonumber(talent) or 0 }
                end
            end
        end
        AllPallys[sender] = info
        local row = {}
        for id = 0, 8 do
            row[id] = tonumber(string.sub(assign or "", id + 1, id + 1)) or -1
        end
        PallyPower_Assignments[sender] = row
        PallyPower_UpdateUI()
        return
    end
    if string.find(msg, "^ASSIGN ") then
        local _, _, name, class, skill = string.find(msg, "^ASSIGN (%S+) (%S+) (%S+)")
        class = tonumber(class)
        skill = tonumber(skill)
        if not name or not class or not skill or class < 0 or class > 8 or skill < -1 or skill > 5 then
            return
        end
        if name ~= sender and not PallyPower_CheckRaidLeader(sender) then
            return
        end
        if not PallyPower_Assignments[name] then
            PallyPower_Assignments[name] = {}
        end
        PallyPower_Assignments[name][class] = skill
        PallyPower_UpdateUI()
        return
    end
    if string.find(msg, "^MASSIGN ") then
        local _, _, name, skill = string.find(msg, "^MASSIGN (%S+) (%S+)")
        skill = tonumber(skill)
        if not name or not skill or skill < -1 or skill > 5 then
            return
        end
        if name ~= sender and not PallyPower_CheckRaidLeader(sender) then
            return
        end
        if not PallyPower_Assignments[name] then
            PallyPower_Assignments[name] = {}
        end
        for class = 0, 8 do
            PallyPower_Assignments[name][class] = skill
        end
        PallyPower_UpdateUI()
        return
    end
    if string.find(msg, "^SYMCOUNT") then
        local _, _, count = string.find(msg, "^SYMCOUNT (%d+)")
        if AllPallys[sender] then
            AllPallys[sender].symbols = tonumber(count) or 0
        else
            PP_ScheduleSync(1, true) -- a paladin we do not know yet: ask everyone
        end
        return
    end
    if string.find(msg, "^CLEAR") then
        PallyPower_Clear(true, sender)
        return
    end
    if string.find(msg, "^PPVER ") then
        local _, _, build, version = string.find(msg, "^PPVER (%d+) ?(%S*)")
        build = tonumber(build)
        if build and build > PP.OctoBuild and not PP.newerSeen then
            PP.newerSeen = true
            if not version or version == "" then
                version = build
            end
            DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. string.format(PallyPower_NewerVersion, version), 1, 0.82, 0)
        end
        return
    end
end

--[[ Events ]]--

local function PP_GroupChanged()
    local size = GetNumRaidMembers()
    if size == 0 then
        size = GetNumPartyMembers()
    end
    -- forget paladins who left, unless the roster is still loading
    local names = {}
    local complete = true
    local units = PP_GroupUnits()
    for i = 1, table.getn(units) do
        local name = UnitName(units[i])
        if not name or name == UNKNOWNOBJECT or name == UKNOWNBEING then
            complete = false
        else
            names[name] = true
        end
    end
    names[PP_Me()] = true
    if complete or size == 0 then
        for name in pairs(AllPallys) do
            if not names[name] then
                AllPallys[name] = nil
            end
        end
    end
    if size == 0 then
        PP.groupSize = 0
        PP.lastSelf = nil
        PP.symbolState = nil
        PP.scanInfo = nil
        PP.currentBuffs = {}
        PP.outQueue = {}
        if PP.nextScan > 0.5 then
            PP.nextScan = 0.5 -- alone: read my own buffs for the bar soon
        end
        PallyPower_UpdateUI()
        return
    end
    if PP.groupSize == 0 then
        PP.currentBuffs = {}      -- what was read while alone is about "player", not the group's units
        PP_ScheduleSync(2, true)  -- we joined: say who we are and ask the others
    elseif size > PP.groupSize then
        PP_ScheduleSync(3, false) -- someone joined: tell them who we are
    end
    PP.groupSize = size
    PP.scanInfo = nil             -- unit ids moved; scan again from the start
    if PP.nextScan > 0.5 then
        PP.nextScan = 0.5
    end
    PallyPower_UpdateUI()
end

-- the blessings a player has, from anyone, found by icon. Every buff is read: the castable-only list would leave out
-- blessings this paladin has not learned, such as the Greater Blessings for a paladin below level 52. The Sanctuary icon
-- is shared with Lightning Shield and Shadowguard, so on shamans and priests it counts only if the castable-only list
-- shows it too.
local function PP_ReadBlessings(unit, classID, out)
    local shared = false
    local j = 1
    while true do
        local icon = UnitBuff(unit, j)
        if not icon then
            break
        end
        icon = string.lower(icon)
        local id = PP.AnyByIcon[icon]
        if id then
            if icon == PP.SharedIcon and (classID == 8 or classID == 2) then
                shared = true
            else
                out[id] = true
            end
        end
        j = j + 1
    end
    if shared then
        j = 1
        while true do
            local icon = UnitBuff(unit, j, true)
            if not icon then
                break
            end
            if string.lower(icon) == PP.SharedIcon then
                out[5] = true
                break
            end
            j = j + 1
        end
    end
    return out
end

local function PP_UnitHasBlessing(unit, buffID, classID)
    return PP_ReadBlessings(unit, classID, {})[buffID] == true
end

-- a cast counts once a second has passed without a failure, or the target shows the blessing
local function PP_ResolvePending()
    local p = PP.pending
    PP.pending = nil
    if p.failed and not PP_UnitHasBlessing(p.unit, p.buffID, p.classID) then
        if PP.recent[p.key] then
            PP.recent[p.key].units[p.unit] = nil
        end
        local who = PallyPower_ClassID[p.classID]
        if p.lesser then
            who = p.name
        end
        PallyPower_ShowFeedback(string.format(PallyPower_CastFailed, PallyPower_BlessingID[p.buffID], who), 1, 0.3, 0.3)
        return
    end
    local key
    if p.lesser then
        PP_ClearLesser(p.classID, p.name)
        key = PP_LesserKey(p.buffID, p.classID, p.name)
        PP.expiry[key] = p.time + PP.LesserDuration
    else
        PP_ClearLesser(p.classID) -- the Greater Blessing replaced my normal ones on that class
        key = PP_Key(p.buffID, p.classID)
        PP.expiry[key] = p.time + PP.Duration
    end
    PP.warned[key] = nil
    PallyPower_UpdateUI()
end

local function PP_CheckExpiry()
    if not PP_PerUser.expirewarn or not PP.isPally or not PP_Active() then
        return
    end
    local assign = PP_MyAssign()
    if not assign then
        return
    end
    local warnsecs = tonumber(PP_PerUser.warnsecs) or 60
    for class = 0, 8 do
        local buffID = assign[class]
        local members = PP.currentBuffs[class]
        if buffID and buffID >= 0 and members and next(members) then
            local key = PP_Key(buffID, class)
            local left = PP_Remaining(buffID, class)
            if left and left > 0 and left <= warnsecs and not PP.warned[key] then
                PP.warned[key] = true
                PP_Alert(string.format(PallyPower_ExpireWarn, PallyPower_BlessingID[buffID], PallyPower_ClassID[class], math.floor(left + 0.5)))
            end
        end
    end
    -- normal blessings, per player; one alert per 15 s, so a party blessed together gives one warning
    local now = GetTime()
    for key, ends in pairs(PP.expiry) do
        local _, _, b, c, name = string.find(key, "^(%d+):(%d+):(.+)$")
        b = tonumber(b)
        c = tonumber(c)
        if b and c then
            local left = ends - now
            if left <= 0 then
                PP.expiry[key] = nil
                PP.warned[key] = nil
            elseif left <= warnsecs and not PP.warned[key] and assign[c] == b and PP_InClass(c, name) then
                PP.warned[key] = true
                if now - PP.lastLesserWarn >= 15 then
                    PP.lastLesserWarn = now
                    PP_Alert(string.format(PallyPower_ExpireWarn, PallyPower_BlessingID[b], name, math.floor(left + 0.5)))
                end
            end
        end
    end
end

-- a blessing that is gone (death, dispel, replaced) takes my timer with it, so no warning or time is shown for it.
-- Only players in sight count, and only a cast more than 5 s old: the buff may not have shown yet.
local function PP_DropStaleTimers(buffs)
    local now = GetTime()
    for key, ends in pairs(PP.expiry) do
        local _, _, b, c, name = string.find(key, "^(%d+):(%d+):?(.*)$")
        b = tonumber(b)
        c = tonumber(c)
        local members = c and buffs[c]
        if b and members then
            local duration = PP.Duration
            if name ~= "" then
                duration = PP.LesserDuration
            end
            if ends - duration < now - 5 then
                local seen, has = false, false
                for unit, stats in pairs(members) do
                    if stats.visible and (name == "" or stats.name == name) then
                        seen = true
                        if stats[b] then
                            has = true
                        end
                    end
                end
                if seen and not has then
                    PP.expiry[key] = nil
                    PP.warned[key] = nil
                end
            end
        end
    end
end

function PallyPower_OnLoad()
    this:RegisterEvent("VARIABLES_LOADED");
    this:RegisterEvent("SPELLS_CHANGED");
    this:RegisterEvent("CHARACTER_POINTS_CHANGED");
    this:RegisterEvent("PLAYER_ENTERING_WORLD");
    this:RegisterEvent("CHAT_MSG_ADDON");
    this:RegisterEvent("CHAT_MSG_COMBAT_FRIENDLY_DEATH");
    this:RegisterEvent("PLAYER_LOGIN");
    this:RegisterEvent("PARTY_MEMBERS_CHANGED");
    this:RegisterEvent("RAID_ROSTER_UPDATE");
    this:RegisterEvent("SPELLCAST_FAILED");
    this:RegisterEvent("SPELLCAST_INTERRUPTED");
    this:SetBackdropColor(0.0, 0.0, 0.0, 0.5);
    this:SetScale(1);
    SlashCmdList["PALLYPOWER"] = function(msg)
        PallyPower_SlashCommandHandler(msg)
    end
    -- runs while every PallyPower window is hidden too
    PP.driver = CreateFrame("Frame")
    PP.driver:SetScript("OnUpdate", function()
        PallyPower_OnUpdate(arg1)
    end)
end

function PallyPower_OnUpdate(elapsed)
    elapsed = elapsed or 0
    local now = GetTime()
    PP_FlushQueue(elapsed)
    if PP.syncAt and now >= PP.syncAt then
        PP.syncAt = nil
        if PP_InGroup() then
            if PP.isPally or not PP.initialized then
                PallyPower_ScanSpells()
                PallyPower_SendSelf(true)
            end
            if PP.syncAsk then
                PallyPower_RequestSend()
            end
            if PP.syncAsk or PP.versionDue then
                PP_SendVersion()
            end
        end
        PP.syncAsk = nil
        PP.versionDue = nil
    end
    if PP.pending and now - PP.pending.time >= 1 then
        PP_ResolvePending()
    end
    PP.nextScan = PP.nextScan - elapsed
    if PP.nextScan < 0 and PP.isPally and PP_Active() then
        PP_Debug("Scanning");
        PallyPower_ScanRaid()
        if not PP.scanInfo then
            PallyPower_UpdateUI()
        end
    end
    PP.tick = PP.tick - elapsed
    if PP.tick <= 0 then
        PP.tick = 1
        PP_CheckExpiry()
        if PP.isPally and PP_Active() then
            PallyPower_UpdateUI()
        end
    end
end

function PallyPower_OnEvent(event)
    if event == "VARIABLES_LOADED" then
        PP_LoadSettings()
        return
    end
    if event == "SPELLS_CHANGED" or event == "CHARACTER_POINTS_CHANGED" then
        PallyPower_ScanSpells()
        PallyPower_SendSelf(false)
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if not PallyPower_Assignments[PP_Me()] then
            PallyPower_Assignments[PP_Me()] = {};
        end
        PallyPower_ScanSpells()
        PP_GroupChanged()
        return
    end
    if event == "CHAT_MSG_ADDON" then
        if arg1 == PP.PREFIX and PP_FromMyGroup(arg3) then
            PallyPower_ParseMessage(arg4, arg2)
        end
        return
    end
    if event == "CHAT_MSG_COMBAT_FRIENDLY_DEATH" then
        if PP.nextScan > 1 then
            PP.nextScan = 1
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        PallyPower_UpdateUI()
        return
    end
    if event == "PARTY_MEMBERS_CHANGED" or event == "RAID_ROSTER_UPDATE" then
        PP_GroupChanged()
        return
    end
    if event == "SPELLCAST_FAILED" or event == "SPELLCAST_INTERRUPTED" then
        if PP.pending then
            PP.pending.failed = true
        end
        return
    end
end

--[[ Spells, talents, reagents ]]--

function PallyPower_ScanSpells()
    local _, class = UnitClass("player")
    if class ~= "PALADIN" then
        PP_Debug("Not a paladin: " .. (class or "?"));
        PP.isPally = nil
        PP.initialized = true
        return
    end
    -- Greater and normal blessings in the spellbook, found by icon
    local RankInfo = { lesser = {} }
    local i = 1
    while true do
        local spellName, spellRank = GetSpellName(i, BOOKTYPE_SPELL)
        if not spellName then
            break
        end
        local texture = GetSpellTexture(i, BOOKTYPE_SPELL)
        texture = texture and string.lower(texture)
        local list = RankInfo
        local id = texture and PP.GreaterByIcon[texture]
        if not id then
            list = RankInfo.lesser
            id = texture and PP.LesserByIcon[texture]
        end
        if id then
            local rank = PP_RankNumber(spellRank)
            if not list[id] or rank >= list[id].rank then
                list[id] = { rank = rank, id = i, name = spellName, talent = 0 }
            end
        end
        i = i + 1
    end
    -- talent ranks that improve a blessing
    for t = 1, (GetNumTalentTabs() or 0) do
        for n = 1, (GetNumTalents(t) or 0) do
            local talentName, icon, _, _, currRank = GetTalentInfo(t, n)
            local ids = icon and PP.TalentIcon[string.lower(icon)]
            if not ids and talentName then
                if talentName == "Improved Blessings" then
                    ids = { 0, 1 }
                else
                    local _, _, bless = string.find(talentName, PallyPower_BlessingTalentSearch)
                    for bid = 0, 5 do
                        if bless and PallyPower_BlessingID[bid] == bless then
                            ids = { bid }
                        end
                    end
                end
            end
            if ids and currRank and currRank > 0 then
                for k = 1, table.getn(ids) do
                    local both = { RankInfo[ids[k]], RankInfo.lesser[ids[k]] }
                    for m = 1, 2 do
                        local info = both[m]
                        if info and currRank > info.talent then
                            info.talent = currRank
                        end
                    end
                end
            end
        end
    end
    local me = PP_Me()
    if AllPallys[me] then
        RankInfo.symbols = AllPallys[me].symbols
    end
    AllPallys[me] = RankInfo
    PP.isPally = true
    PP.initialized = true
    PallyPower_ScanInventory()
end

-- in a group, say once when the Symbols of Kings run low or run out (again after more were bought)
local PP_SymbolRank = { ok = 0, low = 1, out = 2 }
local function PP_CheckSymbols()
    if not PP_InGroup() or not PP_KnowsGreater(AllPallys[PP_Me()]) then
        return
    end
    local state = "ok"
    if PP.symbols == 0 then
        state = "out"
    elseif PP.symbols < PP.SymbolLow then
        state = "low"
    end
    local before = PP.symbolState and PP_SymbolRank[PP.symbolState] or 0
    PP.symbolState = state
    if PP_SymbolRank[state] <= before then
        return
    end
    if state == "out" then
        PP_Notice(PallyPower_SymbolsOut)
    else
        PP_Notice(string.format(PallyPower_SymbolsLow, PP.symbols))
    end
end

function PallyPower_ScanInventory()
    if not PP.isPally then
        return
    end
    PP_Debug("Scanning for symbols");
    local old = PP.symbols
    local count = 0
    for bag = 0, 4 do
        local slots = GetContainerNumSlots(bag)
        if slots then
            for slot = 1, slots do
                local link = GetContainerItemLink(bag, slot)
                if link and string.find(link, PP.SymbolItem, 1, true) then
                    local _, n = GetContainerItemInfo(bag, slot)
                    count = count + (n or 0)
                end
            end
        end
    end
    PP.symbols = count
    if AllPallys[PP_Me()] then
        AllPallys[PP_Me()].symbols = count
    end
    if count ~= old then
        PallyPower_SendMessage("SYMCOUNT " .. count)
    end
    PP_CheckSymbols()
end

function PallyPower_ScanRaid()
    if not PP.isPally or not PP_Active() then
        return
    end
    if not PP.scanInfo then
        PP.scanInfo = {}
        PP.scanners = PP_GroupUnits()
    end
    local tests = PP_PerUser.scanperframe or 1
    while PP.scanners[1] do
        local unit = PP.scanners[1]
        local name = UnitName(unit)
        local cid = PP_UnitClassID(unit)
        if name and cid >= 0 then
            if not PP.scanInfo[cid] then
                PP.scanInfo[cid] = {}
            end
            PP.scanInfo[cid][unit] = PP_ReadBlessings(unit, cid, { name = name, visible = UnitIsVisible(unit) })
        end
        table.remove(PP.scanners, 1)
        tests = tests - 1
        if tests <= 0 then
            return
        end
    end
    PP_DropStaleTimers(PP.scanInfo)
    PP.currentBuffs = PP.scanInfo
    PP.scanInfo = nil
    PP.nextScan = PP_PerUser.scanfreq or 10
    PallyPower_ScanInventory()
end

function PallyPower_GetClassID(class)
    for id = 0, 8 do
        if PallyPower_ClassID[id] == class then
            return id
        end
    end
    local id = PP.ClassToken[string.upper(class or "")]
    return id or -1
end

function PallyPower_GetBuffTextureID(text)
    local id = text and PP.AnyByIcon[string.lower(text)]
    return id or -2
end

--[[ Display ]]--

function PallyPower_FormatTime(time)
    if not time or time < 0 then
        return "";
    end
    local mins = math.floor(time / 60)
    local secs = math.floor(time - (mins * 60))
    return string.format("%d:%02d", mins, secs);
end

local function PP_SortedPallys()
    local me = PP_Me()
    local list = {}
    for name in pairs(AllPallys) do
        if name ~= me then
            table.insert(list, name)
        end
    end
    table.sort(list)
    if AllPallys[me] then
        table.insert(list, 1, me)
    end
    return list
end

function PallyPowerGrid_Update()
    if not PallyPowerFrame:IsVisible() then
        return
    end
    local now = GetTime()
    if now < PP.gridNext then
        return
    end
    PP.gridNext = now + 0.1
    if not PP.initialized then
        PallyPower_ScanSpells()
    end
    PallyPowerFrame:SetScale(PP_PerUser.scalemain or 1);
    local list = PP_SortedPallys()
    local numPallys = math.min(table.getn(list), 12)
    for i = 1, numPallys do
        local name = list[i]
        local skills = AllPallys[name]
        local row = "PallyPowerFramePlayer" .. i
        getglobal(row .. "Name"):SetText(name)
        local symbols = ""
        if PP_KnowsGreater(skills) then
            symbols = skills.symbols or ""
        end
        getglobal(row .. "Symbols"):SetText(symbols)
        getglobal(row .. "Symbols"):SetTextColor(1, 1, 0.5)
        if PallyPower_CanControl(name) then
            getglobal(row .. "Name"):SetTextColor(1, 1, 1)
        elseif PallyPower_CheckRaidLeader(name) then
            getglobal(row .. "Name"):SetTextColor(0, 1, 0)
        else
            getglobal(row .. "Name"):SetTextColor(1, 0, 0)
        end
        for id = 0, 5 do
            -- Greater Blessing rank in gold; grey when the paladin has only the normal blessing
            local greater, lesser = PP_Can(skills, id)
            local skill = greater or lesser
            if skill then
                getglobal(row .. "Icon" .. id):Show()
                getglobal(row .. "Skill" .. id):Show()
                local txt = skill.rank
                if (skill.talent or 0) > 0 then
                    txt = txt .. "+" .. skill.talent
                end
                getglobal(row .. "Skill" .. id):SetText(txt)
                if greater then
                    getglobal(row .. "Skill" .. id):SetTextColor(1, 0.82, 0)
                else
                    getglobal(row .. "Skill" .. id):SetTextColor(0.7, 0.7, 0.7)
                end
            else
                getglobal(row .. "Icon" .. id):Hide()
                getglobal(row .. "Skill" .. id):Hide()
            end
        end
        local assign = PallyPower_Assignments[name]
        for id = 0, 8 do
            local b = assign and assign[id]
            local tex = nil
            if b and b >= 0 and b <= 5 then
                tex = PP.GreaterIcon[b]
                local greater, lesser = PP_Can(skills, b)
                if lesser and not greater then
                    tex = PP.LesserIcon[b]
                end
            end
            getglobal(row .. "Class" .. id .. "Icon"):SetTexture(tex)
        end
    end
    -- 14 border, 24 title, 56 class icons, 56 per paladin, 22 buttons
    PallyPowerFrame:SetHeight(14 + 24 + 56 + (numPallys * 56) + 22)
    for i = 1, 12 do
        if i <= numPallys then
            getglobal("PallyPowerFramePlayer" .. i):Show()
        else
            getglobal("PallyPowerFramePlayer" .. i):Hide()
        end
    end
end

-- who of a class has my blessing: need (in sight, alive, missing), have, range (out of sight), dead
local function PP_ClassStatus(class, buffID)
    local s = { need = {}, have = {}, range = {}, dead = {} }
    local members = PP.currentBuffs[class]
    if members then
        for unit, stats in pairs(members) do
            if not stats.visible then
                table.insert(s.range, stats.name)
            elseif stats[buffID] then
                table.insert(s.have, stats.name)
            elseif UnitIsDeadOrGhost(unit) then
                table.insert(s.dead, stats.name)
            else
                table.insert(s.need, stats.name)
            end
        end
    end
    return s
end

function PallyPower_UpdateUI()
    if not PP.initialized then
        PallyPower_ScanSpells()
    end
    PallyPowerBuffBar:SetScale(PP_PerUser.scalebar or 1);
    local solo = PP_Solo()
    local assign = PP_MyAssign()
    -- alone with no blessing learned yet (below level 4) there is nothing to show
    if not PP_Active() or not PP.isPally or PP_PerUser.hidebar or (solo and not assign) then
        PallyPowerBuffBar:Hide()
        return
    end
    PallyPowerBuffBar:Show()
    -- the Symbol count only matters to a paladin with Greater Blessings; red when it runs low
    local title = PallyPower_BuffBarTitleNormal
    if PP_KnowsGreater(AllPallys[PP_Me()]) then
        title = string.format(PallyPower_BuffBarTitle, PP.symbols)
        if PP.symbols < PP.SymbolLow then
            title = "|cffff6060" .. title .. "|r"
        end
    end
    PallyPowerBuffBarTitleText:SetText(title);
    local BuffNum = 1
    if assign then
        for class = 0, 8 do
            local buffID = assign[class]
            if buffID and buffID >= 0 and BuffNum <= 9 then
                local s = PP_ClassStatus(class, buffID)
                local nneed = table.getn(s.need)
                local ndead = table.getn(s.dead)
                local nhave = table.getn(s.have) + table.getn(s.range)
                if nneed > 0 or nhave > 0 then
                    local btn = getglobal("PallyPowerBuffBarBuff" .. BuffNum);
                    getglobal("PallyPowerBuffBarBuff" .. BuffNum .. "ClassIcon"):SetTexture(PallyPower_ClassTexture[class]);
                    local greater, lesser = PP_MyCan(buffID)
                    local icon = getglobal("PallyPowerBuffBarBuff" .. BuffNum .. "BuffIcon")
                    if lesser and not greater then
                        icon:SetTexture(PP.LesserIcon[buffID]);
                    else
                        icon:SetTexture(PP.GreaterIcon[buffID]);
                    end
                    -- tinted red when it was assigned to me but I have not learned it
                    if greater or lesser then
                        icon:SetVertexColor(1, 1, 1);
                    else
                        icon:SetVertexColor(1, 0.35, 0.35);
                    end
                    btn.both = greater and lesser and true or nil;
                    -- alone, the mouse wheel picks my blessing; in a group the wheel is left to the camera
                    btn.solo = solo or nil;
                    btn:EnableMouseWheel(solo and 1 or nil);
                    btn.classID = class;
                    btn.buffID = buffID;
                    btn.need = s.need;
                    btn.have = s.have;
                    btn.range = s.range;
                    btn.dead = s.dead;
                    if ndead > 0 then
                        getglobal("PallyPowerBuffBarBuff" .. BuffNum .. "Text"):SetText(nneed .. " (" .. ndead .. ")");
                    else
                        getglobal("PallyPowerBuffBarBuff" .. BuffNum .. "Text"):SetText(nneed);
                    end
                    getglobal("PallyPowerBuffBarBuff" .. BuffNum .. "Time"):SetText(PallyPower_FormatTime(PP_ClassLeft(buffID, class)));
                    if nhave == 0 then
                        btn:SetBackdropColor(1.0, 0.0, 0.0, 0.5);
                    elseif nneed > 0 then
                        btn:SetBackdropColor(1.0, 1.0, 0.5, 0.5);
                    else
                        btn:SetBackdropColor(0.0, 0.0, 0.0, 0.5);
                    end
                    btn:Show();
                    BuffNum = BuffNum + 1
                end
            end
        end
    end
    for rest = BuffNum, 9 do
        getglobal("PallyPowerBuffBarBuff" .. rest):Hide();
    end
    PallyPowerBuffBar:SetHeight(30 + (34 * (BuffNum - 1)));
end

function PallyPower_ShowCredits()
    GameTooltip:SetOwner(this, "ANCHOR_TOPLEFT")
    GameTooltip:SetText(PallyPower_Credits1, 1, 1, 1)
    GameTooltip:AddLine(PallyPower_Credits2, 1, 1, 1);
    GameTooltip:AddLine(PallyPower_Credits3);
    GameTooltip:AddLine(PallyPower_Credits4, 0, 1, 0);
    GameTooltip:AddLine(PallyPower_Credits5);
    GameTooltip:Show()
end

--[[ Commands ]]--

local function PP_LookupClass(word)
    for id = 0, 8 do
        if word == PP.ClassKey[id] or word == string.lower(PallyPower_ClassID[id] or "") then
            return id
        end
    end
    return nil
end

local function PP_LookupBlessing(word)
    for id = 0, 5 do
        if word == PP.BlessingKey[id] or word == string.lower(PallyPower_BlessingID[id] or "") then
            return id
        end
    end
    return nil
end

local function PP_GetPrio(class)
    local list = PP_PerUser.prio and PP_PerUser.prio[class] or PP.DefaultPrio[class]
    local out = {}
    local seen = {}
    for k = 1, table.getn(list) do
        local b = tonumber(list[k])
        if b and b >= 0 and b <= 5 and not seen[b] then
            seen[b] = true
            table.insert(out, b)
        end
    end
    return out
end

local function PP_PrioLine(class)
    local names = {}
    local prio = PP_GetPrio(class)
    for k = 1, table.getn(prio) do
        table.insert(names, PallyPower_BlessingID[prio[k]])
    end
    DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. string.format(PallyPower_PrioLine, PallyPower_ClassID[class], table.concat(names, ", ")), 0.5, 1, 1)
end

local function PP_PrioCommand(args)
    local words = {}
    for w in string.gfind(args or "", "%S+") do
        table.insert(words, string.lower(w))
    end
    if table.getn(words) == 0 then
        for class = 0, 8 do
            PP_PrioLine(class)
        end
        return
    end
    if words[1] == "reset" then
        PP_PerUser.prio = nil
        DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. PallyPower_PrioReset, 0.5, 1, 1)
        return
    end
    local class = PP_LookupClass(words[1])
    if not class then
        DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. string.format(PallyPower_PrioBadClass, words[1]), 1, 0.3, 0.3)
        return
    end
    local list = {}
    for k = 2, table.getn(words) do
        local b = PP_LookupBlessing(words[k])
        if not b then
            DEFAULT_CHAT_FRAME:AddMessage("[PallyPower] " .. string.format(PallyPower_PrioBadBlessing, words[k]), 1, 0.3, 0.3)
            return
        end
        table.insert(list, b)
    end
    if table.getn(list) > 0 then
        if not PP_PerUser.prio then
            PP_PerUser.prio = {}
        end
        PP_PerUser.prio[class] = list
    end
    PP_PrioLine(class)
end

function PallyPower_SlashCommandHandler(msg)
    local _, _, cmd, rest = string.find(msg or "", "^%s*(%S*)%s*(.-)%s*$")
    cmd = string.lower(cmd or "")
    if cmd == "" then
        if PallyPowerFrame:IsVisible() then
            PallyPowerFrame:Hide()
        else
            PallyPowerFrame:Show()
        end
        PallyPower_UpdateUI()
        return
    end
    if cmd == "debug" then
        PP.debug = not PP.debug
        return
    end
    if cmd == "report" then
        PallyPower_Report()
        return
    end
    if cmd == "buff" then
        PallyPower_BuffNext()
        return
    end
    if cmd == "auto" then
        PallyPower_AutoAssign()
        return
    end
    if cmd == "prio" then
        PP_PrioCommand(rest)
        return
    end
    if cmd == "bar" then
        PallyPower_BarToggle()
        return
    end
    for k = 1, table.getn(PallyPower_Help) do
        DEFAULT_CHAT_FRAME:AddMessage(PallyPower_Help[k], 0.5, 1, 1)
    end
end

function PallyPower_Report()
    local channel = PP_Channel()
    if not channel then
        return
    end
    SendChatMessage(PallyPower_Assignments1, channel)
    local list = PP_SortedPallys()
    for i = 1, table.getn(list) do
        local name = list[i]
        local row = PallyPower_Assignments[name] or {}
        -- each blessing with the classes it goes to: "Might (Warrior, Rogue); Wisdom (Priest)"
        local blessings = {}
        for b = 0, 5 do
            local classes = {}
            for class = 0, 8 do
                if row[class] == b then
                    table.insert(classes, PallyPower_ClassID[class])
                end
            end
            local n = table.getn(classes)
            if n == 9 then
                table.insert(blessings, PallyPower_BlessingID[b] .. " (" .. PallyPower_ReportAll .. ")")
            elseif n > 0 then
                table.insert(blessings, PallyPower_BlessingID[b] .. " (" .. table.concat(classes, ", ") .. ")")
            end
        end
        local text = PallyPower_ReportNothing
        if table.getn(blessings) > 0 then
            text = table.concat(blessings, "; ")
        end
        SendChatMessage(name .. ": " .. text, channel)
    end
    SendChatMessage(PallyPower_Assignments2, channel)
end

function PallyPower_Refresh()
    AllPallys = {}
    PallyPower_ScanSpells()
    PallyPower_SendSelf(true)
    PallyPower_RequestSend()
    PP_SendVersion()
    PallyPower_UpdateUI()
end

function PallyPower_Clear(fromupdate, who)
    local me = PP_Me()
    if not who then
        who = me
    end
    local leader
    if who == me then
        leader = PP_IsLeaderOrAssist()
    else
        leader = PallyPower_CheckRaidLeader(who)
    end
    for name, row in pairs(PallyPower_Assignments) do
        if leader or name == who then
            for class = 0, 8 do
                row[class] = -1
            end
        end
    end
    PallyPower_UpdateUI()
    if not fromupdate then
        PallyPower_SendMessage("CLEAR")
    end
end

--[[ Casting ]]--

-- returns "cast", "refused" (the client stopped it and said why) or "notarget".
-- lesser: the normal blessing on one player. onlyDue (/pp buff): only players missing it or with little of mine left.
function PallyPower_CastBlessing(buffID, classID, lesser, onlyDue)
    local greaterSpell, lesserSpell = PP_Can(AllPallys[PP_Me()], buffID)
    local spell = greaterSpell
    local key = PP_Key(buffID, classID)
    if lesser then
        spell = lesserSpell
        key = "L:" .. key
    end
    if not spell or not spell.id then
        return "refused"
    end
    local now = GetTime()
    local recent = PP.recent[key]
    if recent and now - recent.time > 30 then
        recent = nil
    end
    -- members missing the blessing first, then whoever has least of my normal blessing left;
    -- skip whoever a click in the last 30 s already aimed at
    local order, rest = {}, {}
    local members = PP.currentBuffs[classID] or {}
    for unit, stats in pairs(members) do
        if not (recent and recent.units[unit]) then
            if stats.visible and not stats[buffID] and not UnitIsDeadOrGhost(unit) then
                table.insert(order, unit)
            else
                local ends = lesser and PP.expiry[PP_LesserKey(buffID, classID, stats.name)]
                if not (onlyDue and (not ends or ends - now >= PP.LesserRebuffWindow)) then
                    table.insert(rest, { unit = unit, ends = ends or (now + 99999) })
                end
            end
        end
    end
    table.sort(rest, function(a, b)
        return a.ends < b.ends
    end)
    for i = 1, table.getn(rest) do
        table.insert(order, rest[i].unit)
    end
    if table.getn(order) == 0 then
        PallyPower_ShowFeedback(string.format(PallyPower_CouldntFind, PallyPower_BlessingID[buffID], PallyPower_ClassID[classID]), 0.0, 1.0, 0.0);
        return "notarget"
    end
    local hadTarget = UnitExists("target")
    ClearTarget()
    -- with Auto Self Cast on, a blessing cast without a target would land on me: switch it off for the cast
    local selfCast = PP_CVar("autoSelfCast") == "1"
    if selfCast then
        SetCVar("autoSelfCast", "0")
    end
    CastSpell(spell.id, BOOKTYPE_SPELL);
    if selfCast then
        SetCVar("autoSelfCast", "1")
    end
    if not SpellIsTargeting() then
        if hadTarget then
            TargetLastTarget()
        end
        return "refused"
    end
    for i = 1, table.getn(order) do
        local unit = order[i]
        if SpellCanTargetUnit(unit) then
            PP_Debug("Trying to cast on " .. unit);
            SpellTargetUnit(unit)
            if hadTarget then
                TargetLastTarget()
            end
            if not recent then
                recent = { time = GetTime(), units = {} }
                PP.recent[key] = recent
            end
            recent.units[unit] = true
            if PP.pending then
                PP_ResolvePending() -- the earlier cast went through, or its failure has arrived by now
            end
            PP.pending = { key = key, buffID = buffID, classID = classID, unit = unit, name = members[unit].name,
                           lesser = lesser, time = GetTime() }
            PP.scanInfo = nil -- a scan under way has old buffs for the players it already read: start over
            PP.nextScan = 1.5
            PallyPower_ShowFeedback(string.format(PallyPower_Casting, PallyPower_BlessingID[buffID], PallyPower_ClassID[classID], UnitName(unit) or unit), 0.0, 1.0, 0.0);
            return "cast"
        end
    end
    SpellStopTargeting()
    if hadTarget then
        TargetLastTarget()
    end
    PallyPower_ShowFeedback(string.format(PallyPower_CouldntFind, PallyPower_BlessingID[buffID], PallyPower_ClassID[classID]), 0.0, 1.0, 0.0);
    return "notarget"
end

-- one key: the class with the most members missing my blessing, else the blessing closest to running out.
-- Without the Greater Blessing it casts the normal one, one player at a time.
function PallyPower_BuffNext()
    local me = PP_Me()
    local assign = PP_MyAssign()
    local mine = AllPallys[me]
    if not PP.isPally or not PP_Active() or not assign or not mine then
        return
    end
    local now = GetTime()
    local best, bestNeed, bestLeft, bestLesser
    local function consider(class, need, left, lesser)
        if not best or need > bestNeed or (need == bestNeed and left < bestLeft) then
            best, bestNeed, bestLeft, bestLesser = class, need, left, lesser
        end
    end
    for class = 0, 8 do
        local buffID = assign[class]
        local skip = PP.skipUntil[class] and now < PP.skipUntil[class]
        local greater, lesser
        if buffID and buffID >= 0 and not skip then
            greater, lesser = PP_MyCan(buffID)
        end
        if greater then
            local s = PP_ClassStatus(class, buffID)
            local need = table.getn(s.need)
            local left = PP_Remaining(buffID, class)
            if need > 0 then
                consider(class, need, left or 0, nil)
            elseif table.getn(s.have) > 0 and left and left < PP.RebuffWindow then
                consider(class, 0, left, nil)
            end
        elseif lesser then
            local recent = PP.recent["L:" .. PP_Key(buffID, class)]
            if recent and now - recent.time > 30 then
                recent = nil
            end
            local need, soonest = 0, nil
            for unit, stats in pairs(PP.currentBuffs[class] or {}) do
                if not (recent and recent.units[unit]) and stats.visible and not UnitIsDeadOrGhost(unit) then
                    local ends = PP.expiry[PP_LesserKey(buffID, class, stats.name)]
                    if not stats[buffID] then
                        need = need + 1
                    elseif ends and (not soonest or ends < soonest) then
                        soonest = ends
                    end
                end
            end
            if need > 0 then
                consider(class, 1, 0, true)
            elseif soonest and soonest - now < PP.LesserRebuffWindow then
                consider(class, 0, soonest - now, true)
            end
        end
    end
    if not best then
        PallyPower_ShowFeedback(PallyPower_NothingToBuff, 0.5, 1, 1)
        return
    end
    local result = PallyPower_CastBlessing(assign[best], best, bestLesser, bestLesser)
    if result == "cast" and not bestLesser then
        PP.skipUntil[best] = now + 3
    elseif result == "notarget" then
        PP.skipUntil[best] = now + 10
    end
end

function PallyPowerBuffButton_OnLoad(btn)
    this:SetBackdropColor(0.0, 0.0, 0.0, 0.5);
end

-- left-click: the Greater Blessing on the class; right-click, or no Greater one (or no Symbol): the normal blessing
-- on one player
function PallyPowerBuffButton_OnClick(btn, mousebtn)
    if btn.buffID and btn.classID then
        local greater, lesser = PP_MyCan(btn.buffID)
        if not greater and not lesser then
            PallyPower_ShowFeedback(string.format(PallyPower_NotLearned, PallyPower_BlessingID[btn.buffID]), 1, 0.3, 0.3)
            return
        end
        local useLesser = lesser and (mousebtn == "RightButton" or not greater)
        PallyPower_CastBlessing(btn.buffID, btn.classID, useLesser and true or nil)
    end
end

-- alone: the mouse wheel steps through the blessings I know and keeps the one I stop on
function PallyPowerBuffButton_OnMouseWheel(btn, delta)
    if not PP_Solo() then
        return
    end
    local info = AllPallys[PP_Me()]
    local known = {}
    local at = 0
    local current = PP_SoloBlessing()
    for k = 1, table.getn(PP.SoloOrder) do
        local id = PP.SoloOrder[k]
        local greater, lesser = PP_Can(info, id)
        if greater or lesser then
            table.insert(known, id)
            if id == current then
                at = table.getn(known)
            end
        end
    end
    local n = table.getn(known)
    if n == 0 then
        return
    end
    local step = 1
    if (tonumber(delta) or 0) > 0 then
        step = -1
    end
    at = at + step
    if at > n then
        at = 1
    elseif at < 1 then
        at = n
    end
    PP_PerUser.soloblessing = known[at]
    PallyPower_UpdateUI()
    if GameTooltip:IsOwned(btn) then
        PallyPowerBuffButton_OnEnter(btn)
    end
end

-- names with the time left on my normal blessing, where one runs: "Tankwar (8:12)"
local function PP_WithTimes(names, buffID, classID)
    local out = {}
    local now = GetTime()
    for k = 1, table.getn(names or {}) do
        local ends = PP.expiry[PP_LesserKey(buffID, classID, names[k])]
        if ends and ends > now then
            table.insert(out, names[k] .. " (" .. PallyPower_FormatTime(ends - now) .. ")")
        else
            table.insert(out, names[k])
        end
    end
    return out
end

function PallyPowerBuffButton_OnEnter(btn)
    if not btn.buffID or not btn.classID then
        return
    end
    GameTooltip:SetOwner(this, "ANCHOR_TOPLEFT")
    GameTooltip:SetText(PallyPower_ClassID[btn.classID] .. PallyPower_BuffFrameText .. PallyPower_BlessingID[btn.buffID], 1, 1, 1)
    local left = PP_Remaining(btn.buffID, btn.classID)
    if left and left > 0 then
        GameTooltip:AddLine(string.format(PallyPower_GreaterLeft, PallyPower_FormatTime(left)), 1, 0.82, 0);
    end
    GameTooltip:AddLine(PallyPower_Have .. table.concat(PP_WithTimes(btn.have, btn.buffID, btn.classID), ", "), 0.5, 1, 0.5);
    GameTooltip:AddLine(PallyPower_Need .. table.concat(btn.need or {}, ", "), 1, 0.5, 0.5);
    GameTooltip:AddLine(PallyPower_NotHere .. table.concat(PP_WithTimes(btn.range, btn.buffID, btn.classID), ", "), 0.5, 0.5, 1);
    GameTooltip:AddLine(PallyPower_Dead .. table.concat(btn.dead or {}, ", "), 1, 0, 0);
    if btn.both then
        GameTooltip:AddLine(PallyPower_RightClickHint, 0.8, 0.8, 0.8);
    end
    if btn.solo then
        GameTooltip:AddLine(PallyPower_SoloWheelHint, 0.8, 0.8, 0.8);
    end
    GameTooltip:Show()
end

function PallyPowerBuffButton_OnLeave(btn)
    GameTooltip:Hide()
end

--[[ Auto-assign ]]--

-- For each class, give every paladin at most one blessing: walk the class's order and, for each blessing,
-- find a paladin who can cast it, moving earlier picks to other paladins when that frees one up
-- (augmenting paths). Paladins with the Greater Blessing, then those with the blessing's talent, are tried first.
local function PP_AssignClass(pallys, prio)
    local cands = {}
    for k = 1, table.getn(prio) do
        local b = prio[k]
        local list = {}
        for i = 1, table.getn(pallys) do
            if pallys[i].info[b] then
                table.insert(list, i)
            end
        end
        table.sort(list, function(x, y)
            local cx, cy = pallys[x].info[b], pallys[y].info[b]
            if cx.greater ~= cy.greater then
                return cx.greater
            end
            if cx.talent ~= cy.talent then
                return cx.talent > cy.talent
            end
            return x < y
        end)
        cands[b] = list
    end
    local match = {} -- paladin index -> blessing
    local augment
    augment = function(b, seen)
        local list = cands[b]
        for n = 1, table.getn(list) do
            local i = list[n]
            if not seen[i] then
                seen[i] = true
                if not match[i] or augment(match[i], seen) then
                    match[i] = b
                    return true
                end
            end
        end
        return false
    end
    local matched = 0
    for k = 1, table.getn(prio) do
        if matched >= table.getn(pallys) then
            break
        end
        if augment(prio[k], {}) then
            matched = matched + 1
        end
    end
    return match
end

function PallyPower_AutoAssign()
    if not PP_InGroup() then
        PallyPower_ShowFeedback(PallyPower_AutoNoGroup, 1, 0.3, 0.3)
        return
    end
    if not PP_IsLeaderOrAssist() then
        PallyPower_ShowFeedback(PallyPower_AutoNotLeader, 1, 0.3, 0.3)
        return
    end
    local pallys = {}
    for name, info in pairs(AllPallys) do
        local cap = {}
        local count = 0
        for b = 0, 5 do
            local greater, lesser = PP_Can(info, b)
            local skill = greater or lesser
            if skill then
                cap[b] = { talent = tonumber(skill.talent) or 0, greater = greater and true or false }
                count = count + 1
            end
        end
        if count > 0 then
            table.insert(pallys, { name = name, info = cap, count = count })
        end
    end
    if table.getn(pallys) == 0 then
        PallyPower_ShowFeedback(PallyPower_AutoNoPallys, 1, 0.3, 0.3)
        return
    end
    -- paladins with fewer blessings first, so the ones who can do more stay free for what only they can do
    table.sort(pallys, function(a, b)
        if a.count ~= b.count then
            return a.count < b.count
        end
        return a.name < b.name
    end)
    local rows = {}
    for i = 1, table.getn(pallys) do
        rows[i] = {}
    end
    for class = 0, 8 do
        local match = PP_AssignClass(pallys, PP_GetPrio(class))
        for i = 1, table.getn(pallys) do
            rows[i][class] = match[i] or -1
        end
    end
    for i = 1, table.getn(pallys) do
        local name = pallys[i].name
        local row = rows[i]
        PallyPower_Assignments[name] = row
        local same = true
        for class = 1, 8 do
            if row[class] ~= row[0] then
                same = false
            end
        end
        if same then
            PallyPower_SendMessage("MASSIGN " .. name .. " " .. row[0])
        else
            for class = 0, 8 do
                PallyPower_SendMessage("ASSIGN " .. name .. " " .. class .. " " .. row[class])
            end
        end
    end
    PallyPower_UpdateUI()
    PallyPower_ShowFeedback(string.format(PallyPower_AutoDone, table.getn(pallys)), 0.5, 1, 0.5)
end

--[[ Assignment grid ]]--

function PallyPowerFrame_MouseDown(arg1)
    if (((not PallyPowerFrame.isLocked) or (PallyPowerFrame.isLocked == 0)) and (arg1 == "LeftButton")) then
        PallyPowerFrame:StartMoving();
        PallyPowerFrame.isMoving = true;
    end
end

function PallyPowerFrame_MouseUp()
    if (PallyPowerFrame.isMoving) then
        PallyPowerFrame:StopMovingOrSizing();
        PallyPowerFrame.isMoving = false;
    end
end

function PallyPowerBuffBar_MouseDown(arg1)
    if (((not PallyPowerBuffBar.isLocked) or (PallyPowerBuffBar.isLocked == 0)) and (arg1 == "LeftButton")) then
        PallyPowerBuffBar:StartMoving();
        PallyPowerBuffBar.isMoving = true;
        PallyPowerBuffBar.startPosX = PallyPowerBuffBar:GetLeft();
        PallyPowerBuffBar.startPosY = PallyPowerBuffBar:GetTop();
    end
end

function PallyPowerBuffBar_MouseUp()
    if (PallyPowerBuffBar.isMoving) then
        PallyPowerBuffBar:StopMovingOrSizing();
        PallyPowerBuffBar.isMoving = false;
    end
    local x, y = PallyPowerBuffBar.startPosX, PallyPowerBuffBar.startPosY
    if x and y and math.abs(x - PallyPowerBuffBar:GetLeft()) < 2 and math.abs(y - PallyPowerBuffBar:GetTop()) < 2 then
        PallyPowerFrame:Show();
        PallyPower_UpdateUI()
    end
end

function PallyPowerGridButton_OnLoad(btn)
end

local function PP_GridTarget(btn)
    local _, _, pnum, class = string.find(btn:GetName(), "PallyPowerFramePlayer(%d+)Class(%d+)");
    pnum = tonumber(pnum)
    class = tonumber(class)
    if not pnum or not class then
        return nil
    end
    local pname = getglobal("PallyPowerFramePlayer" .. pnum .. "Name"):GetText()
    if not pname or not AllPallys[pname] or not PallyPower_CanControl(pname) then
        return nil
    end
    if not PallyPower_Assignments[pname] then
        PallyPower_Assignments[pname] = {}
    end
    return pname, class
end

function PallyPowerGridButton_OnClick(btn, mouseBtn)
    local pname, class = PP_GridTarget(btn)
    if not pname then
        return false
    end
    if (mouseBtn == "RightButton") then
        PallyPower_Assignments[pname][class] = -1
        PallyPower_UpdateUI()
        PallyPower_SendMessage("ASSIGN " .. pname .. " " .. class .. " -1")
    else
        PallyPower_PerformCycle(pname, class)
    end
end

function PallyPowerGridButton_OnMouseWheel(btn, arg1)
    local pname, class = PP_GridTarget(btn)
    if not pname then
        return false
    end
    if (arg1 == -1) then
        PallyPower_PerformCycle(pname, class)
    else
        PallyPower_PerformCycleBackwards(pname, class)
    end
end

function PallyPowerGridButton_OnLeave(btn)
end

function PallyPowerGridButton_OnEnter(btn)
end

local function PP_ApplyCycle(name, class, cur, shift)
    if shift then
        for test = 0, 8 do
            PallyPower_Assignments[name][test] = cur
        end
        PallyPower_SendMessage("MASSIGN " .. name .. " " .. cur)
    else
        PallyPower_Assignments[name][class] = cur
        PallyPower_SendMessage("ASSIGN " .. name .. " " .. class .. " " .. cur)
    end
    PallyPower_UpdateUI()
end

function PallyPower_PerformCycleBackwards(name, class)
    local shift = IsShiftKeyDown()
    -- shift: set every class at once; test against Paladin, who can take every blessing
    if shift then
        class = 4
    end
    local cur = PallyPower_Assignments[name][class]
    if not cur or cur == -1 then
        cur = 6
    end
    PallyPower_Assignments[name][class] = -1
    for test = cur - 1, -1, -1 do
        cur = test
        if PallyPower_CanBuff(name, test) and (PallyPower_NeedsBuff(class, test) or shift) then
            break
        end
    end
    PP_ApplyCycle(name, class, cur, shift)
end

function PallyPower_PerformCycle(name, class)
    local shift = IsShiftKeyDown()
    if shift then
        class = 4
    end
    local cur = PallyPower_Assignments[name][class] or -1
    PallyPower_Assignments[name][class] = -1
    for test = cur + 1, 6 do
        if PallyPower_CanBuff(name, test) and (PallyPower_NeedsBuff(class, test) or shift) then
            cur = test
            break
        end
    end
    if cur == 6 then
        cur = -1
    end
    PP_ApplyCycle(name, class, cur, shift)
end

function PallyPower_CanBuff(name, test)
    if test == 6 or test == -1 then
        return true
    end
    local greater, lesser = PP_Can(AllPallys[name], test)
    local info = greater or lesser
    return info ~= nil and (tonumber(info.rank) or 0) > 0
end

function PallyPower_NeedsBuff(class, test)
    if test == 6 or test == -1 then
        return true
    end
    if PP_PerUser.smartbuffs then
        -- no Wisdom for warriors and rogues
        if (class == 0 or class == 1) and test == 0 then
            return false
        end
        -- no Might for casters
        if (class == 2 or class == 5 or class == 6 or class == 7) and test == 1 then
            return false
        end
    end
    for name, skills in pairs(PallyPower_Assignments) do
        if AllPallys[name] and skills[class] == test then
            return false
        end
    end
    return true
end

function PallyPower_CheckRaidLeader(nick)
    if GetNumRaidMembers() == 0 then
        if nick == PP_Me() then
            return IsPartyLeader() and true or false
        end
        for i = 1, GetNumPartyMembers(), 1 do
            if nick == UnitName("party" .. i) and UnitIsPartyLeader("party" .. i) then
                return true
            end
        end
        return false
    end
    for i = 1, GetNumRaidMembers(), 1 do
        local name, rank = GetRaidRosterInfo(i)
        if rank and rank >= 1 and name == nick then
            return true
        end
    end
    return false
end

function PallyPower_CanControl(name)
    return (IsPartyLeader() or IsRaidLeader() or IsRaidOfficer() or (name == PP_Me()))
end

--[[ MainFrame and MenuFrame Scaling ]]--

function PallyPower_StartScaling(arg1)
    if arg1 == "LeftButton" then
        this:LockHighlight()
        PallyPower.FrameToScale = this:GetParent()
        PallyPower.ScalingWidth = this:GetParent():GetWidth() * PallyPower.FrameToScale:GetParent():GetEffectiveScale()
        PallyPower.ScalingHeight = this:GetParent():GetHeight() * PallyPower.FrameToScale:GetParent():GetEffectiveScale()
        PallyPower_ScalingFrame:Show()
    end
end

function PallyPower_StopScaling(arg1)
    if arg1 == "LeftButton" then
        PallyPower_ScalingFrame:Hide()
        PallyPower.FrameToScale = nil
        this:UnlockHighlight()
    end
end

local function really_setpoint(frame, point, relativeTo, relativePoint, xoff, yoff)
    frame:SetPoint(point, relativeTo, relativePoint, xoff, yoff)
end

function PallyPower_ScaleFrame(scale)
    local frame = PallyPower.FrameToScale
    local oldscale = frame:GetScale() or 1
    local framex = (frame:GetLeft() or 0) * oldscale
    local framey = (frame:GetTop() or 0) * oldscale

    frame:SetScale(scale)
    if frame:GetName() == "PallyPowerFrame" then
        really_setpoint(PallyPowerFrame, "TOPLEFT", "UIParent", "BOTTOMLEFT", framex / scale, framey / scale)
        PP_PerUser.scalemain = scale
    end
    if frame:GetName() == "PallyPowerBuffBar" then
        really_setpoint(PallyPowerBuffBar, "TOPLEFT", "UIParent", "BOTTOMLEFT", framex / scale, framey / scale)
        PP_PerUser.scalebar = scale
    end
end

function PallyPower_ScalingFrame_OnUpdate(arg1)
    if not PallyPower.ScalingTime then
        PallyPower.ScalingTime = 0
    end
    PallyPower.ScalingTime = PallyPower.ScalingTime + arg1
    if PallyPower.ScalingTime > 0.25 then
        PallyPower.ScalingTime = 0
        local frame = PallyPower.FrameToScale
        local oldscale = frame:GetEffectiveScale()
        local framex, framey, cursorx, cursory = frame:GetLeft() * oldscale, frame:GetTop() * oldscale, GetCursorPosition()
        if PallyPower.ScalingWidth > PallyPower.ScalingHeight then
            if (cursorx - framex) > 32 then
                local newscale = (cursorx - framex) / PallyPower.ScalingWidth
                PallyPower_ScaleFrame(newscale)
            end
        else
            if (framey - cursory) > 32 then
                local newscale = (framey - cursory) / PallyPower.ScalingHeight
                PallyPower_ScaleFrame(newscale)
            end
        end
    end
end

function PallyPower_Options()
    PallyPowerFrame:Hide()
    PallyPower_OptionsFrame:Show()
end

-- the choice is saved: the bar used to come back by itself within a second
function PallyPower_BarToggle()
    if not PP.isPally then
        PallyPower_ShowFeedback(PallyPower_BarNotPally, 0.5, 1, 1, 1)
        return
    end
    if PP_PerUser.hidebar then
        PP_PerUser.hidebar = nil
        PallyPower_ShowFeedback(PallyPower_BarShown, 0.5, 1, 1, 1)
    else
        PP_PerUser.hidebar = 1
        PallyPower_ShowFeedback(PallyPower_BarHidden, 0.5, 1, 1, 1)
    end
    PallyPower_UpdateUI()
end
