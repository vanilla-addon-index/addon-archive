-- Scoped, dated price samples. Never a full-market supply aggregate.
local G=Goblinomics
local M={generation=0,dirty=true,index={},maxCohorts=20000,maxPoints=40000,retentionDays=31,status="Open Market to prepare observed prices"}
G.Market=M

function M:Scope()
    local identity=G.Storage.identity
    if not identity then return nil end
    return string.len(identity.realm)..":"..identity.realm..string.len(identity.faction)..":"..identity.faction..":pool:unverified"
end

function M:Day(epoch)
    if not G:IsFinite(epoch) then return nil end
    local day=G.Compat:SafeCall("date","%Y-%m-%d",epoch)
    if type(day)=="string" and string.find(day,"^%d%d%d%d%-%d%d%-%d%d$") then return day end
    return nil
end

function M:Invalidate()
    self.dirty=true
    if self.building then self.invalidatedWhileBuilding=true end
end

function M:ProgressText()
    local job=self.historyJob
    if self.building and job then
        return (job.phase=="decode" and "Loading observed prices: " or "Prices available; preparing save: ")..tostring(job.completed or 0).." / "..tostring(job.total or "?")..(job.phase=="decode" and " blocks" or " items")
    end
    if self.building and self.validateEntries then return "Checking observed prices: "..math.min((self.validateIndex or 1)-1,table.getn(self.validateEntries)).." / "..table.getn(self.validateEntries).." items" end
    return self.status
end

function M:RefreshProgress(force)
    if not G.MarketUI then return end
    local ok,why=pcall(G.MarketUI.Refresh,G.MarketUI,force)
    if not ok then G:ReportError("market progress",why) end
end

function M:ValidPoint(point)
    if type(point)~="table" or not G.Auction:Integer(point.count,100000) or type(point.source)~="string"
        or (point.at~=nil and (not G:IsFinite(point.at) or point.at<0)) or type(point.sample)~="table"
        or not G.Auction:Integer(point.sample.count,100000) then return false end
    for _,key in ipairs({"low","median","high","robust"}) do if point[key]~=nil and not G.Pricing:Value(point[key]) then return false end end
    for _,key in ipairs({"low","median","high","robust"}) do if point.sample[key]~=nil and not G.Pricing:Value(point.sample[key]) then return false end end
    for _,key in ipairs({"observations","bidOnly","unknownSellers","ownExcluded"}) do if not G.Auction:Integer(point[key],100000) then return false end end
    return true
end

function M:Begin(retire,onDone)
    if self.building then
        if retire then
            self.retire=true
            for id,record in pairs(G.Storage.db.scanSessions) do
                if type(record)=="table" and not record.archived and record.market==self.scope and not (self.sessionIDs and self.sessionIDs[id]) then self.repeatRetirement=true end
            end
        end
        if onDone then self.onDone=onDone end
        return true
    end
    if G.Scan:Active() and not G.Scan.preparing then self.status="Finish or pause the scan before rebuilding prices"; return nil,self.status end
    if G.Storage.readOnly or not G.Storage.db then self.status="Storage is read-only; existing data preserved"; return nil,self.status end
    local scope=self:Scope()
    if not scope then self.status="Waiting for character/market identity"; return nil,self.status end
    local db=G.Storage.db
    local saved=db.markets[scope]
    self.indexReady=false; self.invalidatedWhileBuilding=false
    if type(saved)=="table" and saved.priceVersion==3 and saved.encoding=="archive-fieldkeys-v1" then
        self.scope=scope; self.building=true; self.retire=retire==true; self.onDone=onDone; self.status="Loading observed price history..."
        local job,why=G.HistoryCodec:UnpackedAsync(saved,function(expanded,reason)
            M.historyJob=nil; M.building=false
            if not expanded then M:Stopped("Invalid encoded history preserved: "..tostring(reason)); return end
            if G.Storage.db~=db or db.markets[scope]~=saved then M:Stopped("Market context changed; encoded history retained"); return end
            db.markets[scope]=expanded
            local ok,message=M:Begin(M.retire,M.onDone)
            if not ok then M:Stopped(message) end
        end,function() M:RefreshProgress(false) end)
        self.historyJob=job
        if not job then self.building=false; self.status=why; return nil,why end
        return true
    end
    if type(saved)=="table" and saved.priceVersion==2 and saved.encoding=="fieldkeys-v1" then
        local ok,expanded=pcall(function() if saved.priceVersion==3 then return G.HistoryCodec:Unpacked(saved) else return G.HistoryCodec:Store(saved,true) end end)
        if not ok then self.status="Invalid encoded history preserved"; return nil,self.status end
        G.HistoryCodec.prior[expanded]=saved; saved=expanded; db.markets[scope]=expanded
    end
    if saved~=nil and (type(saved)~="table" or saved.priceVersion~=1 or type(saved.series)~="table") then
        self.status="Unknown market-history format preserved"; return nil,self.status
    end
    if not saved then saved={priceVersion=1,series={}}; db.markets[scope]=saved end
    if self.scope~=scope and G.MarketUI then G.MarketUI.selected=nil; G.MarketUI.memoryKey=nil; G.MarketUI.filtered={}; G.MarketUI.page=1 end
    G.HistoryCodec:Invalidate(saved)
    self.retire=retire==true; self.onDone=onDone; self.pendingFull=nil; self.pointHeap={}; self.entryHeap={}; self.pointCount=0; self.evicted=0; self.retiredRecords={}; self.sessionIDs={}; self.repeatRetirement=false
    self.cutoff=G.Compat:Epoch(); if G:IsFinite(self.cutoff) then self.cutoff=self.cutoff-self.retentionDays*86400 else self.cutoff=nil end
    self.store=saved; self.scope=scope; self.index={}; self.byKey={}; self.seriesCount=0; self.validateEntries={}; self.validateIndex=1
    for key,entry in pairs(saved.series) do
        self.seriesCount=self.seriesCount+1
        if self.seriesCount>self.maxCohorts or type(key)~="string" or type(entry)~="table" or entry.version~=1 or type(entry.days)~="table"
            or type(entry.itemKey)~="string" or type(entry.name)~="string" or not G.Auction:Integer(entry.itemID) or entry.itemID<1 or not G.Auction:Integer(entry.quantity,100000) or entry.quantity<1 then
            self.status="Unknown or oversized market history preserved"; return nil,self.status
        end
        self.byKey[key]=entry
        table.insert(self.validateEntries,entry)
    end
    self.sessions={}
    local seen=0
    for _,record in pairs(db.scanSessions) do
        seen=seen+1
        if seen>20 or not G.ScanStore:ValidRecord(record) then self.status="Unsupported scan records preserved"; return nil,self.status end
        if record.market==scope and not record.archived then
            if record.state=="Paused" then self.status="Resume or cancel the paused scan before preparing prices"; return nil,self.status end
            table.insert(self.retiredRecords,record); self.sessionIDs[record.id]=true
            if record.mode~="probe" then table.insert(self.sessions,record) end
        end
    end
    table.sort(self.sessions,function(a,b) return (tonumber(string.sub(a.id,6)) or 0)<(tonumber(string.sub(b.id,6)) or 0) end)
    self.sessionIndex=1; self.record=nil; self.sort=nil; self.analysis=nil; self.finishing=false; self.processed=0; self.skipped=0; self.limits=nil
    self.generation=self.generation+1; self.building=true; self.status="Preparing observed prices..."
    self:Schedule()
    return true
end

function M:Schedule()
    if self.task or not self.building then return end
    local generation=self.generation
    self.task=G.Work:After(0,function()
        M.task=nil
        if generation~=M.generation or not M.building then return end
        local ok,reason=pcall(M.Step,M)
        if not ok then M:Stopped("Price preparation stopped; existing observations preserved"); G:ReportError("market history",reason) end
        if M.building and not M.savingHistory then M:Schedule() end
        if G.MarketUI then G.MarketUI:Refresh(not M.building) end
    end)
    if not self.task then self:Stopped("Work queue full; try Refresh prices") end
end

function M:PublishIndex()
    if self.indexReady then return end
        self.index={}
        for _,entry in pairs(self.byKey) do table.insert(self.index,entry) end
        table.sort(self.index,function(a,b) if a.name==b.name then return a.itemKey..":"..a.quantity<b.itemKey..":"..b.quantity end; return a.name<b.name end)
    self.indexReady=true
    local ui=G.MarketUI; local selected=ui and ui.selected
    if selected then ui.selected=self.byKey[selected.itemKey.."/stack:"..selected.quantity] end
end

function M:FinishHistory()
        self:PublishIndex()
        self.building=false; self.dirty=self.invalidatedWhileBuilding==true
        local retired=0
        if self.retire then retired=G.ScanStore:Retire(self.retiredRecords) or 0 end
        self.groups=nil; self.group=nil; self.pages=nil; self.sessions=nil
        self.status=tostring(table.getn(self.index)).." item/stack entries; "..self.processed.." observed rows checked"
        if self.skipped>0 then self.status=self.status.."; "..self.skipped.." unresolved identities/quantities" end
        if self.limits then self.status=self.status.."; "..self.limits end
        if self.evicted>0 then self.status=self.status.."; "..self.evicted.." expired/old summaries retired" end
        if retired>0 then self.status=self.status.."; "..retired.." raw rows summarized and cleared" end
        self.group=nil; self.decodedPage=nil
        self.pointHeap=nil; self.entryHeap=nil; self.retiredRecords=nil
        if G.Tooltips and G.Tooltips.Reindex then G.Tooltips:Reindex() end
        local callback=self.onDone; self.onDone=nil
        if self.repeatRetirement then
            self.repeatRetirement=false
            local ok,why=self:Begin(true,callback)
            if not ok and callback then callback(false,why) end
        else G.Sounds:MarketReady(self.scope); if callback then callback(true) end end
        self:RefreshProgress(true)
end

function M:NextSession()
    self.record=self.sessions[self.sessionIndex]; self.sessionIndex=self.sessionIndex+1
    if not self.record then
        if self.pendingFull then self.store.currentFull=self.pendingFull.id; self.store.currentFullAt=self.pendingFull.at; self.store.currentItems=self.pendingFull.keys end
        -- All prices are validated before publication. Raw rows stay retained
        -- until the immutable save snapshot finishes successfully.
        self:PublishIndex()
        self.savingHistory=true; self.status="Preparing price history for saving..."
        local job,why=G.HistoryCodec:PackedAsync(self.store,function(packed,reason)
            M.historyJob=nil; M.savingHistory=nil
            if not packed then M:Stopped("History save preparation stopped; raw observations retained: "..tostring(reason)); return end
            M:FinishHistory()
        end,table.getn(self.index),function() M:RefreshProgress(false) end)
        self.historyJob=job
        if not job then self.savingHistory=nil; self:Stopped(why) end
        return
    end
    if self.record.mode=="full" and self.record.state=="Complete" then self.pendingFull={id=self.record.id,at=self.record.lastObservedAt,keys={}} end
    self.pages={}; self.groups={}; self.groupKeys={}; self.pageIndex=1; self.rowIndex=1
    local pages=G.Storage.db.observations[self.record.id]
    if type(pages)~="table" then error("Missing observation pages") end
    local count=0
    for _,page in pairs(pages) do
        count=count+1
        if count>40000 then error("Observation page limit exceeded") end
        if type(page)~="table" or type(page.rows)~="table" or (page.format~=nil and page.format~=2) then error("Invalid observation page preserved") end
        if page.segment==self.record.segment then
            table.insert(self.pages,page)
        end
    end
    table.sort(self.pages,function(a,b) if a.query==b.query then return a.page<b.page end; return a.query<b.query end)
end

function M:Add(row,page,day)
    self.processed=self.processed+1
    if self.processed>100000 then error("Observation row limit exceeded") end
    if type(row)~="table" or type(row.itemKey)~="string" or not G.Auction:Integer(row.itemID) or row.itemID<1
        or not G.Auction:Integer(row.quantity,100000) or row.quantity<1 or type(row.name)~="string" or row.name=="" then self.skipped=self.skipped+1; return end
    local cohort=row.itemKey.."/stack:"..row.quantity
    day=day or "undated"
    local key=cohort.."/day:"..day.."/query:"..page.query
    local group=self.groups[key]
    if not group then
        group={cohort=cohort,day=day,itemKey=row.itemKey,itemID=row.itemID,name=row.name,rawLink=row.rawLink,quantity=row.quantity,
            rows={},observations=0,bidOnly=0,unknownSellers=0,sellers={},maxSeller=0,own=0,at=page.observedAt,query=page.query,
            partial=self.record.state~="Complete" or self.record.mode~="full" or self.record.overlapUncertain or self.record.incompletePages>0 or false}
        self.groups[key]=group; table.insert(self.groupKeys,key)
    end
    group.observations=group.observations+1
    if G:IsFinite(page.observedAt) and (not group.at or page.observedAt>group.at) then group.at=page.observedAt end
    if page.countMismatch then group.partial=true end
    if row.owner==nil or row.owner=="" or (row.missing and row.missing.owner) then group.unknownSellers=group.unknownSellers+1
    else group.sellers[row.owner]=(group.sellers[row.owner] or 0)+1; group.maxSeller=math.max(group.maxSeller,group.sellers[row.owner]) end
    if G.Auction:Integer(row.buyout) and row.buyout>0 then table.insert(group.rows,row)
    elseif row.buyout==0 then group.bidOnly=group.bidOnly+1 end
end

-- Bottom-up merge sort, at most 1,000 copied rows per callback.
function M:SortStep()
    local state=self.sort
    local n=table.getn(state.rows)
    for operation=1,math.min(1000,2000-self.workUnits) do
        self.workUnits=self.workUnits+1
        if state.width>=n then self.analysis={rows=state.rows,index=1,competitors={}}; self.sort=nil; return end
        if not state.left then
            if state.start>n then state.rows=state.output; state.output={}; state.width=state.width*2; state.start=1
            else state.left=state.start; state.middle=math.min(n,state.start+state.width-1); state.right=state.middle+1; state.last=math.min(n,state.start+2*state.width-1) end
        elseif state.left>state.middle and state.right>state.last then
            state.start=state.start+2*state.width; state.left=nil
        else
            local useLeft=state.right>state.last or (state.left<=state.middle and state.rows[state.left].buyout/state.rows[state.left].quantity<=state.rows[state.right].buyout/state.rows[state.right].quantity)
            if useLeft then table.insert(state.output,state.rows[state.left]); state.left=state.left+1
            else table.insert(state.output,state.rows[state.right]); state.right=state.right+1 end
        end
    end
end

function M:AnalyzeStep()
    local state=self.analysis
    local identity=G.Storage.identity
    for operation=1,math.min(1000,2000-self.workUnits) do
        self.workUnits=self.workUnits+1
        local row=state.rows[state.index]
        if not row then self:FinishGroup(state.rows,state.competitors); self.analysis=nil; return end
        if identity and row.owner==identity.name then self.group.own=self.group.own+1 else table.insert(state.competitors,row) end
        state.index=state.index+1
    end
end

function M:FinishGroup(rows,competitors)
    local group=self.group
    if self.cutoff and G:IsFinite(group.at) and group.at<=self.cutoff then self.evicted=self.evicted+1; return end
    local sample=G.Pricing:Summary(rows)
    local competing=G.Pricing:Summary(competitors)
    local entry=self.byKey[group.cohort]
    if not entry then
        if self.seriesCount>=self.maxCohorts then
            self.limits="Market index retains at most "..self.maxCohorts.." newest cohorts"
            if not self:EvictEntry(group.at) then self.limits="Older cohorts outside the retained history budget"; return end
        end
        entry={version=1,itemKey=group.itemKey,itemID=group.itemID,name=group.name,rawLink=group.rawLink,quantity=group.quantity,days={}}
        self.byKey[group.cohort]=entry; self.store.series[group.cohort]=entry; self.seriesCount=self.seriesCount+1
    end
    local point={at=group.at,source=self.record.id,segment=self.record.segment,query=group.query,mode=self.record.mode,scope="observed cohort; unique supply unknown",
        count=sample.count,observations=group.observations,bidOnly=group.bidOnly,low=sample.low,high=sample.high,median=sample.median,
        robust=competing.robust,sample=competing,unknownSellers=group.unknownSellers,ownExcluded=group.own,
        concentrated=group.maxSeller>group.observations/2,partial=group.partial,algorithm=G.Pricing.version}
    local function newer(old)
        if not old then return true end
        if not G:IsFinite(point.at) then return false end
        return not G:IsFinite(old.at) or point.at>=old.at
    end
    if newer(entry.latest) then entry.latest=point; entry.name=group.name; entry.rawLink=group.rawLink end
    if self.pendingFull and self.pendingFull.id==self.record.id then self.pendingFull.keys[group.cohort]=true end
    self:HeapPush(self.entryHeap,{at=entry.latest and entry.latest.at or 0,key=group.cohort,entry=entry,point=entry.latest})
    if group.day~="undated" then
        local old=entry.days[group.day]
        local count=0; for _ in pairs(entry.days) do count=count+1 end
        if (not self.cutoff or (G:IsFinite(point.at) and point.at>=self.cutoff)) and newer(old) then
            if not old and count>=self.retentionDays then
                local oldest
                for day in pairs(entry.days) do if not oldest or day<oldest then oldest=day end end
                if oldest then entry.days[oldest]=nil; self.pointCount=self.pointCount-1; self.evicted=self.evicted+1 end
            end
            if not old then self.pointCount=self.pointCount+1 end
            entry.days[group.day]=point
            self:HeapPush(self.pointHeap,{at=point.at or 0,key=group.day,entry=entry,point=point})
            self:BoundPoints()
        end
    end
end

function M:Advance()
    if self:Scope()~=self.scope or G.Storage.readOnly then self:Stopped("Market scope/storage changed; reopen Market"); return end
    if G.Scan:Active() and not G.Scan.preparing then self.dirty=true; self:Stopped("Price preparation paused while scanning"); return end
    if self.validateEntries then
        for operation=1,10 do
            local entry=self.validateEntries[self.validateIndex]
            if not entry then self.validateEntries=nil; return end
            self.validateIndex=self.validateIndex+1
            local count=0
            local valid=entry.latest==nil or self:ValidPoint(entry.latest)
            for day,point in pairs(entry.days) do
                count=count+1
                if count>31 or type(day)~="string" or not string.find(day,"^%d%d%d%d%-%d%d%-%d%d$") or not self:ValidPoint(point) then valid=false; break end
            end
            if not valid then self:Stopped("Invalid market-history sample preserved; preparation stopped"); return end
            local cohort=entry.itemKey.."/stack:"..entry.quantity
            local latestAt=entry.latest and entry.latest.at
            if self.cutoff and G:IsFinite(latestAt) and latestAt<=self.cutoff then
                self.store.series[cohort]=nil; self.byKey[cohort]=nil; self.seriesCount=self.seriesCount-1; self.evicted=self.evicted+1
            else
                for day,point in pairs(entry.days) do
                    if self.cutoff and G:IsFinite(point.at) and point.at<=self.cutoff then entry.days[day]=nil; self.evicted=self.evicted+1
                    else
                        self.pointCount=self.pointCount+1
                        self:HeapPush(self.pointHeap,{at=point.at or 0,key=day,entry=entry,point=point})
                    end
                end
                self:HeapPush(self.entryHeap,{at=latestAt or 0,key=cohort,entry=entry,point=entry.latest})
                self:BoundPoints()
            end
        end
        return
    end
    if self.sort then self:SortStep(); return end
    if self.analysis then self:AnalyzeStep(); return end
    if self.finishing then
        local key=self.groupKeys[self.groupIndex]
        if not key then self.finishing=false; self.record=nil; return end
        self.groupIndex=self.groupIndex+1; self.group=self.groups[key]
        self.sort={rows=self.group.rows,width=1,start=1,output={}}
        return
    end
    if not self.record then self:NextSession(); return end
    for operation=1,math.min(200,2000-self.workUnits) do
        self.workUnits=self.workUnits+1
        local page=self.pages[self.pageIndex]
        if not page then self.finishing=true; self.groupIndex=1; return end
        if self.rowIndex==1 then self.pageDay=self:Day(page.observedAt) or "undated"; self.decodedPage=G.ScanStore:Page(page) end
        page=self.decodedPage
        local row=page.rows[self.rowIndex]
        if not row then self.pageIndex=self.pageIndex+1; self.rowIndex=1
        else self:Add(row,page,self.pageDay); self.rowIndex=self.rowIndex+1 end
    end
    self.status="Preparing observed prices: "..self.processed.." rows checked"
end

function M:Step()
    self.workUnits=0
    local started=G.Auction:Now()
    -- Batch small cohorts so thousands of one-row items do not cost three
    -- whole frames each. Large rows/sorts still yield under a work/time budget.
    for transition=1,64 do
        self:Advance()
        if not self.building or self.savingHistory or self.workUnits>=2000 then return end
        local now=G.Auction:Now()
        if started and now and now-started>=0.002 then return end
    end
end

function M:List(query,sortKey,descending,includeHistory)
    query=string.lower(query or "")
    local list={}
    for _,entry in ipairs(self.index) do
        if (includeHistory or not self.store or not self.store.currentFull or (type(self.store.currentItems)=="table" and self.store.currentItems[entry.itemKey.."/stack:"..entry.quantity])
            or (entry.latest and G:IsFinite(entry.latest.at) and G:IsFinite(self.store.currentFullAt) and entry.latest.at>self.store.currentFullAt))
            and (query=="" or string.find(string.lower(entry.name),query,1,true) or tostring(entry.itemID)==query) then table.insert(list,entry) end
    end
    table.sort(list,function(a,b)
        local av,bv
        if sortKey=="quantity" then av=a.quantity; bv=b.quantity
        elseif sortKey=="price" then
            av=type(a.latest)=="table" and G.Pricing:Value(a.latest.low); bv=type(b.latest)=="table" and G.Pricing:Value(b.latest.low)
            if av==nil and bv~=nil then return false elseif bv==nil and av~=nil then return true end
            av=av or 0; bv=bv or 0
        else av=string.lower(a.name); bv=string.lower(b.name) end
        if av==bv then return a.itemKey..":"..a.quantity<b.itemKey..":"..b.quantity end
        if descending then return av>bv end
        return av<bv
    end)
    return list
end

function M:Stopped(reason)
    if self.historyJob then self.historyJob.cancelled=true; G.Work:Cancel(self.historyJob.task); self.historyJob=nil end
    self.savingHistory=nil
    self.building=false; self.status=reason
    self.groups=nil; self.group=nil; self.pages=nil; self.decodedPage=nil; self.sort=nil; self.analysis=nil
    self.pointHeap=nil; self.entryHeap=nil; self.retiredRecords=nil
    local callback=self.onDone; self.onDone=nil; if callback then callback(false,reason) end
    self:RefreshProgress(true)
end
-- Oldest-first heaps keep global retention work logarithmic per observation.
function M:HeapPush(heap,node)
    local i=table.getn(heap)+1
    while i>1 do
        local parent=math.floor(i/2)
        if heap[parent].at<=node.at then break end
        heap[i]=heap[parent]; i=parent
    end
    heap[i]=node
end
function M:HeapPop(heap)
    local n=table.getn(heap); if n==0 then return nil end
    local result=heap[1]; local last=heap[n]; heap[n]=nil; n=n-1
    if n==0 then return result end
    local i=1
    while i*2<=n do
        local child=i*2
        if child<n and heap[child+1].at<heap[child].at then child=child+1 end
        if last.at<=heap[child].at then break end
        heap[i]=heap[child]; i=child
    end
    heap[i]=last; return result
end
function M:BoundPoints()
    while self.pointCount>self.maxPoints do
        local node=self:HeapPop(self.pointHeap); if not node then break end
        if node.entry.days[node.key]==node.point then
            node.entry.days[node.key]=nil; self.pointCount=self.pointCount-1; self.evicted=self.evicted+1
        end
    end
end
function M:EvictEntry(incomingAt)
    while true do
        local node=self:HeapPop(self.entryHeap); if not node then return nil end
        if self.byKey[node.key]==node.entry and node.entry.latest==node.point then
            if G:IsFinite(incomingAt) and node.at>incomingAt then self:HeapPush(self.entryHeap,node); return nil end
            for day in pairs(node.entry.days) do node.entry.days[day]=nil; self.pointCount=self.pointCount-1 end
            if self.pendingFull then self.pendingFull.keys[node.key]=nil end
            self.byKey[node.key]=nil; self.store.series[node.key]=nil; self.seriesCount=self.seriesCount-1; self.evicted=self.evicted+1
            return true
        end
    end
end
