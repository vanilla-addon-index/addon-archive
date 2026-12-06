local G = Goblinomics
local C = {}
G.Compat = C

-- Vanilla SetHyperlink takes the item payload, not a colored chat hyperlink.
function C:TooltipItemString(value)
    if type(value)~="string" or string.len(value)>1024 then return nil end
    local payload=value
    if string.sub(payload,1,5)~="item:" then
        local _,_,item=string.find(payload,"|H(item:[^|]+)|h")
        payload=item
    end
    if not payload or string.sub(payload,1,5)~="item:" or string.find(payload,"::",1,true) or string.sub(payload,-1)==":" then return nil end
    local count=0
    for field in string.gfind(string.sub(payload,6),"([^:]+)") do
        if not string.find(field,"^%-?%d+$") then return nil end
        count=count+1; if count>16 then return nil end
        if count==1 and (not G:IsFinite(tonumber(field)) or tonumber(field)<=0) then return nil end
    end
    if count<4 then return nil end
    return payload
end

function C:ItemTooltip(owner,link,name)
    local tip=G.globals.GameTooltip
    if not tip then return false end
    local payload=self:TooltipItemString(link)
    local ok=pcall(function()
        tip:SetOwner(owner,"ANCHOR_RIGHT")
        if tip.ClearLines then tip:ClearLines() end
        local linked=false
        if payload and type(tip.SetHyperlink)=="function" then linked=pcall(tip.SetHyperlink,tip,payload) end
        if not linked then tip:AddLine(type(name)=="string" and name or G:Text("UNKNOWN_VALUE")) end
        tip:Show()
    end)
    if not ok and type(tip.Hide)=="function" then pcall(tip.Hide,tip) end
    return ok
end

function C:SafeCall(name, a1, a2)
    local fn = G.globals[name]
    if type(fn) ~= "function" then return nil end
    local ok, r1, r2, r3, r4
    if a2 ~= nil then ok, r1, r2, r3, r4 = pcall(fn, a1, a2)
    elseif a1 ~= nil then ok, r1, r2, r3, r4 = pcall(fn, a1)
    else ok, r1, r2, r3, r4 = pcall(fn) end
    if ok then return r1, r2, r3, r4 end
    return nil
end

function C:Epoch()
    local value = self:SafeCall("time")
    if G:IsFinite(value) and value >= 0 then return value end
    return nil
end

function C:Money()
    local value = self:SafeCall("GetMoney")
    if G:IsFinite(value) and value >= 0 and value <= 9007199254740991 and math.floor(value) == value then return value end
    return nil
end

local function validIdentity(value)
    return type(value) == "string" and value ~= "" and value ~= "UNKNOWN"
        and value ~= G.globals.UNKNOWN and value ~= G.globals.UNKNOWNBEING and value ~= G.globals.UNKNOWNOBJECT
end

function C:Identity()
    local name = self:SafeCall("UnitName", "player")
    local realm = self:SafeCall("GetRealmName")
    if not validIdentity(realm) then realm = self:SafeCall("GetCVar", "realmName") end
    local faction = self:SafeCall("UnitFactionGroup", "player")
    if not validIdentity(name) or not validIdentity(realm) or not validIdentity(faction) then return nil end
    -- Length prefixes prevent delimiter collisions without relying on modern GUIDs.
    local key = string.len(realm) .. ":" .. realm .. string.len(faction) .. ":" .. faction .. string.len(name) .. ":" .. name
    return { key = key, name = name, realm = realm, faction = faction }
end

function C:Profile()
    local profile = {
        lua = tostring(G.globals._VERSION or "unknown"),
        eventConvention = G.Events and G.Events.convention or "not observed",
        symbols = {},
    }
    local version, build, buildDate, interface = self:SafeCall("GetBuildInfo")
    profile.version = tostring(version or "unknown")
    profile.build = tostring(build or "unknown")
    profile.interface = tostring(interface or "unknown")
    local names = {"GetTime", "time", "date", "GetMoney", "GetRealmName", "UnitFactionGroup",
        "QueryAuctionItems", "CanSendAuctionQuery", "GetAuctionItemInfo", "CalculateAuctionDeposit",
        "PlaceAuctionBid", "StartAuction", "CancelAuction", "GetInboxHeaderInfo", "GetInboxItemLink", "GetInboxInvoiceInfo", "GetItemInfo"}
    for _, name in ipairs(names) do profile.symbols[name] = type(G.globals[name]) end
    local item = G.globals.C_Item
    profile.symbols["C_Item.GetItemInfo"] = type(item) == "table" and type(item.GetItemInfo) or "unavailable"
    profile.symbols["C_Item.GetItemSellPriceByID"] = type(item) == "table" and type(item.GetItemSellPriceByID) or "unavailable"
    -- Presence only: never call extension getters using an assumed signature.
    return profile
end
