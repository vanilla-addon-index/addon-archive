-- Inventory hover prices use own scoped observations and the static vendor
-- engine only. No AH query, merchant scan, foreign database or item-ID sweep.
local G=Goblinomics
local U=G.Tooltips
function U:Reindex()
    local M=G.Market; local scope=M:Scope()
    if not G.Storage:GetSetting("bagPriceTooltips") or M.building or not scope or M.scope~=scope then return end
    if self.bagIndex==M.index and self.bagGeneration==M.generation and self.bagScope==scope then return end
    if self.bagJob and self.bagJob.entries==M.index and self.bagJob.generation==M.generation and self.bagJob.scope==scope then return end
    local job={entries=M.index,generation=M.generation,scope=scope,index=1,map={}}
    self.bagJob=job
    local function step()
        if U.bagJob~=job then return end
        if M.building or M.index~=job.entries or M.generation~=job.generation or M:Scope()~=job.scope then U.bagJob=nil; return end
        local count=math.min(table.getn(job.entries),M.maxCohorts)
        local finish=math.min(count,job.index+199)
        for i=job.index,finish do
            local entry=job.entries[i]; local point=type(entry)=="table" and entry.latest
            local low=point and G.Pricing:Value(point.low)
            if low and low>0 and G.Compat:TooltipItemString(entry.itemKey) then
                local previous=job.map[entry.itemKey]
                local at=G:IsFinite(point.at) and point.at or 0
                local oldAt=previous and G:IsFinite(previous.latest.at) and previous.latest.at or 0
                if not previous or at>oldAt or (at==oldAt and low<G.Pricing:Value(previous.latest.low)) then job.map[entry.itemKey]=entry end
            end
        end
        job.index=finish+1
        if job.index>count then
            U.bagLookup=job.map; U.bagIndex=job.entries; U.bagGeneration=job.generation; U.bagScope=job.scope; U.bagJob=nil
        elseif not G.Work:After(0,step) then U.bagJob=nil end
    end
    if not G.Work:After(0,step) then self.bagJob=nil end
end
function U:EnsureBagPrices()
    local M=G.Market; local scope=M:Scope(); local db=G.Storage.db
    if not G.Storage:GetSetting("bagPriceTooltips") or not scope or not db then return end
    if M.building then return end
    if M.scope~=scope or M.dirty then
        -- Rebuild existing local observations once per changed context. Failure
        -- cannot cause repeated work on every mouse move or any server query.
        local attempt=tostring(db)..scope..tostring(M.generation)..tostring(G.Scan.state)
        if self.bagAttempt~=attempt then
            self.bagAttempt=attempt
            if db.markets[scope] or next(db.scanSessions) then M:Begin() end
        end
    end
    self:Reindex()
end
function U:BagLines(item,quantity)
    self:EnsureBagPrices()
    local _,_,id=string.find(item,"^item:(%d+)")
    local lines={"|cffffd700Goblinomics|r"}
    if not id then return lines end
    local function price(value)
        if not G:IsFinite(value) or value<0 then return G:Text("UNKNOWN") end
        return (value~=math.floor(value) and "~" or "")..G.MarketUI:Money(value,true)
    end
    local function pair(label,unit)
        table.insert(lines,label..G:Text("TIP_BAG_UNIT")..": "..price(unit))
        if G.Auction:Integer(quantity,100000) and quantity>1 then
            table.insert(lines,label..string.format(G:Text("TIP_BAG_STACK"),quantity)..": "..price(unit and unit*quantity))
        elseif quantity==nil then table.insert(lines,label.." / stack: "..G:Text("UNKNOWN")) end
    end
    local M=G.Market; local scope=M:Scope()
    local ready=scope and M.scope==scope and not M.building and self.bagScope==scope and self.bagIndex==M.index and self.bagGeneration==M.generation
    local entry=ready and self.bagLookup and self.bagLookup[item]
    local point=entry and entry.latest; local now=G.Compat:Epoch()
    if point and G:IsFinite(point.at) and now and point.at>now then point=nil end
    local low=point and G.Pricing:Value(point.low)
    pair(G:Text("TIP_BAG_AH"),low)
    if point then
        local at=G:IsFinite(point.at) and G.Compat:SafeCall("date","%Y-%m-%d %H:%M",point.at)
        local stale=now and G:IsFinite(point.at) and now-point.at>G.Pricing.defaults.staleSeconds
        table.insert(lines,G:Text("TIP_BAG_SEEN")..": "..tostring(at or G:Text("UNKNOWN"))..(stale and " |cffff8080("..G:Text("TIP_BAG_OLD")..")|r" or ""))
        if point.partial then table.insert(lines,G:Text("TIP_BAG_PARTIAL")) end
    else table.insert(lines,G:Text((M.building or self.bagJob) and "TIP_BAG_LOADING" or "TIP_BAG_NO_AH")) end
    local vendor=G.Vendor:Lookup(tonumber(id))
    pair(G:Text("TIP_BAG_NPC"),vendor)
    if vendor==nil then table.insert(lines,G:Text("TIP_BAG_NO_NPC")) end
    return lines
end
