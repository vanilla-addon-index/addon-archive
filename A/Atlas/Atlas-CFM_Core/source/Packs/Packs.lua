---
--- Packs.lua - [Atlas-CFM split, 2026-11-22] nested load-on-demand data packs.
---
--- The largest data tables no longer load with Atlas-CFM_Core. They live in
--- LoadOnDemand addons nested inside this folder, which the DucielPerf DLL's
--- "Nested addon folders" setting makes visible to the game:
---
---   Packs\Professions\Atlas-CFM_Core_Professions.toc  Spells, Crafting, ProfessionTrainers
---   Packs\Sets\Atlas-CFM_Core_Sets.toc                Sets, Factions, PVPRewards
---   Packs\Quests_<locale>\Atlas-CFM_Core_Quests_<locale>.toc  quest database (one locale)
---
--- A pack loads the first time its data is read, so no other file had to change
--- how it reads the data:
---   * AtlasCFMLoot_Data[key]   for a key listed in Packs\Manifest.lua
---   * AtlasCFM.SpellDB         (Professions)
---   * AtlasCFM.Quest.DataBase  (Quests)
--- Code that walks the whole table with pairs() cannot be caught that way and
--- calls Packs.Load / Packs.LoadLootPacks first (Utils.lua, ReagentData.lua).
--- The search index loads them one stage at a time (DataIndex.lua), and the
--- Atlas window loads the quest pack one frame after it opens (QuestMain.lua).
---
--- If a pack cannot be loaded (setting off, folder missing, disabled), its data
--- is simply absent, as if the tables were empty, and a message says why once.
---
--- @compatible World of Warcraft 1.12 (Lua 5.0)
---

local _G = getfenv()
local AtlasCFM = _G.AtlasCFM

local Packs = {}
AtlasCFM.Packs = Packs

local PREFIX = "|cffFFd200Atlas-CFM:|r "

local QUEST_LOCALES = { enUS = true, deDE = true, esES = true, ptBR = true, zhCN = true }
local locale = GetLocale and GetLocale() or "enUS"
if not QUEST_LOCALES[locale] then locale = "enUS" end -- same fallback the data files used

Packs.names = {
    Professions = "Atlas-CFM_Core_Professions",
    Sets = "Atlas-CFM_Core_Sets",
    Quests = "Atlas-CFM_Core_Quests_" .. locale,
}
Packs.order = { "Quests", "Sets", "Professions" }

Packs.state = {}   -- short name -> "loaded" | "failed"
Packs.reason = {}  -- short name -> why it was loaded, or why it failed
Packs.time = {}    -- short name -> GetTime() of the load
Packs.serial = 0   -- +1 on every load attempt (DataIndex ends its frame's batch on a change)

local loading = {}

-- Loot page key -> short pack name.
local keyToPack = {}
for short, keys in pairs(AtlasCFM.PackLootKeys or {}) do
    for _, key in ipairs(keys) do keyToPack[key] = short end
end
AtlasCFM.PackLootKeys = nil

local function Print(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg) end
end

---
--- Loads one pack now (synchronously). Safe to call any number of times.
--- @param short string "Professions" | "Sets" | "Quests"
--- @param why string|nil shown by /atlascfm status
--- @return boolean true when the pack's data is available
---
function Packs.Load(short, why)
    local st = Packs.state[short]
    if st then return st == "loaded" end
    local name = Packs.names[short]
    if not name or loading[short] then return false end

    loading[short] = true
    local ok, reason = LoadAddOn(name)
    if not ok and reason == "DISABLED" then
        EnableAddOn(name)
        ok, reason = LoadAddOn(name)
        if ok then Print(name .. " was disabled in the AddOns list and has been re-enabled.") end
    end
    loading[short] = nil

    Packs.serial = Packs.serial + 1
    Packs.time[short] = GetTime and GetTime() or 0
    if ok then
        Packs.state[short] = "loaded"
        Packs.reason[short] = why or "?"
        return true
    end

    Packs.state[short] = "failed"
    -- Some readers index these without a nil check; empty tables keep them quiet.
    if short == "Professions" and rawget(AtlasCFM, "SpellDB") == nil then
        AtlasCFM.SpellDB = { enchants = {}, craftspells = {} }
    elseif short == "Quests" and rawget(AtlasCFM.Quest, "DataBase") == nil then
        AtlasCFM.Quest.DataBase = {}
    end
    local text = reason and (_G["ADDON_" .. reason] or reason) or "unknown"
    Packs.reason[short] = text
    Print("|cffff3333could not load " .. name .. " (" .. text .. ").|r Its data is missing until it loads. "
        .. "It is a nested pack in Atlas-CFM_Core\\Packs: DucielPerf's 'Nested addon folders' setting must be on "
        .. "(takes effect at the next login), and the pack enabled in the AddOns list.")
    return false
end

function Packs.IsLoaded(short)
    return Packs.state[short] == "loaded"
end

--- Loads the packs that add loot pages (for code that walks AtlasCFMLoot_Data with pairs).
function Packs.LoadLootPacks(why)
    Packs.Load("Sets", why)
    Packs.Load("Professions", why)
end

--- True when AtlasCFMLoot_Data[key] exists or will exist once its pack loads,
--- without loading the pack.
function Packs.HasLootPage(key)
    if rawget(AtlasCFMLoot_Data, key) ~= nil then return true end
    local short = keyToPack[key]
    return short ~= nil and Packs.state[short] ~= "failed"
end

--- Adds the loot page keys of packs not loaded yet to a key list (search index).
function Packs.AppendPendingLootKeys(list)
    for key, short in pairs(keyToPack) do
        if not Packs.state[short] and rawget(AtlasCFMLoot_Data, key) == nil then
            table.insert(list, key)
        end
    end
end

-----------------------------------------------------------------------------
-- Deferred loads: load a pack on a later frame, then run the callers.
-----------------------------------------------------------------------------

local pending = {}  -- short -> list of functions
local deferFrame
local skipUpdate = false

local function RunPending()
    -- A frame shown by a click or an event gets its first OnUpdate in that same
    -- frame, which would load the pack in the frame that asked to defer it.
    if skipUpdate then
        skipUpdate = false
        return
    end
    -- One pack per frame.
    for _, short in ipairs(Packs.order) do
        local fns = pending[short]
        if fns then
            pending[short] = nil
            Packs.Load(short, "deferred")
            for _, fn in ipairs(fns) do
                local ok, err = pcall(fn)
                if not ok then
                    local handler = geterrorhandler and geterrorhandler()
                    if handler then handler(err) end
                end
            end
            return
        end
    end
    deferFrame:Hide()
end

---
--- When the pack is not loaded yet, schedules fn to run on a later frame after
--- loading it and returns true (the caller should stop). Returns false when the
--- pack is already loaded or has failed (the caller goes on now).
---
function Packs.Defer(short, fn)
    if Packs.state[short] then return false end
    local fns = pending[short]
    if not fns then
        fns = {}
        pending[short] = fns
    end
    for _, f in ipairs(fns) do
        if f == fn then return true end
    end
    table.insert(fns, fn)
    if not deferFrame then
        deferFrame = CreateFrame("Frame")
        deferFrame:Hide()
        deferFrame:SetScript("OnUpdate", RunPending)
    end
    if not deferFrame:IsShown() then
        skipUpdate = true
        deferFrame:Show()
    end
    return true
end

-----------------------------------------------------------------------------
-- First-use hooks
-----------------------------------------------------------------------------

AtlasCFMLoot_Data = AtlasCFMLoot_Data or {}

setmetatable(AtlasCFMLoot_Data, {
    __index = function(t, key)
        local short = keyToPack[key]
        if short and not Packs.state[short] then
            Packs.Load(short, "loot page " .. tostring(key))
            return rawget(t, key)
        end
    end
})

local function AddLazyField(tbl, field, short)
    local mt = getmetatable(tbl)
    if not mt then
        mt = {}
        setmetatable(tbl, mt)
    end
    local prev = mt.__index
    mt.__index = function(t, k)
        if k == field and not Packs.state[short] then
            Packs.Load(short, field)
            local v = rawget(t, k)
            if v ~= nil then return v end
        end
        if type(prev) == "function" then
            return prev(t, k)
        elseif type(prev) == "table" then
            return prev[k]
        end
    end
end

AddLazyField(AtlasCFM, "SpellDB", "Professions")
AtlasCFM.Quest = AtlasCFM.Quest or {}
AddLazyField(AtlasCFM.Quest, "DataBase", "Quests")

-----------------------------------------------------------------------------
-- /atlascfm status
-----------------------------------------------------------------------------

function Packs.StatusLines()
    local lines = {}
    for _, short in ipairs(Packs.order) do
        local st = Packs.state[short]
        local text
        if st == "loaded" then
            text = "|cff00ff00loaded|r (" .. tostring(Packs.reason[short]) .. ")"
        elseif st == "failed" then
            text = "|cffff3333failed|r (" .. tostring(Packs.reason[short]) .. ")"
        else
            text = "|cffffff00not loaded yet|r"
        end
        table.insert(lines, Packs.names[short] .. ": " .. text)
    end
    return lines
end
