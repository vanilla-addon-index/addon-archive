-- Read-only candidate Vanilla profile. No global hooks or trade calls.
local G = Goblinomics
local A = { id = "vanilla-nine-args-50-candidate", pageSize = 50, ownerVerified = false }
G.Auction = A
local signatureFields={"name", "rawLink", "quantity", "quality", "level", "minBid", "increment", "buyout", "bid", "owner", "timeBucket"}
local requiredFields={"name", "rawLink", "itemID", "quantity", "minBid", "increment", "buyout", "bid", "owner", "timeBucket"}

function A:Acquire(owner)
    if G.BetaAccess and not G.BetaAccess:Require() then return nil,G.BetaAccess:Message() end
    if self.lease and self.lease ~= owner then return nil, "Auction buffers are leased by another operation" end
    local now=self:Now()
    if not now or (self.notBefore and now < self.notBefore) then return nil, "Auction response drain is still active" end
    self.lease=owner
    return true
end

function A:Release(owner)
    if self.lease == owner then self.lease=nil end
end

function A:Integer(value, maximum)
    return G:IsFinite(value) and value >= 0 and value <= (maximum or 9007199254740991) and math.floor(value) == value
end

function A:Available()
    for _, name in ipairs({"QueryAuctionItems", "CanSendAuctionQuery", "GetNumAuctionItems", "GetAuctionItemInfo", "GetAuctionItemLink", "GetAuctionItemTimeLeft", "GetTime"}) do
        if type(G.globals[name]) ~= "function" then return nil, "Missing " .. name end
    end
    return true
end

function A:Now()
    local value = G.Compat:SafeCall("GetTime")
    if G:IsFinite(value) and value >= 0 then return value end
    return nil
end

function A:Permitted()
    local ok, value = pcall(G.globals.CanSendAuctionQuery)
    if not ok then return nil, "Throttle getter failed" end
    return value == true or value == 1
end

function A:Send(query, page)
    local ok = pcall(G.globals.QueryAuctionItems, query.name or "", query.minLevel, query.maxLevel,
        query.invType, query.class, query.subclass, page, query.usable==true, query.quality)
    if not ok then return nil, "Query call failed; response ownership uncertain" end
    return true
end

function A:Counts()
    local ok, batch, total = pcall(G.globals.GetNumAuctionItems, "list")
    if not ok or not self:Integer(batch, 50) or not self:Integer(total, 1000000) or batch > total then
        return nil, "Unsupported auction count shape"
    end
    return { batch = batch, total = total }
end

function A:Row(index, query, kind, trade)
    kind=kind or "list"
    local ok, name, texture, count, quality, usable, level, minBid, increment, buyout, bid, highBidder, owner, saleStatus = pcall(G.globals.GetAuctionItemInfo, kind, index)
    if not ok then return nil, "Auction row getter failed" end
    local linkOK, link = pcall(G.globals.GetAuctionItemLink, kind, index)
    local timeOK, timeLeft = pcall(G.globals.GetAuctionItemTimeLeft, kind, index)
    if not linkOK or not timeOK then return nil, "Auction link/time getter failed" end
    -- Native 1.12 GetAuctionItemInfo's uncached-item branch returns this
    -- entire synthetic tuple. Its 1/0 values are defaults, not auction facts.
    local placeholder
    if name==nil and texture==nil and count==1 and quality==-1 and usable==nil
        and level==0 and minBid==0 and increment==0 and buyout==0 and bid==0
        and highBidder==nil and owner==nil then
        placeholder={quantity=count,quality=quality,level=level,minBid=minBid,increment=increment,buyout=buyout,bid=bid}
        count=nil; quality=nil; level=nil; minBid=nil; increment=nil; buyout=nil; bid=nil
    end
    if name ~= nil and (type(name) ~= "string" or string.len(name) > 128) then return nil, "Unsupported name shape" end
    if owner ~= nil and (type(owner) ~= "string" or string.len(owner) > 128) then return nil, "Unsupported owner shape" end
    if link ~= nil and (type(link) ~= "string" or string.len(link) > 1024) then return nil, "Unsupported link shape" end
    if count ~= nil and (not self:Integer(count, 100000) or count == 0) then return nil, "Unsupported quantity" end
    for _, value in pairs({minBid=minBid, increment=increment, buyout=buyout, bid=bid}) do
        if not self:Integer(value) then return nil, "Unsupported money shape" end
    end
    if quality ~= nil and not self:Integer(quality, 100) then return nil, "Unsupported quality" end
    if level ~= nil and not self:Integer(level, 1000) then return nil, "Unsupported level" end
    if timeLeft ~= nil and not self:Integer(timeLeft, 100) then return nil, "Unsupported time bucket" end
    if name and name ~= "" and name ~= "UNKNOWN" and name ~= G.globals.UNKNOWN and query.name and query.name ~= "" and not string.find(string.lower(name), string.lower(query.name), 1, true) then
        return nil, "Results do not match requested name; possible foreign query"
    end
    local _, _, raw = string.find(link or "", "(item:%d+[^|%s]*)")
    local _, _, itemID = string.find(raw or "", "^item:(%d+)")
    itemID = tonumber(itemID)
    if itemID and (itemID == 0 or not self:Integer(itemID)) then itemID = nil end
    local row={name=name, rawLink=link, itemKey=raw, itemID=itemID, quantity=count, quality=quality, level=level,
        minBid=minBid, increment=increment, buyout=buyout, bid=bid, owner=owner, timeBucket=timeLeft,
        incomplete=false, ordinal=index}
    -- Extra fields are transient M4 facts, never inferred from row position.
    if trade then
        row.highBidder=highBidder; row.saleStatus=saleStatus; row.usable=usable
        if type(texture)=="string" and string.len(texture)<=1024 then row.texture=texture end
    end
    if placeholder then row.nativePlaceholder=true; row.rawPlaceholder=placeholder end
    for _, field in ipairs(requiredFields) do
        local value=row[field]
        if value == nil or value == "" or ((field=="name" or field=="owner") and (value=="UNKNOWN" or value==G.globals.UNKNOWN)) then
            row.missing=row.missing or {}
            row.missing[field]=true; row.incomplete=true
            if field~="owner" and field~="timeBucket" then row.missingCore=true end
        end
    end
    return row
end

function A:Signature(row)
    local values = {}
    for _, name in ipairs(signatureFields) do
        local value = tostring(row[name])
        table.insert(values, string.len(value) .. ":" .. value)
    end
    return table.concat(values, "")
end

function A:Refines(previous, current)
    for _, field in ipairs(signatureFields) do
        if previous[field] ~= nil and previous[field] ~= "" and not (previous.missing and previous.missing[field]) then
            if current[field] ~= previous[field] then return false end
        end
    end
    return true
end
