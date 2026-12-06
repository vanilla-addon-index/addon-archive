-- Read-only adapters for saved price facts, not foreign addon functions/code.
local G=Goblinomics
local C={version=1,sources={"Auctionator","Auctioneer","aux"}}
G.Comparison=C
local function get(value,key) if type(value)=="table" then return rawget(value,key) end end
local function tableAt(value,key) local result=get(value,key); if type(result)=="table" then return result end end
local function point(value)
    if not G:IsFinite(value) or value<=0 then return nil end
    if G.Auction:Integer(value) then return {total=value,quantity=1} end
    -- Auctioneer even medians can be half a copper; never silently round them.
    if G.Auction:Integer(value*2) then return {total=value*2,quantity=2} end
    return nil
end
local function missing(source,message)
    return {source=source,status=message,statistic="Unavailable",match="No supported matching value",age="Unknown"}
end

function C:CopyRecord(record)
    local value=G.Pricing:Value(get(record,"point"))
    if not value or value<=0 then return nil end
    local copy={point={total=record.point.total,quantity=record.point.quantity}}
    if record.point.otherTotal~=nil then return nil end
    for _,key in ipairs({"source","statistic","scope","match","age","status","countKind","unitBasis"}) do
        local text=get(record,key)
        if text~=nil and (type(text)~="string" or string.len(text)>512) then return nil end
        copy[key]=text
    end
    if not copy.source or not copy.statistic or not copy.scope or not copy.match or not copy.age then return nil end
    for _,key in ipairs({"count","readAt","copiedAt","bucketAt","bucketEnd"}) do
        local number=get(record,key)
        if number~=nil and not G.Auction:Integer(number) then return nil end
        copy[key]=number
    end
    if get(record,"daily")~=nil then
        local daily=G.Pricing:Value(record.daily)
        if not daily or daily<=0 or record.daily.otherTotal~=nil then return nil end
        copy.daily={total=record.daily.total,quantity=record.daily.quantity}
    end
    if get(record,"expired")~=nil and type(record.expired)~="boolean" then return nil end
    copy.expired=get(record,"expired")
    return copy
end

function C:Keys(entry)
    local _,_,id,enchant,suffix=string.find((entry.itemKey or "")..":","^item:(%d+):(%-?%d+):(%-?%d+):")
    id,enchant,suffix=tonumber(id),tonumber(enchant),tonumber(suffix)
    if id~=entry.itemID or not G.Auction:Integer(enchant) or not G:IsFinite(suffix) or math.floor(suffix)~=suffix or math.abs(suffix)>9007199254740991 then return nil end
    return {aux=tostring(id)..":"..suffix,auctioneer=tostring(id)..":"..suffix..":"..enchant,enchant=enchant}
end

function C:Auctionator(entry,identity)
    local root=get(G.globals,"AUCTIONATOR_PRICE_DATABASE")
    if type(root)~="table" then return missing("Auctionator","Addon database is not loaded") end
    if get(root,"__dbversion")~=2 then return missing("Auctionator","Unsupported database version; preserved") end
    local scope=identity.realm.."_"..identity.faction
    local data=tableAt(root,scope)
    if not data then return missing("Auctionator","No database for "..scope) end
    local price=get(data,entry.name)
    local value=G.Auction:Integer(price) and point(price) or nil
    if not value then return missing("Auctionator","No supported price for this exact localized name") end
    return {source="Auctionator",point=value,statistic="Stored low / item (floor-rounded)",scope=scope,unitBasis="item; source floor rounding",
        match="Name only; variant/stack/charges unverified",age="Per-item age unknown",status="Loaded database v2"}
end

function C:Auctioneer(entry,identity,realm)
    local root=get(G.globals,"AuctionConfig")
    if type(root)~="table" then return missing("Auctioneer","Addon database is not loaded") end
    if get(root,"version")~=30600 then return missing("Auctioneer","Unsupported database version; no converter executed") end
    local keys=self:Keys(entry)
    if not keys then return missing("Auctioneer","Unsupported raw item variant") end
    local scope=realm.."-"..identity.faction
    local stats=tableAt(root,"stats")
    local medians=tableAt(tableAt(stats,"histmed"),scope)
    local counts=tableAt(tableAt(stats,"histcount"),scope)
    local value=point(get(medians,keys.auctioneer)); local count=get(counts,keys.auctioneer)
    if not value or not G.Auction:Integer(count,100000000) or count<1 then
        return missing("Auctioneer","No supported cached historical median for "..scope.."; raw compressed history is not executed/expanded")
    end
    return {source="Auctioneer",point=value,count=count,countKind="cached observations, not unique auctions",
        statistic="Cached historical median / item",scope=scope,age="Per-item observation dates unknown",unitBasis="item; cached source statistic",
        match="ID + suffix + enchant; other link fields/stack/charges unverified",status="Loaded database 30600; cache may be stale"}
end

function C:AuxRecord(raw,now)
    if type(raw)~="string" or string.len(raw)>4096 then return nil end
    local _,_,endText,dailyText,historyText=string.find(raw,"^([^#]*)#([^#]*)#([^#]*)$")
    if not endText then return nil end
    local ending=tonumber(endText); local daily=dailyText~="" and tonumber(dailyText) or nil
    if not G.Auction:Integer(ending) or ending<1 or (dailyText~="" and (not G.Auction:Integer(daily) or not point(daily))) then return nil end
    local samples={}; local previous
    if historyText~="" then
        for token in string.gfind(historyText..";","(.-);") do
            if table.getn(samples)>=11 then return nil end
            local _,_,priceText,timeText=string.find(token,"^([^@]+)@([^@]+)$")
            local price,epoch=tonumber(priceText),tonumber(timeText)
            if not G.Auction:Integer(price) or not point(price) or not G.Auction:Integer(epoch) or epoch<1 or (previous and epoch>previous) then return nil end
            table.insert(samples,{price=price,at=epoch}); previous=epoch
        end
    end
    local value,latest
    if table.getn(samples)>0 then
        latest=samples[1].at
        local total=0
        for _,sample in ipairs(samples) do
            local days=math.floor((latest-sample.at)/86400+0.5)
            sample.weight=math.pow(0.99,days); total=total+sample.weight
        end
        table.sort(samples,function(a,b) return a.price<b.price end)
        local accumulated=0
        for _,sample in ipairs(samples) do accumulated=accumulated+sample.weight; if accumulated>=total/2 then value=sample.price; break end end
    else value=daily end
    if not point(value) then return nil end
    return {point=point(value),daily=point(daily),bucketAt=latest,bucketEnd=ending,count=table.getn(samples),
        expired=G:IsFinite(now) and ending<=now or false}
end

function C:Aux(entry,identity,realm,now)
    local root=get(G.globals,"aux")
    if type(root)~="table" then return missing("aux","Addon database is not loaded") end
    local keys=self:Keys(entry)
    if not keys then return missing("aux","Unsupported raw item variant") end
    local faction=identity.faction
    -- Supplied fork explicitly stores both Nordanaar factions under Horde.
    if realm=="Nordanaar" then faction="Horde" end
    local scope=realm.."|"..faction
    local history=tableAt(tableAt(tableAt(root,"faction"),scope),"history")
    local record=self:AuxRecord(get(history,keys.aux),now)
    if not record then return missing("aux","No supported #/@ daily-minimum record for "..scope) end
    record.source="aux"; record.scope=scope
    record.statistic=record.count>0 and "Weighted daily minima / aux unit" or "Stored daily minimum / aux unit"
    record.unitBasis="aux quantity: remaining charges when known, otherwise items"
    record.countKind="daily minimum points, not auction rows"
    record.match="ID + suffix; aux units may mean charges; enchant/stack unverified; local/shared origins mixed"
    if faction~=identity.faction then record.match=record.match.."; fork faction override" end
    local bucket=record.bucketAt or record.bucketEnd
    local date=G.Compat:SafeCall("date","%Y-%m-%d",bucket)
    record.age=record.bucketAt and ("Daily bucket: "..tostring(date or "unknown").."; not exact observation time") or ("Bucket end: "..tostring(date or "unknown").."; per-item age unknown")
    record.status=record.expired and "Saved record; day rollover pending (read-only)" or "Recognized saved history format; addon version unverified"
    return record
end

function C:Signature(record)
    local pieces={}
    for _,key in ipairs({"source","statistic","scope","match","age","count","bucketAt","bucketEnd","unitBasis"}) do
        local value=record[key]
        if type(value)=="number" then value=string.format("%.0f",value) else value=tostring(value) end
        table.insert(pieces,string.len(value)..":"..value)
    end
    for _,key in ipairs({"point","daily"}) do
        local value=record[key]
        if value then table.insert(pieces,string.format("%.0f/%.0f",value.total,value.quantity)) else table.insert(pieces,"unknown") end
    end
    return table.concat(pieces,"|")
end

function C:Key(entry)
    local scope=G.Market:Scope()
    if not scope or scope~=G.Market.scope then return nil end
    return G.Pricing:MemoryKey(scope,entry.itemKey,entry.quantity)
end

function C:Saved(key,source)
    local root=tableAt(G.Storage.db and G.Storage.db.legacySummaries,"databaseComparison")
    if get(root,"version")~=1 then return nil end
    local entry=tableAt(tableAt(root,"entries"),key)
    local record=tableAt(entry,source)
    if get(record,"source")~=source then return nil end
    local copy=self:CopyRecord(record)
    if not copy then return nil end
    copy.fromCache=true
    copy.status="Saved comparison copy; source addon data unavailable"
    return copy
end

function C:Read(entry)
    local identity=G.Storage.identity
    local key=self:Key(entry)
    if not identity or not key then return nil,"Market identity changed; refresh prices" end
    local realm=G.Compat:SafeCall("GetCVar","realmName") or identity.realm
    if type(realm)~="string" or realm=="" then realm=identity.realm end
    local now=G.Compat:Epoch()
    local records={self:Auctionator(entry,identity),self:Auctioneer(entry,identity,realm),self:Aux(entry,identity,realm,now)}
    for i,record in ipairs(records) do
        record.readAt=now
        if not record.point then
            local cached=self:Saved(key,record.source)
            if cached then cached.unavailableReason=record.status; records[i]=cached end
        end
    end
    return {version=1,key=key,itemID=entry.itemID,itemKey=entry.itemKey,quantity=entry.quantity,name=entry.name,records=records}
end

function C:Save(preview)
    if not G.Storage.db or G.Storage.readOnly then return nil,"Storage is read-only" end
    if type(preview)~="table" or preview.version~=1 or type(preview.records)~="table" or preview.key~=self:Key(preview) then return nil,"Refresh the comparison before saving" end
    local summaries=G.Storage.db.legacySummaries
    local root=get(summaries,"databaseComparison")
    if root~=nil and (type(root)~="table" or get(root,"version")~=1 or type(get(root,"entries"))~="table") then return nil,"Unknown comparison data preserved" end
    if not root then root={version=1,entries={}} end
    local entries=root.entries
    if entries[preview.key]~=nil and type(entries[preview.key])~="table" then return nil,"Unknown comparison entry preserved" end
    if not entries[preview.key] then local count=0; for _ in pairs(entries) do count=count+1; if count>=1000 then return nil,"Comparison-copy capacity reached; existing copies preserved" end end end
    local staged=G.Schema:CopyShallow(entries[preview.key] or {})
    local count,loaded=0,0
    for i,record in ipairs(preview.records) do
        if record.source~=self.sources[i] then return nil,"Unsupported comparison source" end
        if record.point and not record.fromCache then
            local copy=self:CopyRecord(record)
            if not copy then return nil,"Invalid comparison price" end
            loaded=loaded+1
            local existing=staged[record.source]
            local previous=existing and self:CopyRecord(existing)
            if existing~=nil and not previous then return nil,"Unknown saved source entry preserved" end
            if not previous or self:Signature(previous)~=self:Signature(copy) then
                copy.copiedAt=G.Compat:Epoch(); staged[record.source]=copy; count=count+1
            end
        end
    end
    if count==0 then
        if loaded>0 then return true,"Saved comparison already matches this preview" end
        return nil,"No new loaded-source values to save"
    end
    entries[preview.key]=staged; summaries.databaseComparison=root
    return true,"Comparison copy saved separately; Smart Pricing and source databases are unchanged"
end
