-- Live buffers and explicit one-action intents. Never retries a value-moving call.
local G=Goblinomics
local T={revision={list=0,owner=0,bidder=0},generation=0,status="Open the Auction House and search",rows={}}
G.Trading=T
local kinds={list=true,owner=true,bidder=true}
function T:ListVisible()
    local ui=G.TradeUI; local market=G.MarketUI
    return G.Scan.opened and ui and ui.mode=="buy" and ui.frame and ui.frame:IsShown()
        and market and market.frame and market.frame:IsShown() and market.view=="buy"
end
function T:CancelLiveRead()
    G.Work:Cancel(self.liveTask); self.liveTask=nil; self.liveBefore=nil; self.nativeListAt=nil; self.nativeRead=nil
end
function T:SameSnapshot(a,b)
    if not a or not b or a.revision~=b.revision or a.counts.batch~=b.counts.batch or a.counts.total~=b.counts.total then return false end
    for i,row in ipairs(a.rows) do if not b.rows[i] or row.signature~=b.rows[i].signature then return false end end
    return true
end
function T:LiveDisplay()
    if not G.Scan.opened or self.kind~="list" then return {} end
    if not self.stale and not self.pending then return self.rows end
    -- This is only the latest native response for this visit/search, never
    -- the saved database. It may stay visible while it is being renewed, but
    -- pending/stale/action guards prohibit every transaction against it.
    local display=(self.pending and not self.nextQuery and self.pending.display) or self.actionDisplay or self.liveBefore
    if display and display.visit==self.visit then return display.rows,display.exclude end
    return {}
end
function T:SameSearch(query,page)
    if self.kind~="list" or page~=self.page then return false end
    for _,key in ipairs({"name","minLevel","maxLevel","invType","class","subclass","usable","quality"}) do
        if query[key]~=(self.query or {})[key] then return false end
    end
    return true
end
function T:RestoreLiveSelection(previous,hydration)
    local ui=G.TradeUI; local row=previous and self.rows[previous.ordinal]
    local same=row and (row.signature==previous.signature or (hydration and G.Auction:Refines(previous,row) and previous.highBidder==row.highBidder))
    if ui then ui.selected=same and row or nil; ui.displayRows=self.rows end
end
function T:InvalidateLiveList()
    if not self.liveBefore and self.counts then
        self.liveBefore={rows=self.rows,counts=self.counts,capturedAt=self.capturedAt,
            selection=G.TradeUI and G.TradeUI.selected,visit=self.visit}
    end
    self.rows={}; self.counts=nil; self.captureSource=nil; self.stale=true
end
function T:WatchLiveList(delay)
    if self.liveTask and not self.liveTask.canceled and self.liveTask.due<=G.Work.elapsed+(delay or .25) then return end
    G.Work:Cancel(self.liveTask); self.liveTask=nil
    if not self:ListVisible() or self.kind~="list" or self.lastQueryError then return end
    self.liveTask=G.Work:After(delay or .25,function()
        T.liveTask=nil
        if not T:ListVisible() or T.kind~="list" or T.lastQueryError then return end
        if T.pending or T.action or T.confirmation or T.cancelQueue or (G.Posting and G.Posting.active) or G.Auction.lease or G.Scan:Active() or G.Scan.state=="Paused" then
            T:WatchLiveList(.5); return
        end
        local now=G.Auction:Now(); if not now then return end
        local before=T.liveBefore or {rows=T.rows,counts=T.counts,capturedAt=T.capturedAt,selection=G.TradeUI.selected}
        -- Read the existing native buffer on its events, like the default AH.
        -- Missing metadata gets bounded local rereads, never idle server polling.
        if before.counts and before.capturedAt then
            local snapshot,why=T:Snapshot("list",T.query or {})
            local refines=snapshot and snapshot.counts.batch==before.counts.batch and snapshot.counts.total==before.counts.total
            if refines then
                for i,row in ipairs(snapshot.rows) do
                    local old=before.rows[i]
                    if not old or not G.Auction:Refines(old,row) or old.highBidder~=row.highBidder then refines=false; break end
                end
            end
            local eventReady=T.nativeListAt and T:SameSnapshot(snapshot,T.nativeRead)
            if T.nativeListAt and not refines and not eventReady then
                T.nativeRead=snapshot
                if now-T.nativeListAt<2 then T:WatchLiveList(.1); return end
                if not snapshot then T:Stop(why or "Native auction list could not be read"); return end
                T:Stop("Native auction list did not settle; search again"); return
            end
            if refines or eventReady then
                T.rows=snapshot.rows; T.counts=snapshot.counts; T.snapshotRevision=snapshot.revision
                T.capturedAt=T.nativeListAt and now or before.capturedAt; T.stale=false; T.captureSource="query-list"; T.liveBefore=nil
                T.nativeListAt=nil; T.nativeRead=nil
                T:RestoreLiveSelection(before.selection,refines); T.status=G:Text("LIVE_CURRENT"); T:Notify()
                if T.afterPaymentChoice and G.TradeUI:PaymentResults(T.afterPaymentChoice) then T.afterPaymentChoice=nil end
                local hydrating=false; for _,row in ipairs(snapshot.rows) do if row.incomplete then hydrating=true; break end end
                if hydrating and now-T.capturedAt<5 then T:WatchLiveList(.25) end
                return
            end
        end
        local selection=before.selection
        local ok,why=T:Query("list",G.Schema:CopyShallow(T.query or {}),T.page or 0,true,{keep=true})
        if ok and T.pending then T.pending.liveSelection=selection
        elseif not ok then T.status=why; T:Notify() end
    end)
end
function T:Notify()
    if G.DealsUI and G.MarketUI and G.MarketUI.view=="deals" then G.DealsUI:Refresh() end
    if G.Status then G.Status:Record("Auction",self.status) end
    if G.SellUI and G.SellUI.frame then
        local ok,reason=pcall(G.SellUI.Refresh,G.SellUI); if not ok then G:ReportError("sell action status",reason) end
    end
    if G.TradeUI and G.TradeUI.frame then
        local ok,reason=pcall(G.TradeUI.Refresh,G.TradeUI)
        if not ok then G:ReportError("live auction display",reason) end
    end
end
function T:Counts(kind)
    if not kinds[kind] or type(G.globals.GetNumAuctionItems)~="function" then return nil,"Auction counts unavailable" end
    local ok,batch,total=pcall(G.globals.GetNumAuctionItems,kind)
    if not ok or not G.Auction:Integer(batch,kind=="owner" and 1000 or 50) or not G.Auction:Integer(total,1000000) or (kind~="owner" and batch>total) then return nil,"Unsupported live auction count shape" end
    return {batch=batch,total=total}
end
function T:Signature(row)
    return G.Auction:Signature(row)..":"..tostring(row.highBidder)..":"..tostring(row.saleStatus)
end
function T:Snapshot(kind,query)
    local revision=self.revision[kind]; local counts,reason=self:Counts(kind)
    if not counts then return nil,reason end
    local rows={}; local missing=false
    for i=1,counts.batch do
        local row,why=G.Auction:Row(i,query or {},kind,true)
        if not row then return nil,why end
        if kind~="owner" and row.highBidder~=nil and type(row.highBidder)~="boolean" and row.highBidder~=0 and row.highBidder~=1 then
            row.incomplete=true; row.missing=row.missing or {}; row.missing.highBidder=true
        end
        if not G.Auction:Integer(row.timeBucket,4) or row.timeBucket==0 then row.incomplete=true end
        row.kind=kind; row.signature=self:Signature(row)
        table.insert(rows,row); missing=missing or row.missingCore
    end
    local after,why=self:Counts(kind)
    if not after or after.batch~=counts.batch or after.total~=counts.total or revision~=self.revision[kind] then return nil,why or "Auction buffer changed during read" end
    return {rows=rows,counts=counts,revision=revision,kind=kind,missing=missing}
end
function T:Stop(reason)
    self:CancelLiveRead()
    self.actionDisplay=nil; self.afterPaymentChoice=nil
    if self.cancelQueue then self:FinishCancellations(reason or G:Text("CANCEL_STOPPED"),self.action~=nil) end
    G.Work:Cancel(self.task); self.task=nil
    G.Work:Cancel(self.confirmationTask); self.confirmationTask=nil
    if self.pending and self.pending.sent and self.pending.kind~="bidder" then G.Auction.notBefore=(G.Auction:Now() or 0)+32 end
    self.pending=nil; self.nextQuery=nil; self.confirmation=nil; self.generation=self.generation+1
    G.Auction:Release("live")
    G.Auction:Release("confirm")
    self.rows={}; self.counts=nil; self.capturedAt=nil; self.captureSource=nil
    self.stale=true; self.lastQueryError=reason; self.status=reason or "Stopped; refresh before acting"; self:Notify()
end
function T:Query(kind,query,page,latest,continuation)
    if not kinds[kind] then return nil,"Unsupported auction buffer" end
    if not G.Scan.opened then return nil,"Visit an Auction House first" end
    if self.action or self.cancelQueue then return nil,"Wait for the current auction action to finish" end
    if self.confirmation then return nil,"Cancel the action confirmation first" end
    local available,reason=G.Auction:Available(); if not available then return nil,reason end
    query=query or {}; page=kind=="owner" and 0 or page or 0
    if not G.Auction:Integer(page,1999) or type(query.name or "")~="string" or string.len(query.name or "")>128 then return nil,"Invalid search or page" end
    for field,max in pairs({minLevel=1000,maxLevel=1000,class=16,subclass=32,invType=32,quality=6}) do
        if query[field]~=nil and not G.Auction:Integer(query[field],max) then return nil,"Invalid "..field end
        if (field=="class" or field=="subclass" or field=="invType") and query[field]==0 then return nil,"Filter indices start at 1" end
    end
    if query.subclass and not query.class then return nil,"A subcategory requires a parent category" end
    if query.usable~=nil and type(query.usable)~="boolean" then return nil,"Invalid usable-items filter" end
    if query.minLevel and query.maxLevel and query.minLevel>query.maxLevel then return nil,"Minimum level exceeds maximum" end
    local fn=kind=="owner" and "GetOwnerAuctionItems" or "GetBidderAuctionItems"
    local ownerRequest=kind=="owner" and not self.ownerReady
    if (kind=="bidder" or ownerRequest) and type(G.globals[fn])~="function" then return nil,fn.." is unavailable" end
    local now=G.Auction:Now(); if not now then return nil,"Client clock unavailable" end
    local display,paymentBaseline,paymentSignature
    if kind=="list" and continuation and continuation.keep and self:SameSearch(query,page) then
        local before=self.liveBefore or self.actionDisplay or {rows=self.rows,counts=self.counts,visit=self.visit}
        if before.counts and before.visit==self.visit then display={rows=before.rows,visit=self.visit,exclude=continuation.exclude or before.exclude} end
        local paid=continuation.payment
        if display and paid and self:AcceptedPayment(paid) and before.rows[paid.index] then
            paymentBaseline=before; paymentSignature=before.rows[paid.index].signature
        end
    end
    -- Bidder paging reads a separate client list. Leaving that read does not
    -- leave a search response outstanding or require a search-response drain.
    if self.pending and self.pending.kind=="bidder" and self.pending.sent and latest then self:Stop("Bidder list read replaced by your latest selection") end
    if self.pending then
        if not latest then return nil,"A live query is already waiting; stop it first" end
        if self.pending.sent then
            -- Keep one outstanding request. Only the latest read follows it.
            self.nextQuery={kind=kind,query=G.Schema:CopyShallow(query),page=page}
            self.rows={}; self.counts=nil; self.captureSource=nil; self.stale=true; self.selected=nil
            self.status=G:Text("LIVE_WAIT_PREVIOUS"); self:Notify(); return true
        end
        G.Auction:Release("live"); self.pending=nil
    end
    local acquired,why
    if kind~="owner" or ownerRequest then acquired,why=G.Auction:Acquire("live") end
    if (kind~="owner" or ownerRequest) and not acquired and G.Auction.lease and not latest then return nil,why end
    self:CancelLiveRead()
    self.actionDisplay=nil; self.afterPaymentChoice=nil
    self.kind=kind; self.query=G.Schema:CopyShallow(query); self.page=page; self.rows={}; self.counts=nil; self.captureSource=nil; self.stale=true; self.selected=nil
    if not self.task then self.generation=self.generation+1 end
    self.pending={kind=kind,page=page,query=self.query,started=now,phase=kind=="owner" and not ownerRequest and "owner" or acquired and "throttle" or "acquire",getter=fn,ownerRequest=ownerRequest,character=G.Storage.identity and G.Storage.identity.key,display=display}
    if paymentBaseline and acquired then self.pending.paymentBaseline=paymentBaseline; self.pending.paymentSignature=paymentSignature; self.pending.phase="payment" end
    self.lastQueryError=nil; self.nextQuery=nil; self.status=G:Text(kind=="owner" and not ownerRequest and "LIVE_OWNER_READING" or acquired and "LIVE_WAIT_PERMISSION" or "LIVE_WAIT_READY"); self:Schedule(); self:Notify(); return true
end
function T:WaitText()
    local p=self.pending; if not p then return self.status end
    local now=G.Auction:Now() or p.started
    local lease=G.Auction.lease
    if lease and lease~="live" then return string.format(G:Text("LIVE_WAIT_OPERATION"),lease) end
    if p.phase~="owner" and G.Auction.notBefore and now<G.Auction.notBefore then
        return string.format(G:Text("LIVE_WAIT_DRAIN"),math.ceil(G.Auction.notBefore-now))
    end
    if p.phase=="response" then return string.format(G:Text("LIVE_WAIT_REPLY"),math.max(0,math.floor(now-p.sent))) end
    return self.status
end
function T:WaitNotice(p,now)
    local second=math.floor(now)
    if p.waitSecond~=second then p.waitSecond=second; self:Notify() end
end
function T:Schedule()
    if self.task or not self.pending then return end
    local generation=self.generation
    self.task=G.Work:After(0.1,function()
        T.task=nil; if generation~=T.generation then return end
        local ok,reason=pcall(T.Step,T)
        if not ok then G:ReportError("live query",reason); T:Stop("Live query stopped after a component error") end
        T:Schedule()
    end)
    if not self.task then self:Stop("Work queue is full") end
end
function T:Publish(snapshot,p,now,source,status)
    self.rows=snapshot.rows; self.counts=snapshot.counts; self.snapshotRevision=snapshot.revision
    self.capturedAt=now; self.stale=false; self.pending=nil; G.Auction:Release("live")
    self.captureSource=source; self.status=status
    if p.kind=="list" then self:RestoreLiveSelection(p.liveSelection) end
    if p.kind=="owner" and G.Inventory then G.Inventory:ObserveAuctions(self.rows,self.counts) end
    local nextQuery=self.nextQuery; self.nextQuery=nil
    if nextQuery then
        local ok,why=self:Query(nextQuery.kind,nextQuery.query,nextQuery.page,true)
        if not ok then self:Stop(why) end
    else
        if p.afterPayment and G.TradeUI then
            self.afterPaymentChoice=p.afterPayment
            if G.TradeUI:PaymentResults(p.afterPayment) then self.afterPaymentChoice=nil end
        end
        self:Notify()
        if p.kind=="list" then
            local hydrating=false; for _,row in ipairs(snapshot.rows) do if row.incomplete then hydrating=true; break end end
            if hydrating then self:WatchLiveList(.25) end
        end
    end
end
function T:Step()
    local p=self.pending; if not p then return end
    local now=G.Auction:Now()
    if not now or not G.Scan.opened then self:Stop("Auction House closed or clock unavailable"); return end
    if p.character and (not G.Storage.identity or p.character~=G.Storage.identity.key) then self:Stop("Character changed; search again"); return end
    if now<p.started then self:Stop("Client clock moved backwards; refresh after the response drain"); return end
    if now-p.started>120 or (p.sent and now-p.sent>30) then self:Stop("Query timed out; response ownership remains uncertain"); return end
    self:WaitNotice(p,now)
    if p.kind=="owner" and p.ownerRequest and not p.forceOwnerRequest and not p.sent and self.ownerReady then
        -- A native owner update can finish initialization while we wait.
        G.Auction:Release("live"); p.ownerRequest=nil; p.phase="owner"
    end
    if p.phase=="owner" then
        -- Owner listings already live in a separate native client buffer.
        -- Reading it sends no request and needs no search-response event/drain.
        if G.Auction.lease then self:WaitNotice(p,now); return end
        local snapshot,why=self:Snapshot("owner",{})
        if not snapshot then
            if now-p.started>3 then self:Stop(why) end
            return
        end
        -- Display stable loaded rows even when the reported total is stale or
        -- represents more pages. Keep both raw counts; never infer absence.
        local before=p.ownerRead; p.ownerRead=snapshot
        if not before or before.revision~=snapshot.revision or before.counts.batch~=snapshot.counts.batch or before.counts.total~=snapshot.counts.total then return end
        for i,row in ipairs(snapshot.rows) do if not before.rows[i] or before.rows[i].signature~=row.signature then return end end
        if snapshot.missing and now-p.started<2 then return end
        self.rows=snapshot.rows; self.counts=snapshot.counts; self.snapshotRevision=snapshot.revision
        self.capturedAt=now; self.stale=false; self.pending=nil; self.captureSource="client-owner-buffer"
        if G.Inventory then G.Inventory:ObserveAuctions(self.rows,self.counts) end
        self.status=string.format(G:Text("LIVE_OWNER_OBSERVED_COUNT"),snapshot.counts.batch); self:Notify(); return
    end
    if p.phase=="acquire" then
        local acquired=G.Auction:Acquire("live")
        if not acquired then self:WaitNotice(p,now); return end
        p.phase="throttle"; self.status=G:Text("LIVE_WAIT_PERMISSION"); self:Notify()
    end
    if p.phase=="payment" then
        if G.Auction.lease and G.Auction.lease~="live" then self:WaitNotice(p,now); return end
        if not G.Auction.lease and not G.Auction:Acquire("live") then return end
        local snapshot=self:Snapshot("list",p.query)
        local oldCount,newCount=0,0
        for _,row in ipairs(p.paymentBaseline.rows) do if row.signature==p.paymentSignature then oldCount=oldCount+1 end end
        if snapshot then for _,row in ipairs(snapshot.rows) do if row.signature==p.paymentSignature then newCount=newCount+1 end end end
        if snapshot and newCount<oldCount and not snapshot.missing then
            if self:SameSnapshot(snapshot,p.paymentRead) then self:Publish(snapshot,p,now,"query-list",G:Text("LIVE_CURRENT")); return end
            p.paymentRead=snapshot; return
        end
        p.paymentRead=nil
        -- Only a cache that failed to reflect the accepted action needs one
        -- catch-up request. No repeating timer or repeated financial action.
        if now-p.started<2 then return end
        p.phase="throttle"
    end
    if p.phase~="acquire" and G.Auction.lease~="live" then self:Stop("Auction buffer lease was lost"); return end
    if p.kind=="bidder" then
        if not p.sent then
            p.phase="bidder"; p.sent=now; self.bidderRequests=(self.bidderRequests or 0)+1
            local ok=pcall(G.globals[p.getter],p.page)
            if not ok then self:Stop("Bidder list read failed"); return end
            if self.pending~=p then return end
            self.status="Reading your bids from the client..."
        end
        if now-p.sent>3 then self:Stop("Bidder client list did not settle; reopen My bids to read it again"); return end
        -- Native bidder readiness can be sticky for an AH visit: selecting a
        -- loaded page need not emit a new event. Read two equal snapshots.
        local snapshot,why=self:Snapshot("bidder",{})
        if not snapshot then
            p.bidderRead=nil
            if now-p.sent>3 then self:Stop(why) end
            return
        end
        local before=p.bidderRead; p.bidderRead=snapshot
        if not before or before.revision~=snapshot.revision or before.counts.batch~=snapshot.counts.batch or before.counts.total~=snapshot.counts.total then return end
        for i,row in ipairs(snapshot.rows) do if not before.rows[i] or before.rows[i].signature~=row.signature then return end end
        if snapshot.missing and now-p.sent<2 then return end
        if snapshot.counts.batch==0 and now-p.sent<(self.bidderReady and 0.25 or 2) then return end
        local status="Your bids: "..snapshot.counts.batch.." listings read from the current client list."
        if snapshot.counts.batch==0 and not self.bidderReady then status="No bids currently loaded; this view updates when the client sends bid data." end
        if snapshot.missing then status="Some bid item data is missing; incomplete rows cannot be acted on" end
        self:Publish(snapshot,p,now,"client-bidder-buffer",status); return
    end
    if p.phase=="throttle" then
        local permitted,reason=G.Auction:Permitted()
        if permitted==nil then self:Stop(reason); return end
        if not permitted then return end
        p.phase="response"; p.sent=now; self.status="Waiting for live results"
        local ok,why
        if p.kind=="list" then ok,why=G.Auction:Send(p.query,p.page)
        else
            if p.kind=="owner" then self.ownerRequests=(self.ownerRequests or 0)+1 end
            ok=pcall(G.globals[p.getter],p.page); why="Auction refresh call failed"
        end
        if not ok then self:Stop(why); return end
        self:Notify()
    elseif p.eventAt then
        local snapshot,reason=self:Snapshot(p.kind,p.query)
        if not snapshot then
            if now-p.eventAt<2 then return end
            self:Stop(reason); return
        end
        if snapshot.missing and now-p.eventAt<2 then return end
        -- Empty buffers need a short settling window; no empty-result absence claim.
        if snapshot.counts.batch==0 and now-p.eventAt<0.25 then return end
        local status=p.kind=="owner" and string.format(G:Text("LIVE_OWNER_OBSERVED_COUNT"),snapshot.counts.batch) or G:Text("LIVE_CURRENT")
        if snapshot.missing then status="Some item data is missing; incomplete rows cannot be acted on" end
        self:Publish(snapshot,p,now,p.kind=="owner" and "client-owner-buffer" or "query-list",status)
    end
end
function T:Changed(kind)
    if kind=="owner" and G.Scan.opened then self.ownerReady=true; self.ownerEvents=(self.ownerEvents or 0)+1 end
    if kind=="bidder" and G.Scan.opened then self.bidderReady=true; self.bidderEvents=(self.bidderEvents or 0)+1 end
    self.revision[kind]=self.revision[kind]+1
    if self.pending and self.pending.kind==kind and self.pending.sent then
        self.pending.eventAt=self.pending.eventAt or G.Auction:Now()
    elseif self.kind==kind then
        self.stale=true
        if kind=="list" then
            self:InvalidateLiveList()
            -- A scan/other operation owns the shared list; never display its
            -- buffer as the selected live search, even if names happen to match.
            local ownLease=(G.Auction.lease=="confirm" and self.confirmation) or (G.Auction.lease=="action" and self.action)
            if (G.Auction.lease and not ownLease) or G.Scan:Active() or G.Scan.state=="Paused" then self.liveBefore=nil; self.nativeListAt=nil
            else self.nativeListAt=G.Auction:Now(); self.nativeRead=nil end
            if not self.action then self.status=G:Text("LIVE_UPDATING") end
            self:WatchLiveList(.1)
        elseif not self.action then self.status="Auction buffer updated; refresh results before an action" end
    end
    if self.confirmation then self.confirmation.invalid=true end
    if (kind=="owner" or kind=="bidder") and not (self.pending and self.pending.kind==kind) and G.TradeUI then G.TradeUI:OwnedChanged(kind) end
    self:Notify()
end
function T:IntentStore(create)
    local db=G.Storage.db
    if G.Storage.readOnly or not db or type(db.intents)~="table" then return nil,"Writable intent storage unavailable" end
    local value=db.intents.auctionActions
    if value~=nil and (type(value)~="table" or value.version~=1 or type(value.entries)~="table") then return nil,"Unsupported action records preserved" end
    if not value and create then value={version=1,entries={}}; db.intents.auctionActions=value end
    return value
end
function T:AcceptedPayment(record)
    if type(record)~="table" or (record.operation~="buy" and record.operation~="bid") or record.clientAccepted~=true or record.clientError or record.callError or record.callInProgress then return false end
    if record.status~="Submitted" and record.status~="Ambiguous" then return false end
    if not G.Ledger or type(record.cashID)~="string" or not G.Auction:Integer(record.moneyBefore) or not G.Auction:Integer(record.amount) or record.amount<1 then return false end
    -- Cache the linked row per ledger revision, not a financial conclusion.
    -- Recheck its exact fields on every use. No whole-history scan per UI frame.
    self.paymentEvidence=self.paymentEvidence or setmetatable({},{__mode="k"})
    local evidence=self.paymentEvidence[record]
    if not evidence or evidence.revision~=G.Ledger.revision or evidence.id~=record.cashID then
        evidence={revision=G.Ledger.revision,id=record.cashID,cash=G.Ledger:Find(record.cashID)}
        self.paymentEvidence[record]=evidence
    end
    local cash=evidence.cash
    return cash and G.Ledger:Valid(cash) and cash.character==record.character and cash.reference==record.id
        and cash.category==(record.operation=="buy" and "auction_purchase" or "auction_bid")
        and cash.before==record.moneyBefore and cash.delta== -record.amount and cash.after==record.moneyBefore-record.amount or false
end
function T:Unresolved(scope)
    local store,why=self:IntentStore(false)
    if why then return true,why end
    if not store then return nil end
    local visited=0
    for id,record in pairs(store.entries) do
        visited=visited+1; if visited>200 then return true,"Action record limit or invalid data; preserved for review" end
        if type(record)~="table" then return true,"Invalid action record preserved" end
        local identity=G.Storage.identity
        -- A stopped historical withdrawal cannot spend money or repeat a buy.
        -- Keep it available for review without blocking a fresh purchase.
        -- Active actions/queues are guarded separately; unknown buys/bids and
        -- unsupported records still block, regardless of iteration order.
        local historicalCancel=scope=="purchase" and record.operation=="cancel" and (record.status=="Submitted" or record.status=="Ambiguous")
        if not historicalCancel and record.status~="Cancelled" and record.status~="ReviewedUnknown" and record.status~="ReceiptMatched" and not self:AcceptedPayment(record) and (not identity or record.character==identity.key) then return record,id end
    end
end
function T:PostingBlocker()
    if self.cancelQueue or self.action or self.pending or self.confirmation then return "Wait for the current purchase, cancellation or query to finish" end
    local store,why=self:IntentStore(false)
    if why then return why end
    local count=0
    if store then for _,record in pairs(store.entries) do
        count=count+1
        if count>200 or type(record)~="table" then return "Invalid action history preserved; posting unavailable" end
        if record.status~="Submitted" and record.status~="Ambiguous" and record.status~="ReviewedUnknown" and record.status~="ReceiptMatched" and record.status~="Cancelled" then return "Unsupported action history preserved; posting unavailable" end
    end end
    -- Historical uncertainty remains in the journal and still protects repeat
    -- purchases. Fresh, bound bag stock can be sold independently of it.
    return nil
end
function T:Revalidate(token)
    if not G.Scan.opened or token.invalid or self.pending or self.action then return nil,"Auction context changed; refresh and select again" end
    local now=G.Auction:Now()
    if not now or now>token.expires or now<token.created or token.revision~=self.revision[token.kind] then return nil,"Confirmation expired or results changed" end
    if G.Auction.lease~="confirm" then return nil,"Auction buffer lease was lost" end
    local identity=G.Compat:Identity()
    if not identity or identity.key~=token.character then return nil,"Character identity changed or unavailable" end
    local snapshot,reason=self:Snapshot(token.kind,token.query)
    if not snapshot then return nil,reason end
    if snapshot.counts.batch~=token.batch or snapshot.counts.total~=token.total then return nil,"Auction counts changed" end
    if type(token.rows)~="table" or table.getn(token.rows)~=snapshot.counts.batch then return nil,"Confirmation snapshot unavailable; refresh" end
    for i,row in ipairs(snapshot.rows) do if row.signature~=token.rows[i] then return nil,"Auction page changed; refresh and select again" end end
    -- Identical economic listings are valid choices. Bind the approved ordinal
    -- within the complete unchanged loaded page; never relocate or retry it.
    local target=snapshot.rows[token.index]
    if not target or target.signature~=token.signature then return nil,"Target moved, changed or disappeared; refresh" end
    if target.incomplete or not target.itemKey or not target.owner or target.owner=="" then return nil,"Target contains unknown fields" end
    if token.operation=="cancel" then
        if target.owner~=identity.name or target.saleStatus~=0 then return nil,"Owner or active/sold status is unverified" end
    else
        if target.owner==identity.name then return nil,"Cannot buy or bid on your own auction" end
        if target.highBidder==true or target.highBidder==1 then return nil,"Already the highest bidder; refresh My bids" end
        local money=G.Compat:Money()
        if not money or money<token.amount then return nil,"Insufficient or unknown funds" end
    end
    return target
end
function T:Prepare(row,operation)
    if operation=="cancel" then return self:PrepareCancellations(row and {row} or {}) end
    if G.Posting then local record,why=G.Posting:Unresolved(); if record then return nil,why or "Review the unresolved posting before another auction action" end end
    if operation~="buy" and operation~="bid" and operation~="cancel" then return nil,"Unsupported auction action" end
    if self.cancelQueue or self.action or self.pending or self.confirmation or self:Unresolved("purchase") then return nil,"Finish or review the previous operation first" end
    if self.stale or not self.capturedAt or (self.kind~="list" and (G.Auction:Now() or 0)-self.capturedAt>30) then
        if self.kind=="list" and self:ListVisible() then self:InvalidateLiveList(); self:WatchLiveList(0); self.status=G:Text("LIVE_UPDATING"); self:Notify(); return nil,self.status end
        return nil,"Refresh live results before acting (30 second limit)"
    end
    local identity=G.Compat:Identity()
    if not identity or not self.counts then return nil,"Character identity or live snapshot unavailable" end
    if not row or self.rows[row.ordinal]~=row then return nil,"Select a current individual auction first" end
    if operation=="cancel" and row.kind~="owner" then return nil,"Cancellation requires My auctions" end
    if operation~="cancel" and row.kind~="list" and row.kind~="bidder" then return nil,"Purchasing requires a search or bidder buffer" end
    local symbol=operation=="cancel" and "CancelAuction" or "PlaceAuctionBid"
    if type(G.globals[symbol])~="function" then return nil,symbol.." is unavailable" end
    local amount
    if operation=="buy" then amount=row.buyout
    elseif operation=="bid" then
        if row.bid and row.bid>0 and (not row.increment or row.increment<=0) then return nil,"Minimum increment unavailable" end
        if row.bid and row.bid>0 then amount=row.increment and row.bid+row.increment else amount=row.minBid end
        if row.buyout and row.buyout>0 and amount and amount>=row.buyout then return nil,"Minimum bid reaches buyout; choose Buy explicitly" end
    end
    if operation~="cancel" and (not G.Auction:Integer(amount) or amount==0) then return nil,"Auction amount unavailable" end
    if row.buyout and row.buyout>0 and row.bid and row.bid>row.buyout then return nil,"Contradictory auction prices" end
    local acquired,reason=G.Auction:Acquire("confirm"); if not acquired then return nil,reason end
    local now=G.Auction:Now()
    local token={operation=operation,kind=row.kind,index=row.ordinal,signature=row.signature,query=G.Schema:CopyShallow(self.query or {}),
        character=identity.key,created=now,expires=now+15,revision=self.revision[row.kind],batch=self.counts.batch,total=self.counts.total,
        name=row.name,itemKey=row.itemKey,quantity=row.quantity,seller=row.owner,amount=amount,rows={}}
    for i,current in ipairs(self.rows) do token.rows[i]=current.signature end
    local target,why=self:Revalidate(token)
    if not target then G.Auction:Release("confirm"); return nil,why end
    self.confirmation=token
    self.confirmationTask=G.Work:After(15,function()
        if T.confirmation==token then T:CancelConfirmation(); T.status="Confirmation expired; refresh and select again"; T:Notify() end
    end)
    if not self.confirmationTask then self:CancelConfirmation(); return nil,"Confirmation timer unavailable" end
    self.status="Review the exact auction and confirm one action (15 seconds)"; self:Notify(); return token
end
function T:CancelConfirmation()
    if self.action then return end
    G.Work:Cancel(self.confirmationTask); self.confirmationTask=nil
    self.confirmation=nil; G.Auction:Release("confirm"); self.status="Action cancelled before submission"; self:Notify()
    if self.stale then self:WatchLiveList(.1) end
end
function T:Confirm(token)
    if not G.BetaAccess:Require() then return nil,G.BetaAccess:Message() end
    if not token or token~=self.confirmation then return nil,"No matching confirmation" end
    if token.cancelPlan then return self:ConfirmCancellations(token) end
    if self:Unresolved("purchase") then self:CancelConfirmation(); return nil,"Review the previous purchase or bid outcome first" end
    local target,reason=self:Revalidate(token)
    if not target then self:CancelConfirmation(); self.status=reason; self:Notify(); return nil,reason end
    local store,why=self:IntentStore(true)
    if not store then self:CancelConfirmation(); return nil,why end
    local kept,keepWhy=G.Archive:RetainIntents(store,200,1); if not kept then self:CancelConfirmation(); return nil,keepWhy end
    local count=0; for _ in pairs(store.entries) do count=count+1 end
    if count>=200 then self:CancelConfirmation(); return nil,"200 action records retained; review/export before adding more" end
    local db=G.Storage.db; local sequence=db.meta.nextLocalSequence
    if not G.Auction:Integer(sequence,9007199254740990) then self:CancelConfirmation(); return nil,"Invalid action sequence" end
    local id="action:"..string.format("%.0f",sequence)
    if G.Archive:IntentID(store,id) then self:CancelConfirmation(); return nil,"Action sequence collision; preserved" end
    local record={id=id,operation=token.operation,character=token.character,itemKey=token.itemKey,name=token.name,quantity=token.quantity,
        seller=token.seller,amount=token.amount,kind=token.kind,index=token.index,createdAt=G.Compat:Epoch(),status="Submitted",
        moneyBefore=G.Compat:Money(),outcome="Unknown: a call is not a completed purchase, bid or cancellation"}
    db.meta.nextLocalSequence=sequence+1; store.entries[id]=record
    G.Work:Cancel(self.confirmationTask); self.confirmationTask=nil
    if token.kind=="list" then self.actionDisplay={rows=self.rows,counts=self.counts,visit=self.visit} end
    self.confirmation=nil; self.action=record; self.lastTrade=record; self.stale=true; self.actionStarted=G.Auction:Now()
    -- Synchronous transfer of our already-validated lease; no yield between checks and call.
    G.Auction.lease="action"
    -- Intent is saved in memory before the call. Exactly one call, directly from the confirmation click.
    local ok
    record.callInProgress=true
    ok=pcall(G.globals.PlaceAuctionBid,token.kind,token.index,token.amount)
    record.callInProgress=nil
    if not ok then record.callError=true; record.outcome="Call raised an error; submission outcome is still unknown" end
    G.Sounds:Purchase(record)
    self:ExplainCash(record)
    self.status="Submitted once. Outcome unverified; no automatic retry."
    self.actionTask=G.Work:After(30,function() T:EndAction("Response window ended; verify in native AH / mail before reviewing") end)
    if not self.actionTask then self:EndAction("Response monitoring unavailable; outcome unknown") end
    self:FinishPayment()
    self:Notify(); return record
end
function T:CallCancellation(index)
    if not G.BetaAccess:Require() then return nil,G.BetaAccess:Message() end
    return pcall(G.globals.CancelAuction,index)
end
function T:ExplainCash(record)
    if not record or record.clientError or record.callError or record.callInProgress or not record.clientAccepted or record.operation=="cancel" or not G.Ledger then return end
    local current=G.Compat:Money()
    if G.Auction:Integer(record.moneyBefore) and G.Auction:Integer(record.amount) and current and record.moneyBefore-current==record.amount then
        G.Ledger:Observe()
        G.Ledger:Claim(-record.amount,record.operation=="buy" and "auction_purchase" or "auction_bid",record.id)
        local cash=G.Ledger.lastRow; if cash and cash.reference==record.id then record.cashID=cash.id end
    end
end
function T:FinishPayment()
    if not self.action or self.cancelQueue or not self:AcceptedPayment(self.action) then return end
    local record=self.action
    local kind,query,page=self.kind,G.Schema:CopyShallow(self.query or {}),self.page or 0
    local ui=G.TradeUI
    local visible=ui and ui.frame and ui.frame:IsShown() and ((kind=="list" and ui.mode=="buy") or (kind=="bidder" and ui.mode=="auctions" and ui.buffer=="bidder"))
    self:EndAction(record.operation=="buy" and "Purchase payment accepted; updating search results..." or "Bid payment accepted; updating auction results...")
    if visible and G.Scan.opened and record.kind==kind then
        local ok,why=self:Query(kind,query,page,true,{keep=true,exclude=record.operation=="buy" and record.index or nil,payment=record})
        if ok and self.pending then
            self.pending.afterPayment={itemKey=record.itemKey,quantity=record.quantity,operation=record.operation}
            ui.notice=nil
        elseif not ok then self.status="Payment accepted; automatic refresh could not start: "..tostring(why) end
    end
    return true
end
function T:EndAction(reason)
    if self.cancelQueue then self:FinishCancellations(reason,true); return end
    G.Work:Cancel(self.actionTask); self.actionTask=nil
    local accepted=self.action and self:AcceptedPayment(self.action)
    if self.action then
        if accepted then
            self.action.responseSettled=true; self.action.responseSettledAt=G.Compat:Epoch()
            self.action.outcome="Client accepted exact payment; item delivery or bid result remains unverified"
        else
            if self.action.status~="ReceiptMatched" then self.action.status="Ambiguous" end
            self.action.outcome=reason
        end
        self.action.moneyAfter=G.Compat:Money()
    end
    self.action=nil; G.Auction:Release("action")
    -- A matched acceptance and exact cash movement have already settled this
    -- client's action response. Let native CanSendAuctionQuery govern the
    -- following READ instead of imposing an additional two-second sleep.
    if not accepted then G.Auction.notBefore=math.max(G.Auction.notBefore or 0,(G.Auction:Now() or 0)+2) end
    self.status=reason; self:Notify()
    self:WatchLiveList(.1)
end
function T:Message(message,isError)
    if not self.action then return end
    -- Store only a bounded classification, never chat contents. Generic messages cannot prove auction identity.
    if isError then self.action.signal="Client error observed; attribution uncertain"
    elseif type(message)=="string" and ((type(G.globals.ERR_AUCTION_BID_PLACED)=="string" and message==G.globals.ERR_AUCTION_BID_PLACED)
        or (type(G.globals.ERR_AUCTION_REMOVED)=="string" and message==G.globals.ERR_AUCTION_REMOVED)) then
        self.action.signal="Generic auction acceptance message; target and settlement unverified"
    else return end
    if self.action.operation=="cancel" and not isError and message==G.globals.ERR_AUCTION_REMOVED then self.action.cancelAccepted=true end
    if isError then self.action.clientError=true
    elseif type(G.globals.ERR_AUCTION_BID_PLACED)=="string" and message==G.globals.ERR_AUCTION_BID_PLACED then self.action.clientAccepted=true end
    G.Sounds:Purchase(self.action)
    self:ExplainCash(self.action)
    if self.cancelQueue then
        local q=self.cancelQueue
        self.status=q.stopRequested and G:Text("CANCEL_STOP_WAIT") or string.format(G:Text("CANCEL_PROGRESS"),q.completed,table.getn(q.entries)).." | "..G:Text("CANCEL_AWAIT")
    else self.status=self.action.signal; self:FinishPayment() end
    self:Notify()
end
function T:ReviewUnknown(id)
    if self.cancelQueue or self.action or self.pending then return nil,"Wait for the response window before reviewing" end
    local store=self:IntentStore(false); local record=store and store.entries[id]
    if type(record)~="table" then return nil,"No action to review" end
    local identity=G.Compat:Identity()
    if not identity or record.character~=identity.key then return nil,"Review on the character that submitted the action" end
    record.status="ReviewedUnknown"; record.reviewedAt=G.Compat:Epoch()
    record.reviewMeaning="Owner acknowledged uncertainty; not proof of success, failure, cost or sale"
    self.status="Uncertainty acknowledged; record retained for reconciliation. Refresh before another action."; self:Notify(); return true
end
function T:Initialize()
    if self.initialized then return end; self.initialized=true
    G.Events:Subscribe("AUCTION_HOUSE_SHOW",function()
        T:CancelLiveRead(); T.visit=(T.visit or 0)+1
        T.ownerReady=false; T.bidderReady=false; T.bidderRequests=0; T.bidderEvents=0
        if not T.pending and not T.action then
            T.rows={}; T.counts=nil; T.stale=true; T.selected=nil
            T.status="Search live auctions or refresh My auctions"
            T:Notify()
        end
    end)
    for event,kind in pairs({AUCTION_ITEM_LIST_UPDATE="list",AUCTION_OWNED_LIST_UPDATE="owner",AUCTION_BIDDER_LIST_UPDATE="bidder"}) do
        local buffer=kind; G.Events:Subscribe(event,function() T:Changed(buffer) end)
    end
    G.Events:Subscribe("AUCTION_HOUSE_CLOSED",function()
        T.ownerReady=false; T.bidderReady=false
        T:Stop("Auction House closed; refresh on your next visit")
        if T.action then T:EndAction("Auction House closed after submission; outcome unknown") end
    end)
    G.Events:Subscribe("CHAT_MSG_SYSTEM",function(event,message) T:Message(message,false) end)
    G.Events:Subscribe("UI_ERROR_MESSAGE",function(event,message) T:Message(message,true) end)
    G.Events:Subscribe("PLAYER_MONEY",function() if T.action then G.Sounds:Purchase(T.action); T:ExplainCash(T.action); T:FinishPayment() end; T:Notify() end)
end
