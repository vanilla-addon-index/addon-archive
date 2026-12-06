local G = Goblinomics
local D = { maxSessions = 20, maxRows = 100000 }
G.ScanStore = D

function D:ValidRecord(record)
    if type(record) ~= "table" or record.recordVersion ~= 1 or type(record.id) ~= "string" or type(record.state) ~= "string" then return false end
    if type(record.mode) ~= "string" or type(record.character) ~= "string" or type(record.plan) ~= "table" then return false end
    for _, field in ipairs({"rows", "pages", "passRows", "passPages", "query", "page", "segment", "requests", "events", "rejected", "retries", "incompletePages", "totalChanges"}) do
        if not G.Auction:Integer(record[field], 100000000) then return false end
    end
    if record.rows > self.maxRows then return false end
    if record.archived~=nil and type(record.archived)~="boolean" then return false end
    for _,field in ipairs({"countDiscrepancies","permissionFencedPages","eventOnlyPages","hydrationPasses","readPasses","readRestarts","nativePlaceholderReads"}) do
        if record[field]~=nil and not G.Auction:Integer(record[field],100000000) then return false end
    end
    if record.missingFieldCounts~=nil then
        if type(record.missingFieldCounts)~="table" then return false end
        local count=0
        for field,value in pairs(record.missingFieldCounts) do
            count=count+1
            if count>16 or type(field)~="string" or not G.Auction:Integer(value,100000000) then return false end
        end
    end
    for _, field in ipairs({"elapsed", "throttleWait", "processingSeconds"}) do
        if not G:IsFinite(record[field]) or record[field] < 0 then return false end
    end
    local latency=record.latency
    if type(latency) ~= "table" or not G.Auction:Integer(latency.count, 100000000) then return false end
    if not G:IsFinite(latency.sum) or latency.sum < 0 or not G:IsFinite(latency.squares) or latency.squares < 0 then return false end
    local cycle=record.cycle
    if type(cycle) ~= "table" or not G.Auction:Integer(cycle.count, 100000000) then return false end
    if not G:IsFinite(cycle.sum) or cycle.sum < 0 or not G:IsFinite(cycle.squares) or cycle.squares < 0 then return false end
    return true
end

function D:Capacity(extra)
    if G.Storage.readOnly or not G.Storage.db then return nil, "Storage is read-only" end
    local sessions, rows = 0, 0
    for id, record in pairs(G.Storage.db.scanSessions) do
        sessions = sessions + 1
        if sessions > self.maxSessions then return nil, "Scan session capacity reached; existing data preserved" end
        if not self:ValidRecord(record) or id ~= record.id then
            return nil, "Unknown or invalid scan record preserved; scanning disabled"
        end
        if not record.archived then rows = rows + record.rows end
    end
    if rows + (extra or 0) > self.maxRows then return nil, "Observation capacity reached; committed pages preserved" end
    return sessions
end

function D:Create(plan, mode, policy)
    self:TrimRecords()
    local count, reason = self:Capacity()
    if not count then return nil, reason end
    if count >= self.maxSessions then return nil, "Preparing scan storage; try again when price preparation finishes" end
    local identity = G.Storage.identity
    if not identity then return nil, "Waiting for character identity" end
    local db = G.Storage.db
    local sequence = db.meta.nextLocalSequence
    if not G.Auction:Integer(sequence, 9007199254740990) then return nil, "Invalid local sequence" end
    local id = "scan:" .. sequence
    if db.scanSessions[id] ~= nil or db.observations[id] ~= nil then return nil, "Local ID collision preserved" end
    local record = { id=id, recordVersion=1, mode=mode, plan=G.Schema:CopyTree(plan), policy=G.Schema:CopyShallow(policy),
        market=string.len(identity.realm)..":"..identity.realm..string.len(identity.faction)..":"..identity.faction..":pool:unverified",
        character=identity.key, profile=G.Auction.id, startedAt=G.Compat:Epoch(), clock="client epoch semantics pending",
        state="Queued", segment=1, query=1, page=0, rows=0, pages=0, passRows=0, passPages=0,
        requests=0, events=0, rejected=0, retries=0, incompletePages=0, totalChanges=0, elapsed=0, throttleWait=0,
        latency={count=0,sum=0,squares=0}, cycle={count=0,sum=0,squares=0}, processingSeconds=0, eligibleForFullAggregate=false,
        attribution="heuristic; no server request token", uniqueSupplyKnown=false, coverage="partial" }
    db.meta.nextLocalSequence = sequence + 1
    db.observations[id] = {}
    db.scanSessions[id] = record
    return record
end

function D:Commit(record, page)
    local db = G.Storage.db
    if G.Storage.readOnly or not db or record.archived then return nil,"Scan is read-only or already summarized" end
    if db.scanSessions[record.id] ~= record or type(db.observations[record.id]) ~= "table" then return nil, "Scan storage changed" end
    local verified=page.stable or (page.validationVersion==2 and page.captureVerified==true)
    if page.segment ~= record.segment or page.query ~= record.query or page.page ~= record.page or not verified then return nil, "Invalid page commit" end
    if table.getn(page.rows) > 50 then return nil, "Page size exceeds verified candidate" end
    local key = page.segment .. ":" .. page.query .. ":" .. page.page
    local existing = db.observations[record.id][key]
    if existing then
        if (existing.signature or (self.signatures and self.signatures[existing])) == page.signature and page.signature~=nil then return true, "already committed" end
        return nil, "Conflicting accepted page revision; preserving existing data"
    end
    local capacity, reason = self:Capacity(table.getn(page.rows))
    if not capacity then return nil, reason end
    for index, row in ipairs(page.rows) do
        if type(row) ~= "table" or row.ordinal ~= index then return nil, "Invalid observation ordinal" end
        if row.quantity ~= nil and (not G.Auction:Integer(row.quantity, 100000) or row.quantity == 0) then return nil, "Invalid observation quantity" end
        for _, field in ipairs({"buyout", "minBid", "increment", "bid"}) do
            if row[field] ~= nil and not G.Auction:Integer(row[field]) then return nil, "Invalid observation amount" end
        end
    end
    -- Publish a complete page object, then its checkpoint marker. No yield in between.
    page.acceptedRevision = 1
    db.observations[record.id][key] = self:PackPage(page)
    record.rows = record.rows + table.getn(page.rows)
    record.pages = record.pages + 1
    record.passRows = record.passRows + table.getn(page.rows)
    record.passPages = record.passPages + 1
    if page.incomplete then record.incompletePages = record.incompletePages + 1 end
    if page.countMismatch then
        record.countDiscrepancies=(record.countDiscrepancies or 0)+1
        record.lastCountMismatch={query=page.query,page=page.page,expected=page.expectedBatch,actual=table.getn(page.rows),total=page.total}
    end
    if page.overlapUncertain then record.overlapUncertain=true end
    for _, row in ipairs(page.rows) do
        if row.missing then
            record.missingFieldCounts=record.missingFieldCounts or {}
            for field in pairs(row.missing) do record.missingFieldCounts[field]=(record.missingFieldCounts[field] or 0)+1 end
        end
    end
    record.lastObservedAt = page.observedAt
    record.checkpoint = {segment=page.segment, query=page.query, page=page.page, acceptedRevision=1}
    return true
end

function D:Interrupt()
    if not G.Storage.db then return end
    local count = 0
    for _, record in pairs(G.Storage.db.scanSessions) do
        count = count + 1
        if count > self.maxSessions then return end
        if self:ValidRecord(record) then
            local terminal = record.state == "Complete" or record.state == "FailedPartial" or record.state == "CanceledPartial" or record.state == "InterruptedPartial"
            if not terminal then
                record.state = "InterruptedPartial"
                record.coverage = "partial"
                record.eligibleForFullAggregate = false
                record.reason = "Client reload/logout interrupted this scan; resume restarts the query plan"
            end
        end
    end
end

-- Compact, reversible row tuples avoid persisting long page signatures and
-- repeated field names. Live trading never consumes these historical tuples.
D.rowFields={"name","rawLink","itemKey","itemID","quantity","quality","level","minBid","increment","buyout","bid","owner","timeBucket","incomplete","missingCore","missing","nativePlaceholder","rawPlaceholder"}
function D:PackPage(page)
    local result={}
    for key,value in pairs(page) do if key~="rows" and key~="signature" and key~="attribution" then result[key]=value end end
    result.format=2; result.rows={}
    for i,row in ipairs(page.rows) do
        local tuple={}
        for n,field in ipairs(self.rowFields) do if row[field]~=nil then tuple[n]=row[field] end end
        result.rows[i]=tuple
    end
    -- Kept only in memory for duplicate/conflict detection during this run.
    self.signatures=self.signatures or {}; self.signatures[result]=page.signature
    return result
end
function D:Page(page)
    if type(page)~="table" then return nil end
    if page.format==nil then self:ValidateRows(page.rows); return page end
    if page.format~=2 or type(page.rows)~="table" then error("Unsupported compact scan page; data preserved") end
    local result={}
    for key,value in pairs(page) do if key~="rows" then result[key]=value end end
    result.signature=self.signatures and self.signatures[page]
    result.rows={}
    for i,tuple in ipairs(page.rows) do
        if type(tuple)~="table" then error("Invalid compact scan row; data preserved") end
        local row={ordinal=i}
        for n,field in ipairs(self.rowFields) do row[field]=tuple[n] end
        result.rows[i]=row
    end
    self:ValidateRows(result.rows)
    return result
end
function D:ValidateRows(rows)
    if type(rows)~="table" or table.getn(rows)>50 then error("Invalid observation rows preserved") end
    for i,row in ipairs(rows) do
        if type(row)~="table" or row.ordinal~=i then error("Invalid observation ordinal preserved") end
        for _,field in ipairs({"quantity","itemID","quality","level","minBid","increment","buyout","bid","timeBucket"}) do
            if row[field]~=nil and not G.Auction:Integer(row[field]) then error("Invalid observation value preserved") end
        end
        for _,field in ipairs({"name","itemKey","rawLink","owner"}) do
            if row[field]~=nil and (type(row[field])~="string" or string.len(row[field])>4096) then error("Invalid observation text preserved") end
        end
    end
end
function D:TrimRecords()
    if not G.Storage.db then return end
    local list={}; local count=0
    for id,record in pairs(G.Storage.db.scanSessions) do
        count=count+1
        if self:ValidRecord(record) and record.archived then table.insert(list,record) end
    end
    table.sort(list,function(a,b) return (tonumber(string.sub(a.id,6)) or 0)<(tonumber(string.sub(b.id,6)) or 0) end)
    for _,record in ipairs(list) do
        if count<self.maxSessions then break end
        if not G.Scan or G.Scan.record~=record then
            G.Storage.db.scanSessions[record.id]=nil; G.Storage.db.observations[record.id]=nil; count=count-1
        end
    end
end
function D:HasRaw(scope)
    if not G.Storage.db then return false end
    for id,record in pairs(G.Storage.db.scanSessions) do
        if type(record)~="table" then return true end
        if not record.archived and record.mode~="probe" and record.market==scope and type(G.Storage.db.observations[id])=="table" and record.rows>0 then return true end
    end
    return false
end
function D:Retire(records)
    local db=G.Storage.db
    if G.Storage.readOnly or not db or (G.Scan:Active() and not G.Scan.preparing) or G.Scan.state=="Paused" then return nil end
    local removed=0
    for _,record in ipairs(records) do
        if db.scanSessions[record.id]==record and not record.archived then
            removed=removed+record.rows
            db.observations[record.id]={}; record.archived=true; record.archivedAt=G.Compat:Epoch()
        end
    end
    db.meta.scanRetention={version=1,policy="summaries-after-scan",rowsRetired=(db.meta.scanRetention and db.meta.scanRetention.rowsRetired or 0)+removed,at=G.Compat:Epoch()}
    self.signatures=nil
    self:TrimRecords()
    return removed
end
function D:Maintain()
    if self.maintenanceTask then return end
    self.maintenanceTask=G.Work:After(0,function()
        D.maintenanceTask=nil
        if G.Storage.readOnly or not G.Storage.identity or G.Scan:Active() or G.Scan.state=="Paused" then return end
        local scope=G.Market:Scope()
        for _,record in pairs(G.Storage.db.scanSessions) do
            if D:ValidRecord(record) and not record.archived and record.market==scope then G.Market:Begin(true); break end
        end
    end)
end
