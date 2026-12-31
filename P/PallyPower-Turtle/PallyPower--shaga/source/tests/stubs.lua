-- Just enough of the 1.12 client API to run PallyPower outside the game (Lua 5.0).
-- W holds the fake world: the player, the group, the spellbook, talents, bags, the clock.

local function noop() end

ICON = {
    gwis = "Interface\\Icons\\Spell_Holy_GreaterBlessingofWisdom",
    gmight = "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings",
    gsalv = "Interface\\Icons\\Spell_Holy_GreaterBlessingofSalvation",
    glight = "Interface\\Icons\\Spell_Holy_GreaterBlessingofLight",
    gkings = "Interface\\Icons\\Spell_Magic_GreaterBlessingofKings",
    gsanc = "Interface\\Icons\\Spell_Holy_GreaterBlessingofSanctuary",
    wis = "Interface\\Icons\\Spell_Holy_SealOfWisdom",
    might = "Interface\\Icons\\Spell_Holy_FistOfJustice",
    salv = "Interface\\Icons\\Spell_Holy_SealOfSalvation",
    light = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02",
    kings = "Interface\\Icons\\Spell_Magic_MageArmor",
    sanc = "Interface\\Icons\\Spell_Nature_LightningShield",
    impbless = "Interface\\Icons\\Spell_Holy_SpiritualGuidence",
}

function ResetWorld()
    W = {
        time = 1000,
        me = "Lightbringer", myToken = "PALADIN", myClassName = "Paladin",
        raid = {}, party = {},
        target = nil, lastTarget = nil,
        leader = false, officer = false, partyLeader = false,
        spells = {}, talents = {}, bags = {},
        locale = "enUS",
        targeting = nil, castRefuse = false, inRange = {},
        sent = {}, chat = {}, chatlines = {}, errors = {}, warnings = {}, sounds = {},
        casts = {}, targetLastCalls = 0, clearTargetCalls = 0,
        cvars = { autoSelfCast = "0" }, bg = {}, chatChannels = {},
    }
    Frames = {}
    CreatedFrames = {}
end

local FrameMethods = {}
function FrameMethods.Show(f) f.shown = true end
function FrameMethods.Hide(f) f.shown = false end
function FrameMethods.IsVisible(f) return f.shown end
function FrameMethods.SetText(f, t) f.text = t end
function FrameMethods.GetText(f) return f.text end
function FrameMethods.SetTexture(f, t) f.texture = t end
function FrameMethods.GetName(f) return f.name end
function FrameMethods.SetScript(f, k, fn) f.scripts[k] = fn end
function FrameMethods.GetScript(f, k) return f.scripts[k] end
function FrameMethods.GetLeft(f) return 100 end
function FrameMethods.GetTop(f) return 100 end
function FrameMethods.GetScale(f) return 1 end
function FrameMethods.GetEffectiveScale(f) return 1 end
function FrameMethods.GetWidth(f) return 100 end
function FrameMethods.GetHeight(f) return 100 end
function FrameMethods.SetHeight(f, h) f.height = h end
function FrameMethods.SetTextColor(f, r, g, b) f.color = { r, g, b } end
function FrameMethods.SetVertexColor(f, r, g, b) f.vertex = { r, g, b } end
function FrameMethods.EnableMouseWheel(f, on) f.wheel = on end
function FrameMethods.SetOwner(f, owner) f.owner = owner end
function FrameMethods.IsOwned(f, owner) return f.owner == owner and 1 or nil end
function FrameMethods.AddLine(f, t)
    if not rawget(f, "lines") then f.lines = {} end
    table.insert(f.lines, t)
end
function FrameMethods.AddMessage(f, msg)
    if f.name == "DEFAULT_CHAT_FRAME" then
        table.insert(W.chatlines, msg)
    elseif f.name == "UIErrorsFrame" then
        table.insert(W.errors, msg)
    elseif f.name == "RaidWarningFrame" then
        table.insert(W.warnings, msg)
    end
end

function MakeFrame(name)
    local f = { name = name, scripts = {}, shown = false }
    -- unknown methods (capitalized) do nothing; unknown fields are nil, as on a real frame
    setmetatable(f, { __index = function(t, k)
        if FrameMethods[k] then return FrameMethods[k] end
        if type(k) == "string" and string.find(k, "^%u") then return noop end
        return nil
    end })
    return f
end

function getglobal(name)
    local v = _G[name]
    if v == nil then
        v = MakeFrame(name)
        _G[name] = v
    end
    return v
end

function setglobal(name, v) _G[name] = v end

function CreateFrame(kind, name)
    local f = MakeFrame(name or "anon")
    f.shown = true
    table.insert(CreatedFrames, f)
    if name then _G[name] = f end
    return f
end

-- Lua helpers the client adds
format = string.format
floor = math.floor
tinsert = table.insert
tremove = table.remove
getn = table.getn
strfind = string.find
strsub = string.sub
strlen = string.len
abs = math.abs

BOOKTYPE_SPELL = "spell"
SlashCmdList = {}
UNKNOWNOBJECT = "Unknown"
UKNOWNBEING = "Unknown Being"

function GetLocale() return W.locale end
function GetTime() return W.time end
function GetCursorPosition() return 0, 0 end
function IsShiftKeyDown() return nil end
function PlaySound(s) table.insert(W.sounds, s) end
function PlaySoundFile(s) table.insert(W.sounds, s) end
function HideUIPanel() end
-- the 1.12 client raises an error for a CVar it does not know
function GetCVar(name)
    local v = W.cvars[name]
    if v == nil then error("Couldn't find CVar named '" .. tostring(name) .. "'") end
    return v
end
function SetCVar(name, v) W.cvars[name] = v end
MAX_BATTLEFIELD_QUEUES = 3
function GetBattlefieldStatus(i)
    local b = W.bg[i]
    if not b then return "none", "", 0 end
    return b.status, b.map, 1
end

local function member(unit)
    if unit == "player" then
        for i = 1, table.getn(W.raid) do
            if W.raid[i].name == W.me then return W.raid[i] end
        end
        if not W.selfUnit then
            W.selfUnit = { name = W.me, token = W.myToken, className = W.myClassName, buffs = {}, visible = true }
        end
        return W.selfUnit
    end
    local _, _, kind, idx = string.find(unit, "^(%a+)(%d+)$")
    idx = tonumber(idx)
    if kind == "raid" then return W.raid[idx] end
    if kind == "party" then return W.party[idx] end
    return nil
end
Member = member

function UnitName(unit)
    if unit == "player" then return W.me end
    if unit == "target" then return W.target end
    local m = member(unit)
    return m and m.name
end
function UnitClass(unit)
    if unit == "player" then return W.myClassName, W.myToken end
    local m = member(unit)
    if not m then return nil end
    return m.className, m.token
end
function UnitIsVisible(unit)
    local m = member(unit)
    return m and m.visible ~= false and 1 or nil
end
function UnitIsDeadOrGhost(unit)
    local m = member(unit)
    return m and m.dead and 1 or nil
end
function UnitBuff(unit, j, castable)
    local m = member(unit)
    if not m or not m.buffs then return nil end
    local list = m.buffs
    -- castable-only: m.notCastable lists the icons this player could not cast (other classes' spells, unlearned ones)
    if castable and m.notCastable then
        list = {}
        for k = 1, table.getn(m.buffs) do
            if not m.notCastable[m.buffs[k]] then table.insert(list, m.buffs[k]) end
        end
    end
    local b = list[j]
    if not b then return nil end
    return b, 1
end
function UnitExists(unit)
    if unit == "target" then return W.target ~= nil and 1 or nil end
    return member(unit) ~= nil and 1 or nil
end
function UnitIsPartyLeader(unit)
    local m = member(unit)
    return m and m.partyLeader and 1 or nil
end

function GetNumRaidMembers() return table.getn(W.raid) end
function GetNumPartyMembers() return table.getn(W.party) end
function GetRaidRosterInfo(i)
    local m = W.raid[i]
    if not m then return nil end
    return m.name, m.rank or 0, 1, 60, m.className, m.token, "Zone", 1, m.dead
end
function IsRaidLeader() return W.leader and 1 or nil end
function IsRaidOfficer() return W.officer and 1 or nil end
function IsPartyLeader() return W.partyLeader and 1 or nil end

function GetSpellName(i, book)
    local s = W.spells[i]
    if not s then return nil end
    return s.name, s.rank
end
function GetSpellTexture(i, book)
    local s = W.spells[i]
    return s and s.tex
end
function GetNumTalentTabs() return table.getn(W.talents) end
function GetNumTalents(t) return table.getn(W.talents[t] or {}) end
function GetTalentInfo(t, n)
    local x = W.talents[t][n]
    return x.name, x.icon, 1, 1, x.rank, 5
end

function GetContainerNumSlots(bag) return 16 end
function GetContainerItemLink(bag, slot)
    local b = W.bags[bag]
    return b and b[slot] and b[slot].link
end
function GetContainerItemInfo(bag, slot)
    local b = W.bags[bag]
    if not b or not b[slot] then return nil end
    return "tex", b[slot].count, nil
end

function ClearTarget()
    W.clearTargetCalls = W.clearTargetCalls + 1
    if W.target then W.lastTarget = W.target end
    W.target = nil
end
function TargetLastTarget()
    W.targetLastCalls = W.targetLastCalls + 1
    local t = W.target
    W.target = W.lastTarget
    W.lastTarget = t
end
function CastSpell(id, book)
    table.insert(W.casts, { what = "cast", spell = id })
    if W.castRefuse then return end
    -- Auto Self Cast: a helpful spell cast with no target goes straight on the player
    if not W.target and W.cvars.autoSelfCast == "1" then
        table.insert(W.casts, { what = "target", unit = "player", spell = id })
        return
    end
    W.targeting = id
end
function SpellIsTargeting() return W.targeting ~= nil and 1 or nil end
function SpellCanTargetUnit(unit)
    return W.targeting ~= nil and member(unit) ~= nil and W.inRange[unit] ~= false and 1 or nil
end
function SpellTargetUnit(unit)
    table.insert(W.casts, { what = "target", unit = unit, spell = W.targeting })
    W.targeting = nil
end
function SpellStopTargeting() W.targeting = nil end

function SendAddonMessage(prefix, msg, channel)
    table.insert(W.sent, { prefix = prefix, msg = msg, channel = channel })
end
function SendChatMessage(msg, channel)
    table.insert(W.chat, msg)
    table.insert(W.chatChannels, channel)
end

function LoadAddon(dir)
    for _, n in ipairs({ "PallyPowerFrame", "PallyPowerBuffBar", "PallyPowerBuffBarTitleText", "UIErrorsFrame",
                         "DEFAULT_CHAT_FRAME", "RaidWarningFrame", "GameTooltip", "PallyPower_ScalingFrame",
                         "PallyPower_OptionsFrame" }) do
        _G[n] = MakeFrame(n)
    end
    PP = nil
    dofile(dir .. "/localization.lua")
    dofile(dir .. "/PallyPower.lua")
    this = PallyPowerFrame
    PallyPower_OnLoad()
end

function Fire(event, a1, a2, a3, a4)
    arg1, arg2, arg3, arg4 = a1, a2, a3, a4
    this = PallyPowerFrame
    PallyPower_OnEvent(event)
end

-- advance the clock and run every OnUpdate script (the driver frame, and the buff bar if it has one)
function Tick(total, step)
    step = step or 0.05
    local t = 0
    while t < total - 1e-9 do
        W.time = W.time + step
        t = t + step
        for _, f in ipairs(CreatedFrames) do
            local s = f.scripts.OnUpdate
            if s then
                arg1 = step
                this = f
                s()
            end
        end
    end
end

function SentMessages()
    local out = {}
    for i = 1, table.getn(W.sent) do table.insert(out, W.sent[i].msg) end
    return out
end

function FindSent(pattern)
    for i = 1, table.getn(W.sent) do
        if string.find(W.sent[i].msg, pattern) then return W.sent[i].msg end
    end
    return nil
end

function FindLine(list, pattern)
    for i = 1, table.getn(list) do
        if string.find(list[i], pattern) then return list[i] end
    end
    return nil
end

-- a level 60 OctoWoW paladin: Greater Blessings, Improved Blessings 5/5 (one talent for Might and Wisdom), Kings
function PaladinBook()
    return {
        { name = "Holy Light", rank = "Rank 9", tex = "Interface\\Icons\\Spell_Holy_HolyBolt" },
        { name = "Blessing of Might", rank = "Rank 6", tex = ICON.might },
        { name = "Blessing of Might", rank = "Rank 7", tex = ICON.might },
        { name = "Blessing of Wisdom", rank = "Rank 6", tex = ICON.wis },
        { name = "Blessing of Salvation", rank = "", tex = ICON.salv },
        { name = "Blessing of Light", rank = "Rank 3", tex = ICON.light },
        { name = "Blessing of Kings", rank = "", tex = ICON.kings },
        { name = "Greater Blessing of Might", rank = "Rank 1", tex = ICON.gmight },
        { name = "Greater Blessing of Might", rank = "Rank 2", tex = ICON.gmight },
        { name = "Greater Blessing of Wisdom", rank = "Rank 1", tex = ICON.gwis },
        { name = "Greater Blessing of Wisdom", rank = "Rank 2", tex = ICON.gwis },
        { name = "Greater Blessing of Salvation", rank = "", tex = ICON.gsalv },
        { name = "Greater Blessing of Light", rank = "Rank 1", tex = ICON.glight },
        { name = "Greater Blessing of Kings", rank = "", tex = ICON.gkings },
    }
end

-- a level 12 paladin: normal Might and Wisdom only
function LowBook()
    return {
        { name = "Holy Light", rank = "Rank 2", tex = "Interface\\Icons\\Spell_Holy_HolyBolt" },
        { name = "Blessing of Might", rank = "Rank 1", tex = ICON.might },
        { name = "Blessing of Might", rank = "Rank 2", tex = ICON.might },
        { name = "Blessing of Wisdom", rank = "Rank 1", tex = ICON.wis },
    }
end

function OctoTalents()
    return {
        { { name = "Divine Intellect", icon = "Interface\\Icons\\Spell_Nature_Sleep", rank = 5 } },
        { { name = "Blessing of Sanctuary", icon = ICON.sanc, rank = 0 } },
        { { name = "Improved Blessings", icon = ICON.impbless, rank = 5 },
          { name = "Blessing of Kings", icon = ICON.kings, rank = 1 } },
    }
end

function Unit(name, token, className, extra)
    local m = { name = name, token = token, className = className, buffs = {}, visible = true }
    if extra then
        for k, v in pairs(extra) do m[k] = v end
    end
    return m
end

-- the player in a 5-player raid with another paladin, a warrior, a mage and a (Horde) shaman
function StandardRaid()
    W.raid = {
        Unit(W.me, "PALADIN", "Paladin", { rank = 2 }),
        Unit("Palatwo", "PALADIN", "Paladin"),
        Unit("Tankwar", "WARRIOR", "Warrior"),
        Unit("Firemage", "MAGE", "Mage"),
        Unit("Earthshaker", "SHAMAN", "Shaman"),
    }
    W.leader = true
end
