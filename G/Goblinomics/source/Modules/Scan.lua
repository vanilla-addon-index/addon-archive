local G = Goblinomics
local S = { opened=false, generation=0, state="Idle", profileObserved=false,
    policy={response=30, readiness=5, hydrate=0.2, emptyWait=0.15, sliceSeconds=0.002,
        drain=2, throttle=120, attempts=3, rowsPerTick=50, readDelay=0, maxPages=2000} }
G.Scan = S

local function trim(value) return (string.gsub(string.gsub(value or "", "^%s+", ""), "%s+$", "")) end

function S:Plan(mode, argument)
    argument = trim(argument)
    if string.len(argument) > 4096 then return nil, "Query input is too long" end
    if mode == "full" then return {{name=""}} end
    if mode == "item" or mode == "probe" then
        if argument == "" or string.len(argument) > 128 then return nil, "Enter an item name (1-128 characters)" end
        return {{name=argument}}
    end
    if mode == "shopping" then
        local plan = {}
        for name in string.gfind(argument, "([^;]+)") do
            name = trim(name)
            if name ~= "" then
                if table.getn(plan) >= 50 or string.len(name) > 128 then return nil, "Shopping limit: 50 names, 128 characters each" end
                table.insert(plan, {name=name})
            end
        end
        if table.getn(plan) == 0 then return nil, "Separate shopping item names with semicolons" end
        return plan
    end
    if mode == "category" then
        local _, _, class, subclass, invType = string.find(argument, "^(%d+)%s*(%d*)%s*(%d*)$")
        class, subclass, invType = tonumber(class), tonumber(subclass), tonumber(invType)
        if not class or class < 1 or class > 16 or (subclass and (subclass < 1 or subclass > 32)) or (invType and (invType < 1 or invType > 32)) then
            return nil, "Category: classID [subclassID [inventoryTypeID]], using the client's numeric filter indices"
        end
        return {{name="", class=class, subclass=subclass, invType=invType}}
    end
    return nil, "Scan mode: probe, full, item, category or shopping"
end

function S:Active()
    return self.preparing==true or self.state == "Queued" or self.state == "WaitingForThrottle" or self.state == "AwaitingResults"
        or self.state == "ValidatingPage" or self.state == "CommittingPage" or self.state == "Backoff" or self.state == "Revalidating"
end

function S:Notify(force)
    if G.MarketUI and not self.marketUiFailed then
        local ok,reason=pcall(G.MarketUI.Refresh,G.MarketUI,force)
        if not ok then self.marketUiFailed=true; G:ReportError("market scan display",reason) end
    end
    if G.ScanUI and not self.uiFailed then
        local ok, reason=pcall(G.ScanUI.Refresh,G.ScanUI,force)
        if not ok then self.uiFailed=true; G:ReportError("scan display",reason) end
    end
end

function S:SetState(state, reason)
    if self.state == state and (not self.record or self.record.reason == reason) then return end
    self.state = state
    if G.Status and (state=="Paused" or state=="Backoff" or state=="Complete" or state=="FailedPartial" or state=="CanceledPartial" or state=="Queued") then G.Status:Record("Scan",state..(reason and (": "..reason) or "")) end
    if self.record then self.record.state=state; self.record.reason=reason end
    G.Diagnostics:Record("scan", state .. (reason and (": " .. reason) or ""))
    self:Notify(not self:Active())
end

function S:RunStep()
    -- Both a response event and deferred work may wake us in one frame.
    -- Keep one bounded slice per frame and never recurse through Send/getters.
    if self.stepping or self.stepFrame==G.Work.elapsed then return end
    self.stepFrame=G.Work.elapsed; self.stepping=true
    local ok,message=pcall(self.Step,self)
    self.stepping=false
    if not ok then G:ReportError("scan",message); self:Finish("FailedPartial","Scan processing error; committed pages preserved") end
end

function S:Schedule()
    if self.task or not self:Active() then return end
    local generation = self.generation
    local delay=0.1
    if self.state == "Queued" or self.state == "Revalidating" or (self.state == "WaitingForThrottle" and not self.throttleBlocked) then delay=0 end
    if self.pending and self.pending.event and not self.pending.waitingGate and not self.pending.waitingEmpty then
        -- After(0) means next frame, not recursion: Work snapshots its ready list.
        delay=self.policy.readDelay
    end
    self.task = G.Work:After(delay, function()
        S.task = nil
        if generation ~= S.generation then return end
        S:RunStep()
        if S:Active() then S:Schedule() end
    end)
    if not self.task then self:Finish("FailedPartial", "Deferred work queue is full") end
end

function S:Finish(state, reason)
    if G.Market then G.Market:Invalidate() end
    local now = G.Auction:Now() or self.lastNow or 0
    if self.pending then self.cooldownUntil=now + self.policy.response end
    G.Auction.notBefore=self.cooldownUntil
    G.Auction:Release("scan")
    self.pending=nil; self.read=nil; self.pauseRequested=false
    self.generation=self.generation+1
    G.Work:Cancel(self.task); self.task=nil
    if self.record then
        self.record.endedAt=G.Compat:Epoch()
        self.record.eligibleForFullAggregate=false
        self.record.coverage=state == "Complete" and (self.record.incompletePages>0 and "traversed with incomplete data/gaps; no complete-market claim" or "traversed over time; attribution uncertain") or "partial"
    end
    self:SetState(state, reason)
    if state=="Complete" then G.Sounds:ExpectFull(self.record) end
    G.ScanStore:Maintain()
end

function S:Start(mode, argument)
    if not G.initialized then return nil, "Waiting for saved variables" end
    if self:Active() or self.preparing or self.state == "Paused" then return nil, "A scan already owns the broker; cancel or resume it" end
    if not self.opened then return nil, "Open the Auction House (close and reopen it if already open)" end
    if G.Auction.lease then return nil,"Auction buffers are leased by another operation" end
    local available, reason=G.Auction:Available()
    if not available then return nil, reason end
    local now=G.Auction:Now()
    if not now then return nil, "Monotonic clock unavailable" end
    if self.cooldownUntil and now < self.cooldownUntil then return nil, "Draining an earlier request; wait before starting another scan" end
    local plan, errorMessage=self:Plan(mode, argument)
    if not plan then return nil, errorMessage end
    if mode~="probe" and G.ScanStore:HasRaw(G.Market:Scope()) then
        self.prepareGeneration=(self.prepareGeneration or 0)+1
        local token=self.prepareGeneration
        local started,prepareReason=G.Market:Begin(true,function(ok,why)
            if not S.preparing or S.prepareGeneration~=token then return end
            S.preparing=false; S.state="Idle"
            if not ok then S.state="FailedPartial"; S.prepareError=why; S:Notify(true); return end
            local accepted,startReason=S:Start(mode,argument)
            if not accepted then S.state="FailedPartial"; S.prepareError=startReason; S:Notify(true) end
        end)
        if not started then return nil,prepareReason end
        self.preparing=true; self.prepareError=nil; self.state="Preparing"; self:Notify(true)
        return true
    end
    local leased, leaseReason=G.Auction:Acquire("scan")
    if not leased then return nil, leaseReason end
    local record, storageReason=G.ScanStore:Create(plan, mode, self.policy)
    if not record then G.Auction:Release("scan"); return nil, storageReason end
    self.record=record; self.attempt=0; self.pending=nil; self.read=nil; self.pauseRequested=false
    record.capturePolicy="event-snapshot-v2"; record.build=G.version
    self.lastCommitTime=nil; self.emptyPages=0
    self.throttleBlocked=false
    if mode == "shopping" and table.getn(plan) > 1 then record.overlapUncertain=true end
    self.generation=self.generation+1; self.lastNow=now; self.waitStarted=now; self.cycleStarted=now; self.queryTotals={}; self.previousPage=nil
    self:SetState("Queued")
    self:Schedule()
    return true
end

function S:Pause()
    if self.preparing then return nil,"Preparing old prices; Cancel stops the queued scan" end
    if not self:Active() then return nil, "No active scan" end
    self.pauseRequested=true
    if not self.pending then
        self.generation=self.generation+1; G.Work:Cancel(self.task); self.task=nil
        self:SetState("Paused", "Resume revalidates by restarting the plan; earlier segments stay historical")
    end
    return true
end

function S:Cancel(reason)
    if self.preparing then self.prepareGeneration=(self.prepareGeneration or 0)+1; self.preparing=false; self.state="CanceledPartial"; self:Notify(true); return true end
    if not self:Active() and self.state ~= "Paused" then return nil, "No active or paused scan" end
    self:Finish("CanceledPartial", reason or "Canceled by user; committed pages retained")
    return true
end

function S:Resume(id)
    if not self.opened then return nil, "Open the Auction House first" end
    if self:Active() or self.preparing then return nil, "A scan already owns the broker" end
    local capacity, reason=G.ScanStore:Capacity()
    if not capacity then return nil, reason end
    local record=id and G.Storage.db.scanSessions[id] or self.record
    if record and record.archived then return nil,"This scan has been summarized; start a new scan" end
    if not record or (record.state ~= "Paused" and record.state ~= "InterruptedPartial" and record.state ~= "CanceledPartial" and record.state ~= "FailedPartial") then return nil, "Choose a partial scan ID shown in the scan report" end
    local identity=G.Storage.identity
    if not identity or record.character ~= identity.key then return nil, "Resume on the original character/realm/faction" end
    if type(record.plan) ~= "table" or table.getn(record.plan) == 0 or table.getn(record.plan) > 50 or not G.Auction:Integer(record.segment, 10000) then return nil, "Invalid resume plan preserved" end
    if type(G.Storage.db.observations[record.id]) ~= "table" then return nil, "Invalid observation store preserved" end
    -- Rebuild and compare supported plan shapes; never execute serialized callbacks.
    for _, query in ipairs(record.plan) do
        if type(query) ~= "table" or type(query.name) ~= "string" or string.len(query.name)>128 then return nil, "Invalid resume query preserved" end
        for _, field in ipairs({"class", "subclass", "invType", "minLevel", "maxLevel", "quality"}) do
            if query[field] ~= nil and not G.Auction:Integer(query[field], 1000) then return nil, "Invalid resume filter preserved" end
        end
    end
    local available, errorMessage=G.Auction:Available()
    if not available then return nil, errorMessage end
    local now=G.Auction:Now()
    if not now or (self.cooldownUntil and now < self.cooldownUntil) then return nil, "Waiting for clock/request drain" end
    local leased, leaseReason=G.Auction:Acquire("scan")
    if not leased then return nil, leaseReason end
    self.record=record; self.generation=self.generation+1; self.pauseRequested=false
    self.lastCommitTime=nil; self.emptyPages=0
    self.throttleBlocked=false
    record.segment=record.segment+1; record.query=1; record.page=0; record.passRows=0; record.passPages=0
    record.overlapUncertain=true; record.eligibleForFullAggregate=false; record.coverage="partial"
    record.capturePolicy="event-snapshot-v2"; record.resumedWithBuild=G.version
    record.segmentPolicy=G.Schema:CopyShallow(self.policy)
    record.endedAt=nil
    self.attempt=0; self.pending=nil; self.read=nil; self.queryTotals={}; self.previousPage=nil
    self.waitStarted=now; self.lastNow=now; self.cycleStarted=now
    self:SetState("Revalidating", "Restarting from page zero; prior segment is not independent evidence")
    self:Schedule()
    return true
end

function S:Retry(reason)
    local now=G.Auction:Now() or self.lastNow
    self.record.lastRetry={reason=string.sub(tostring(reason),1,240),query=self.record.query,page=self.record.page,
        attempt=self.attempt,elapsed=self.record.elapsed}
    self.record.rejected=self.record.rejected+1
    self.record.attributionUncertain=true
    local settleAt=self.pending and (self.pending.sent+self.policy.response) or now
    self.read=nil; self.pending=nil
    self.cooldownUntil=math.max(now+self.policy.drain,settleAt+self.policy.drain)
    G.Auction.notBefore=self.cooldownUntil
    if self.pauseRequested then self:SetState("Paused", reason); return end
    if self.attempt >= self.policy.attempts then self:Finish("FailedPartial", reason .. "; retry budget exhausted"); return end
    self.record.retries=self.record.retries+1
    self.backoffUntil=math.max(now+self.policy.drain*self.attempt,self.cooldownUntil)
    self:SetState("Backoff", reason)
end

function S:OnUpdate()
    if not self:Active() then return end
    self.record.events=self.record.events+1
    if self.pending and (self.state == "AwaitingResults" or self.state == "ValidatingPage") then
        local first=not self.pending.event
        if first then
            local now=G.Auction:Now()
            if now then
                local lag=math.max(0,now-self.pending.sent)
                local timing=self.record.firstEvent or {count=0,sum=0,max=0}
                timing.count=timing.count+1; timing.sum=timing.sum+lag; timing.max=math.max(timing.max,lag)
                self.record.firstEvent=timing
            end
        end
        self.pending.event=true
        self.pending.revision=(self.pending.revision or 0)+1
        -- An update during a sliced read invalidates that candidate, not the request.
        if self.read then self.record.readRestarts=(self.record.readRestarts or 0)+1 end
        self.read=nil
        -- Wake once on first notification; duplicate bursts cannot fill the queue.
        if first or self.pending.waitingGate or self.pending.waitingEmpty then
            self.pending.waitingGate=false; self.pending.waitingEmpty=false
            G.Work:Cancel(self.task); self.task=nil
            -- A real asynchronous reply can be captured now. Synchronous
            -- notifications during Send must wait for its permission fence.
            if self.policy.readDelay==0 then self:RunStep() end
            self:Schedule()
        end
    else
        self.record.rejected=self.record.rejected+1
        self.record.attributionUncertain=true
    end
end

-- A single bounded capture, followed only by targeted missing-field reads.
function S:Read(now)
    local request=self.pending
    if not request or not request.event then return end
    if request.gateClosed and not request.gateReady then
        local ready, reason=G.Auction:Permitted()
        if ready == nil then self:Finish("FailedPartial",reason); return end
        if not ready then request.waitingGate=true; return end
        request.gateReady=true; request.waitingGate=false
    end
    local counts, reason=G.Auction:Counts()
    if self.pending ~= request or not self.opened then return end
    if not counts then self:Retry(reason); return end
    local expected=math.min(G.Auction.pageSize,math.max(0,counts.total-self.record.page*G.Auction.pageSize))
    if counts.batch==0 and expected>0 then
        request.emptySince=request.emptySince or now
        if now-request.emptySince < self.policy.emptyWait then request.waitingEmpty=true; return end
    end
    request.waitingEmpty=false
    request.readyAt=request.readyAt or now
    if not self.read then
        self.read={counts=counts,rows={},index=1,stage="capture",revision=request.revision,started=now}
        self:SetState("ValidatingPage")
    end
    local read=self.read
    if not read or self.pending ~= request or not self.opened then return end
    if counts.batch ~= read.counts.batch or counts.total ~= read.counts.total or read.revision ~= request.revision then
        self.read=nil; self.record.readRestarts=(self.record.readRestarts or 0)+1; return
    end
    local started=G.Auction:Now() or now
    local query=self.record.plan[self.record.query]
    for i=1,self.policy.rowsPerTick do
        local index=read.index
        if read.stage=="hydrate" then index=read.missing[read.index] end
        if not index or (read.stage=="capture" and index>counts.batch) then break end
        local row, rowReason=G.Auction:Row(index,query)
        if self.read ~= read or self.pending ~= request or not self.opened then return end
        if not row then self:Retry(rowReason); return end
        if row.nativePlaceholder then self.record.nativePlaceholderReads=(self.record.nativePlaceholderReads or 0)+1 end
        if read.stage=="hydrate" and not G.Auction:Refines(read.rows[index],row) then
            self.read=nil; self.record.readRestarts=(self.record.readRestarts or 0)+1
            self.record.attributionUncertain=true; return
        end
        read.rows[index]=row
        read.index=read.index+1
        if (G.Auction:Now() or now)-started >= self.policy.sliceSeconds then break end
    end
    self.record.processingSeconds=self.record.processingSeconds+math.max(0,(G.Auction:Now() or now)-started)
    local length=read.stage=="capture" and counts.batch or table.getn(read.missing)
    if read.index<=length then return end
    if read.stage=="capture" then self.record.readPasses=(self.record.readPasses or 0)+1
    else request.hydrated=true; self.record.hydrationPasses=(self.record.hydrationPasses or 0)+1 end
    local after, countReason=G.Auction:Counts()
    if self.read ~= read or self.pending ~= request or not self.opened then return end
    if not after then self:Retry(countReason); return end
    if after.batch~=counts.batch or after.total~=counts.total then self.read=nil; self.record.readRestarts=(self.record.readRestarts or 0)+1; return end
    local missing, incomplete, core={},false,false
    for index,row in ipairs(read.rows) do
        if row.incomplete then
            incomplete=true
            if row.missingCore then core=true end
            if not request.hydrated or row.missingCore or self.record.mode=="probe" then table.insert(missing,index) end
        end
    end
    local elapsed=now-request.readyAt
    if incomplete and ((self.record.mode=="probe" and elapsed<self.policy.readiness)
        or (self.record.mode~="probe" and (not request.hydrated or (core and elapsed<self.policy.hydrate)))) then
        read.stage="hydrate"; read.missing=missing; read.index=1; return
    end
    if self.record.mode=="probe" and (counts.batch==0 or incomplete or counts.batch~=expected) then
        self:Retry("Probe needs complete rows and consistent counts; choose an item currently for sale"); return
    end
    self:Accept(read,counts,expected,now,incomplete)
end

function S:Accept(read,counts,expected,now,incomplete)
    local request=self.pending
    if not request or self.read~=read or read.revision~=request.revision then return end
    local signatures={}
    for _,row in ipairs(read.rows) do table.insert(signatures,G.Auction:Signature(row)) end
    local rowSignature=table.concat(signatures,";")
    local mismatch=counts.batch~=expected
    local overlap=self.record.page>0 and counts.batch==50 and rowSignature==self.previousPage
    local page={rows=read.rows,total=counts.total,expectedBatch=expected,countMismatch=mismatch,
        signature=counts.total..":"..counts.batch..":"..rowSignature,
        validationVersion=2,captureVerified=true,incomplete=(incomplete or mismatch) and true or nil,
        overlapUncertain=overlap and true or nil,permissionCycle=request.gateClosed and request.gateReady or false,
        segment=self.record.segment,query=self.record.query,page=self.record.page,observedAt=G.Compat:Epoch(),
        responseSeconds=now-request.sent,attribution="event/count-guarded snapshot; no server token"}
    local generation=self.generation
    self:SetState("CommittingPage")
    if generation~=self.generation or not self.opened or self.pending~=request or self.read~=read then return end
    local ok,reason=G.ScanStore:Commit(self.record,page)
    if not ok then self:Finish("FailedPartial",reason); return end
    local oldTotal=self.queryTotals[self.record.query]
    if oldTotal~=nil and oldTotal~=counts.total then self.record.totalChanges=self.record.totalChanges+1 end
    self.queryTotals[self.record.query]=counts.total; self.record.reportedTotal=counts.total
    self.lastCommitTime=now
    local latency=self.record.latency
    latency.count=latency.count+1; latency.sum=latency.sum+page.responseSeconds; latency.squares=latency.squares+page.responseSeconds*page.responseSeconds
    local cycle=self.record.cycle
    local duration=now-self.cycleStarted
    cycle.count=cycle.count+1; cycle.sum=cycle.sum+duration; cycle.squares=cycle.squares+duration*duration
    self.cycleStarted=now
    local counter=page.permissionCycle and "permissionFencedPages" or "eventOnlyPages"
    self.record[counter]=(self.record[counter] or 0)+1
    self.pending=nil; self.read=nil; self.previousPage=rowSignature; self.attempt=0
    if counts.batch==0 and expected>0 then self.emptyPages=(self.emptyPages or 0)+1 else self.emptyPages=0 end
    if counts.batch>0 and not incomplete and not mismatch then self.profileObserved=true end
    if self.record.mode=="probe" then
        self.profileObserved=true
        self:Finish("Complete","Read-only probe passed; event-snapshot capture, attribution remains provisional")
        return
    end
    if self.emptyPages>=3 then self:Finish("FailedPartial","Repeated empty pages despite nonempty total; gap snapshots retained"); return end
    if (self.record.page+1)*G.Auction.pageSize>=counts.total then
        self.record.query=self.record.query+1; self.record.page=0; self.previousPage=nil
    else self.record.page=self.record.page+1 end
    if self.record.query>table.getn(self.record.plan) then
        self:Finish("Complete",self.record.incompletePages>0 and "Traversal finished with explicit missing fields/page gaps" or "Traversal finished; snapshot attribution remains uncertain")
    elseif self.pauseRequested then self:SetState("Paused","Committed current page; resume restarts for mutable paging")
    else self.waitStarted=now; self.throttleBlocked=false; self:SetState("WaitingForThrottle") end
end

function S:Submit(now,delta)
    self.record.throttleWait=self.record.throttleWait+delta
    if now-self.waitStarted>self.policy.throttle then self:Finish("FailedPartial","Throttle wait budget exhausted"); return end
    if self.cooldownUntil and now<self.cooldownUntil then return end
    local permitted,reason=G.Auction:Permitted()
    if permitted==nil then self:Finish("FailedPartial",reason); return end
    if not permitted then self.throttleBlocked=true; return end
    self.throttleBlocked=false
    if self.record.passPages>=self.policy.maxPages then self:Finish("FailedPartial","Page budget reached; observations retained"); return end
    self.attempt=self.attempt+1; self.record.requests=self.record.requests+1
    local request={sent=now,event=false,revision=0,generation=self.generation}
    self.pending=request
    self:SetState("AwaitingResults")
    if self.pending~=request or not self.opened or self.state~="AwaitingResults" then return end
    request.sent=G.Auction:Now() or now
    local ok,errorMessage=G.Auction:Send(self.record.plan[self.record.query],self.record.page)
    if not ok then self:Finish("FailedPartial",errorMessage); return end
    if self.pending~=request then return end
    local after,gateReason=G.Auction:Permitted()
    if after==nil then self:Finish("FailedPartial",gateReason); return end
    request.gateClosed=after==false
end

function S:Step()
    local now=G.Auction:Now()
    if not now or now < self.lastNow then self:Finish("FailedPartial", "Monotonic clock failed or moved backwards"); return end
    local delta=now-self.lastNow; self.lastNow=now
    self.record.elapsed=self.record.elapsed+delta
    if not self.opened then self:Finish("CanceledPartial", "Auction House closed"); return end
    self:Notify()
    if self.state == "Backoff" then
        if now < self.backoffUntil then return end
        self.waitStarted=now; self:SetState("WaitingForThrottle")
    end
    if self.state == "Queued" or self.state == "Revalidating" then self:SetState("WaitingForThrottle") end
    if self.state == "WaitingForThrottle" then self:Submit(now,delta); return end
    if self.pending then
        if now-self.pending.sent >= self.policy.response then self:Retry("Auction response timed out; attribution uncertain")
        else self:Read(now) end
        -- A committed snapshot releases its buffer before the next gated request.
        if self.state=="WaitingForThrottle" and not self.pauseRequested then self:Submit(G.Auction:Now() or now,0) end
    end
end

function S:Initialize()
    if self.initialized then return end
    self.initialized=true
    G.ScanStore:Interrupt()
    G.Events:Subscribe("AUCTION_HOUSE_SHOW",function() S.opened=true; S:Notify(true) end)
    G.Events:Subscribe("AUCTION_HOUSE_CLOSED",function()
        S.opened=false; S.profileObserved=false
        S:Cancel("Auction House closed; committed pages retained"); S:Notify(true)
    end)
    G.Events:Subscribe("AUCTION_ITEM_LIST_UPDATE",function() S:OnUpdate() end)
end

function S:Report()
    local lines={"Goblinomics " .. G.version .. " / Auction House scans", "AH: " .. (self.opened and "open" or "closed"),
        "Automatic page validation: " .. (self.profileObserved and "guarded rows observed this AH visit" or "runs during scanning; no manual Probe required"),
        "Profile: " .. G.Auction.id .. "; owner paging verification pending", "State: " .. self.state,
        "No server request token or verified auction ID; supply and attribution remain uncertain."}
    if self.prepareError then table.insert(lines,"Preparation error: "..self.prepareError) end
    local record=self.record
    if record then
        -- Keep the cause visible before the long counter/preview section.
        if record.reason then table.insert(lines,"Reason: "..record.reason) end
        if type(record.lastRetry)=="table" and type(record.lastRetry.reason)=="string" then
            table.insert(lines,"Last retry: "..string.sub(record.lastRetry.reason,1,240))
        end
        table.insert(lines,"Native uncached-item placeholder reads: "..tostring(record.nativePlaceholderReads or 0))
        table.insert(lines,"Session: " .. record.id .. " / " .. record.mode .. " / segment " .. record.segment)
        table.insert(lines,"Requests / events / rejected / retries: " .. record.requests .. " / " .. record.events .. " / " .. record.rejected .. " / " .. record.retries)
        table.insert(lines,"Committed pages / rows (all segments): " .. record.pages .. " / " .. record.rows)
        table.insert(lines,"Current segment pages / rows: " .. record.passPages .. " / " .. record.passRows)
        table.insert(lines,"Plan query / page: " .. record.query .. " / " .. record.page .. "; reported query total: " .. tostring(record.reportedTotal or "unknown"))
        table.insert(lines,string.format("Elapsed %.1fs; throttle/drain waiting %.1fs; row processing %.3fs",record.elapsed,record.throttleWait,record.processingSeconds))
        local latency=record.latency
        if latency.count > 0 then table.insert(lines,string.format("Mean accepted-page latency (event, permission and capture): %.2fs (%d pages)",latency.sum/latency.count,latency.count)) end
        if record.firstEvent and record.firstEvent.count > 0 then table.insert(lines,string.format("First list-event lag: mean %.3fs, max %.3fs (attribution uncertain)",record.firstEvent.sum/record.firstEvent.count,record.firstEvent.max)) end
        table.insert(lines,"Captures / hydration passes / interrupted reads: " .. tostring(record.readPasses or 0) .. " / " .. tostring(record.hydrationPasses or 0) .. " / " .. tostring(record.readRestarts or 0))
        table.insert(lines,"Permission-cycle / event-only pages: " .. tostring(record.permissionFencedPages or 0) .. " / " .. tostring(record.eventOnlyPages or 0) .. "; neither proves ownership")
        table.insert(lines,"Page count discrepancies: " .. tostring(record.countDiscrepancies or 0) .. "; missing fields remain unknown")
        if record.missingFieldCounts then
            local missing={}
            for _,field in ipairs({"name","rawLink","itemID","quantity","minBid","increment","buyout","bid","owner","timeBucket"}) do
                if record.missingFieldCounts[field] then table.insert(missing,field.."="..record.missingFieldCounts[field]) end
            end
            table.insert(lines,"Missing fields (all segments): "..table.concat(missing,", "))
        end
        local eta="unavailable (profile/timing evidence not verified or insufficient)"
        local cycle=record.cycle
        if G.Auction.ownerVerified and self:Active() and cycle.count >= 5 and record.totalChanges == 0 and record.retries == 0 and record.query == table.getn(record.plan) and record.reportedTotal then
            local mean=cycle.sum/cycle.count
            local variance=math.max(0,cycle.squares/cycle.count-mean*mean)
            if mean > 0 and math.sqrt(variance)/mean <= 0.25 then eta=string.format("approximately %.0fs if measured page/throttle conditions persist", math.max(0,math.ceil(record.reportedTotal/50)-record.page)*mean) end
        end
        table.insert(lines,"ETA: " .. eta)
        if record.archived then table.insert(lines,"Raw pages retired after price summarization; start a new scan to refresh") end
        table.insert(lines,"Coverage: " .. record.coverage .. "; incomplete pages: " .. record.incompletePages .. "; total changes: " .. record.totalChanges)
        table.insert(lines,"Full-aggregate eligibility: disabled pending owner-verified live profile; no aggregates written")
        table.insert(lines,"Last committed observation epoch: " .. tostring(record.lastObservedAt or "unknown") .. " (calendar semantics pending)")
        local current=G.Auction:Now()
        if self.lastCommitTime and current and current >= self.lastCommitTime then table.insert(lines,string.format("Last committed page age this session: %.1fs",current-self.lastCommitTime)) end
        if record.checkpoint and G.Storage.db then
            local c=record.checkpoint
            local pages=G.Storage.db.observations[record.id]
            local page=G.ScanStore:Page(type(pages)=="table" and pages[c.segment..":"..c.query..":"..c.page])
            if type(page)=="table" and type(page.rows)=="table" then
                table.insert(lines,"Last committed page (first ten rows; buyout is total copper, 0 = no buyout):")
                for i=1,math.min(10,table.getn(page.rows)) do
                    local row=page.rows[i]
                    table.insert(lines,tostring(row.name or "unknown item") .. " x" .. tostring(row.quantity or "?") .. " / " .. tostring(row.buyout or "unknown") .. "c" .. (row.incomplete and " [incomplete]" or ""))
                end
            end
        end
    end
    table.insert(lines,"SavedVariables persist at normal reload/logout; no crash-proof checkpoint.")
    table.insert(lines,"Resume restarts the plan in a new segment; prior rows do not add independent confidence.")
    if G.Storage.db then
        table.insert(lines,"Stored sessions (use resume <scan:id> for partial sessions):")
        local n=0
        for id, saved in pairs(G.Storage.db.scanSessions) do
            n=n+1; if n > 20 then break end
            if G.ScanStore:ValidRecord(saved) then table.insert(lines,tostring(id).." / "..tostring(saved.mode).." / "..tostring(saved.state)) end
        end
    end
    return table.concat(lines,"\n")
end
