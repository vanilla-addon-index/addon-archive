-- LootData (unit -> item -> chance) is the exact inverse of pfDB items.data.
-- It used to live in the account SavedVariables: ~8 MB of file per account,
-- ~19 MB of Lua heap and ~0.2 s of compilation at every login, plus a rewrite
-- at every logout -- for data rebuilt from pfDB in a fraction of that time.
-- It is now kept in memory only: dropped at load and at logout, rebuilt on
-- first use (see PFEXShowLoots.GetUnitLoot).
--
-- This file runs BEFORE the SavedVariables are loaded, and loading them
-- replaces PfExtend_Database wholesale: EnsureDB() runs again at ADDON_LOADED.
local function EnsureDB()
    local sl = PfExtend_Database["ShowLoots"]
    if type(sl) ~= "table" then
        sl = {}
        PfExtend_Database["ShowLoots"] = sl
    end
    if type(sl["itemQualityData"]) ~= "table" then
        sl["itemQualityData"] = {}
    end
    return sl
end
EnsureDB()

PFEXShowLoots = {
    LootListShown = {},
    focus_name = nil,
    isBrowse = false,
    closeTime = 0
}


local isShown = false;
local compat = pfExtendCompat;


-- Adds one items.data entry to the index. Body of the original
-- UpdateDatabase loop, unchanged.
local function AddItem(db, itemId, itemData)
    -- 第三方数据包可能混入非表条目，跳过而不是中断整个重建
    if type(itemData) == "table" then
        for lootType, LootData in pairs(itemData) do
            if type(LootData) == "table" then
                for from, probability in pairs(LootData) do
                    if type(probability) == "number" and probability > 0 then
                        if lootType == "U" or lootType == "O" then
                            if db[lootType] == nil then
                                db[lootType] = {};
                            end
                            if db[lootType][from] == nil then
                                db[lootType][from] = {};
                            end

                            db[lootType][from][itemId] = probability;
                        elseif lootType == "R" then
                            if type(pfDB["refloot"]["data"][from]) == "table" then
                                for refLootType, refLootData in pairs(pfDB["refloot"]["data"][from]) do
                                    if type(refLootData) == "table" then
                                        for refFrom, refProbability in pairs(refLootData) do
                                            if db[refLootType] == nil then
                                                db[refLootType] = {};
                                            end
                                            if db[refLootType][refFrom] == nil then
                                                db[refLootType][refFrom] = {};
                                            end
                                            db[refLootType][refFrom][itemId] = probability;
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Incremental build: BUILD_CHUNK items.data entries per frame, so the first
-- tooltip does not freeze the client for the whole rebuild.
local BUILD_CHUNK = 250
local pending = nil -- { db = index being built, key = last item visited }
local builder = CreateFrame("Frame")
builder:Hide()

local function StopBuild()
    pending = nil
    builder:Hide()
end

local function StoreIndex(db)
    local sl = EnsureDB()
    sl["LootData"] = db
    sl["updated"] = true
end

-- Forget the index (and the version key the old login-time check used).
local function DropIndex()
    StopBuild()
    local sl = EnsureDB()
    sl["LootData"] = nil
    sl["updated"] = false
    sl["version"] = nil
end

local function BuildStep()
    local items, db, key, itemData = pfDB["items"]["data"], pending.db, pending.key, nil
    for n = 1, BUILD_CHUNK do
        key, itemData = next(items, key)
        if key == nil then return true end
        AddItem(db, key, itemData)
    end
    pending.key = key
    return false
end

builder:SetScript("OnUpdate", function()
    if not pending then
        this:Hide()
        return
    end
    local ok, done = pcall(BuildStep)
    if not ok then
        -- items.data changed under the traversal (next() lost its key):
        -- start over, in one go.
        StopBuild()
        PFEXShowLoots.UpdateDatabase(true)
    elseif done then
        local db = pending.db
        StopBuild()
        StoreIndex(db)
    end
end)

local function StartBuild()
    if pending or pfDB == nil or pfDB["items"]["data"] == nil then return end
    pending = { db = { U = {}, O = {} }, key = nil }
    builder:Show()
end

-- Loot of unit `id` straight from pfDB, without the index: same traversal
-- and same rules as AddItem, restricted to db["U"][id]. Returns what the
-- index would hold for that unit (nil when the unit drops nothing).
local function ScanUnit(id)
    local refloot = pfDB["refloot"]["data"]
    local list = nil
    for itemId, itemData in pairs(pfDB["items"]["data"]) do
        if type(itemData) == "table" then
            for lootType, LootData in pairs(itemData) do
                if type(LootData) == "table" then
                    if lootType == "U" then
                        local probability = LootData[id]
                        if type(probability) == "number" and probability > 0 then
                            list = list or {}
                            list[itemId] = probability
                        end
                    elseif lootType == "R" then
                        for from, probability in pairs(LootData) do
                            if type(probability) == "number" and probability > 0 and type(refloot[from]) == "table" then
                                local refUnits = refloot[from]["U"]
                                if type(refUnits) == "table" and refUnits[id] ~= nil then
                                    list = list or {}
                                    list[itemId] = probability
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return list
end

-- Loot list of unit `id` ({ [itemId] = chance }), or nil. Never reads a
-- missing or half-built index: until the index is complete, the answer comes
-- from ScanUnit, while the index builds over the next frames.
PFEXShowLoots.GetUnitLoot = function(id)
    local sl = EnsureDB()
    if sl["updated"] and type(sl["LootData"]) == "table" then
        local units = sl["LootData"]["U"]
        if type(units) == "table" then return units[id] end
        return nil
    end
    StartBuild()
    return ScanUnit(id)
end

-- Synchronous full rebuild (settings button, or fallback of the incremental
-- build). `silent` skips the chat message for automatic rebuilds.
PFEXShowLoots.UpdateDatabase = function(silent)
    if pfDB == nil or pfDB["items"]["data"] == nil then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080"..pfExtend_Loc["Update_Error_Hint"]);
        return false;
    end
    StopBuild()
    local db = { U = {}, O = {} }
    for itemId, itemData in pairs(pfDB["items"]["data"]) do
        AddItem(db, itemId, itemData)
    end

    StoreIndex(db)
    if not silent then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080"..pfExtend_Loc["Update_Success_Hint"])
    end
    return true;
end

-- Never let the index reach the SavedVariables, and discard the copy an
-- older version saved there.
local svFrame = CreateFrame("Frame")
svFrame:RegisterEvent("ADDON_LOADED")
svFrame:RegisterEvent("PLAYER_LOGOUT")
svFrame:SetScript("OnEvent", function()
    if event == "ADDON_LOADED" and arg1 ~= "pfExtend" then return end
    DropIndex()
end)




PFEXShowLoots.ModifyTooltip = function()
    local focus = GetMouseFocus();
    local ret = {};
    if focus and focus.title then return end
    if focus and focus.GetName and strsub((focus:GetName() or ""), 0, 10) == "QuestTimer" then return end
    PFEXShowLoots.focus_name = getglobal("GameTooltipTextLeft1") and getglobal("GameTooltipTextLeft1"):GetText() or
        "__NONE__"
    local focus_zone = pfMap:GetMapID(GetCurrentMapContinent(), GetCurrentMapZone())
    PFEXShowLoots.focus_name = string.gsub(PFEXShowLoots.focus_name, "|c%x%x%x%x%x%x%x%x", "");
    PFEXShowLoots.focus_name = string.gsub(PFEXShowLoots.focus_name, "|r", "");
    for id in pairs(pfDatabase:GetIDByName(PFEXShowLoots.focus_name, "units")) do
        -- looked up once per unit, at its first spawn in the current zone
        local lootList, looked = nil, false
        for _, data in pairs(pfDB["units"]["data"][id]["coords"]) do
            local x, y, zone, respawn = unpack(data)
            if zone == focus_zone and not looked then
                lootList = PFEXShowLoots.GetUnitLoot(id)
                looked = true
            end
            if zone == focus_zone and type(lootList) == "table" then
                local sortLootList = table.shallowCopy(lootList)
                for itemid, chance in pairs(sortLootList) do
                    if pfBrowser_fav and pfBrowser_fav["items"] and pfBrowser_fav["items"][itemid] then
                        sortLootList[itemid] = chance + 100;
                    end
                end

                for _, v in ipairs(PfExtend_Global.sortKeyValueTable(sortLootList, "value", true)) do
                    if v.value > 100 then
                        v.value = v.value - 100;
                    end
                    local r, g, b = pfMap.tooltip:GetColor(tonumber(v.value), 100)
                    table.insert(ret, { v.key, v.value, r, g, b })
                    --GameTooltip:AddLine(itemLink ..  " |cff555555[|r" .. v.value .. "%|cff555555]", r,g,b)
                end
                break
            end
        end
    end
    return ret;
end





local altKey = CreateFrame("Frame", "pfQuestShowLootsAltKey", UIParent)
altKey:SetScript("OnUpdate", function()
    altKey.pressed = false;
    if not isShown then return end
    if PFEXShowLoots.isBrowse then return end
    if (this.throttle or .05) > GetTime() then return else this.throttle = GetTime() + .05 end
    if GameTooltip:IsShown() and GetTime() - PFEXShowLoots.closeTime > .2 then
        altKey.pressed = IsAltKeyDown() and IsControlKeyDown()
    end
end)

pfMap.tooltip:SetScript("OnUpdate", function()
    if not PfExtend_Global.ReadSetting("ShowLoots", "enable") then return end
    local num = table.getn(PFEXShowLoots.LootListShown);
    if not isShown then
        local i = 0;
        local j = 0;
        local miniq = PfExtend_Global.ReadSetting("ShowLoots", "itemQualityFilter")
        local showlines = {}
        for _, l in ipairs(PFEXShowLoots.LootListShown) do
            local id, chance, r, g, b = unpack(l)


            local itemQuality = PfExtend_Database["ShowLoots"]["itemQualityData"][id];
            if itemQuality == nil then
                local _, _, iq = GetItemInfo(id);
                itemQuality = iq;
            end
            local itemLink;
            if type(itemQuality) == "number" then
                PfExtend_Database["ShowLoots"]["itemQualityData"][id] = itemQuality;
                local itemColor                                       = "|c" .. string.format("%02x%02x%02x%02x", 255,
                    ITEM_QUALITY_COLORS[itemQuality].r * 255,
                    ITEM_QUALITY_COLORS[itemQuality].g * 255,
                    ITEM_QUALITY_COLORS[itemQuality].b * 255)
                itemLink                                              = itemColor ..
                    "|Hitem:" .. id .. compat.itemsuffix .. "|h[" .. pfDB.items.loc[id] .. "]|h|r"
            end
            if type(itemQuality) ~= "number" or itemQuality >= miniq then
                if i < tonumber(PfExtend_Global.ReadSetting("ShowLoots", "showNum")) then
                    itemLink = itemLink or "[" .. pfDB.items.loc[id] .. "]"
                    table.insert(showlines,
                        { ["itemLink"] = itemLink, ["chance"] = chance, ["r"] = r, ["g"] = g, ["b"] = b })
                    i = i + 1;
                end
                j = j + 1;
            end
        end
        if num == 0 then
            GameTooltip:AddLine(pfExtend_Loc["No loots"], 0.55, 0.55, 0.55);
        elseif miniq > 0 and i == 0 then
            GameTooltip:AddLine(
                string.format(pfExtend_Loc["No %s or better loots"],
                    pfExtend_Loc["Config_ShowLoots_itemQualityFilter_" .. miniq] .. "|r"), 0.55, 0.55, 0.55);
        elseif miniq > 0 and i > 0 then
            GameTooltip:AddLine(
                string.format(pfExtend_Loc["%d %s or better loots(of %d)"], j,
                    pfExtend_Loc["Config_ShowLoots_itemQualityFilter_" .. miniq] .. "|r", num), 0.55, 0.55, 0.55);
        elseif miniq == 0 then
            GameTooltip:AddLine(string.format(pfExtend_Loc["All %d loots"], num), 0.55, 0.55, 0.55);
        end
        GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        for _, line in pairs(showlines) do
            GameTooltip:AddLine(
                line.itemLink .. " |cff555555[|r" .. string.format("%.2f", line.chance) .. "%|cff555555]", line.r, line
                .g,
                line.b)
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        end
        if num - i > 0 then
            GameTooltip:AddLine(string.format(pfExtend_Loc["... %d loots hidden ..."], num - i), 0.55, 0.55, 0.55)
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        end
        if num > 0 then
            GameTooltip:AddLine(pfExtend_Loc["Press <Alt> for details"], 0.55, 0.55, 0.55);
            GameTooltip:SetHeight(GameTooltip:GetHeight() + 14);
        end
        local width = 0
        for line = 1, GameTooltip:NumLines() do
            width = math.max(width, getglobal(GameTooltip:GetName() .. "TextLeft" .. line):GetWidth())
        end
        GameTooltip:SetWidth(20 + width);

        isShown = true;
    end
    if altKey.pressed and isShown and not PFEXShowLoots.isBrowse and num > 0 then
        if PFEXShowLoots.Browser then PFEXShowLoots.Browser:Show() end
    end
end)

function PFEXShowLoots.OnLoad()

end

function PFEXShowLoots.OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    if not PfExtend_Global.ReadSetting("ShowLoots", "enable") then return end
    -- No loot-index work at login any more: the index is no longer saved, so
    -- there is no stale copy to check against the pfExtend / pack version; it
    -- is rebuilt from the current pfDB on first use (GetUnitLoot).
    if (event == "UPDATE_MOUSEOVER_UNIT") then
        -- Leaving a unit fires this too, with no mouseover unit. Rebuilding on
        -- that emptied LootListShown -- and moving the cursor off the mob is
        -- exactly what you do to reach the browser window, so by the time you
        -- clicked a sort button the list it re-reads was already gone and every
        -- row vanished. Leave the list alone while the window is open.
        if PFEXShowLoots.isBrowse then return end

        -- The loss-fire used to fall through to the rebuild below: it flagged
        -- isShown false with an empty list while the old unit's tooltip was
        -- still on screen fading out, so the ticker stamped "No loots" right
        -- under the loot lines it had just written. Both stacks now fire this
        -- event on losing the unit as well (ClassicAPI always did; SuperAPI
        -- gained it recently). Nothing under the cursor, nothing to describe --
        -- and keeping the last list is what the browser flow above wants.
        if not UnitExists("mouseover") then return end

        PFEXShowLoots.LootListShown = {}
        isShown = false;
        if (not UnitPlayerControlled("mouseover")) then
            -- ModifyTooltip returns nil for a focus it refuses to describe, and
            -- nil here makes the next ipairs() over the list an error.
            PFEXShowLoots.LootListShown = PFEXShowLoots.ModifyTooltip() or {};
        end
    end
end