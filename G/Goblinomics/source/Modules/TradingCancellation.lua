-- Approved owner-only cancellation. Bind each call to the current ordered buffer;
-- verify removals as multisets because the client can reorder the remaining rows.
local G=Goblinomics
local T=G.Trading
function T:CancellationHistoryBlocker()
    local store,why=self:IntentStore(false); if why then return why end
    local identity=G.Storage.identity; local count=0
    for _,record in pairs(store and store.entries or {}) do
        count=count+1
        if count>200 or type(record)~="table" then return G:Text("CANCEL_BUSY") end
        if not identity or record.character==identity.key then
            local terminal=record.status=="Cancelled" or record.status=="ReviewedUnknown" or record.status=="ReceiptMatched" or self:AcceptedPayment(record)
            -- A fresh active owner listing can be explicitly withdrawn even if
            -- an earlier cancellation has an unknown outcome. Keep that record.
            local oldCancel=record.operation=="cancel" and (record.status=="Submitted" or record.status=="Ambiguous")
            if not terminal and not oldCancel then return G:Text("CANCEL_BUSY") end
        end
    end
end
function T:CancellationKey(row)
    if not row or not G.Compat:TooltipItemString(row.itemKey) then return nil end
    local values={row.itemKey}
    for _,field in ipairs({"quantity","minBid","increment","buyout","bid"}) do
        if not G.Auction:Integer(row[field]) then return nil end
        table.insert(values,tostring(row[field]))
    end
    -- Names, link colors, optional owner/status hydration and time buckets are
    -- presentation changes, not a different item/quantity/price commitment.
    local identity=G.Storage.identity
    local owner=row.owner
    if owner==nil or owner=="" or owner=="UNKNOWN" or owner==G.globals.UNKNOWN or (identity and owner==identity.name) then owner="owner-buffer" end
    table.insert(values,owner)
    table.insert(values,(row.saleStatus==nil or row.saleStatus==0) and (row.timeBucket==0 and "inactive" or "active") or "sale:"..tostring(row.saleStatus))
    local parts={}; for _,value in ipairs(values) do table.insert(parts,string.len(value)..":"..value) end
    return table.concat(parts,"")
end
function T:CancellationKeys(snapshot)
    if not snapshot then return nil end
    local keys={}
    for i,row in ipairs(snapshot.rows) do keys[i]=self:CancellationKey(row); if not keys[i] then return nil end end
    return keys
end
function T:SameCancellationSet(snapshot,expected)
    local keys=self:CancellationKeys(snapshot)
    if not keys or not expected or table.getn(keys)~=snapshot.counts.batch or table.getn(keys)~=table.getn(expected) then return false end
    local counts={}
    for _,key in ipairs(expected) do counts[key]=(counts[key] or 0)+1 end
    for _,key in ipairs(keys) do if not counts[key] or counts[key]==0 then return false end; counts[key]=counts[key]-1 end
    return true
end
function T:RebindCancellations(snapshot)
    local q=self.cancelQueue; local used={}
    -- Preserve an ordinal when possible; after reordering resolve by the exact
    -- approved variant/quantity/prices, consuming each duplicate occurrence once.
    for i=q.index,table.getn(q.entries) do
        local entry=q.entries[i]; local index=entry.index
        if used[index] or self:CancellationKey(snapshot.rows[index])~=entry.key then
            index=nil
            for n=table.getn(snapshot.rows),1,-1 do if not used[n] and self:CancellationKey(snapshot.rows[n])==entry.key then index=n; break end end
        end
        if not index then return nil end
        used[index]=true; entry.index=index; entry.signature=snapshot.rows[index].signature
    end
    return true
end
function T:CanCancel(row)
    local identity=G.Storage.identity
    if not identity or not row or row.group or row.kind~="owner" then return nil,G:Text("CANCEL_OWNER_ONLY") end
    if row.owner and row.owner~="" and row.owner~=G.globals.UNKNOWN and row.owner~="UNKNOWN" and row.owner~=identity.name then return nil,G:Text("CANCEL_OWNER_ONLY") end
    -- Native Vanilla may have only twelve returns. Keep absent saleStatus/owner
    -- unknown; owner-buffer provenance plus an active time bucket is sufficient.
    if row.saleStatus~=nil and row.saleStatus~=0 then return nil,G:Text("CANCEL_NOT_ACTIVE") end
    if not G.Auction:Integer(row.timeBucket,4) or row.timeBucket==0 or row.nativePlaceholder then return nil,G:Text("CANCEL_NOT_ACTIVE") end
    for _,field in ipairs({"name","itemKey","rawLink"}) do if type(row[field])~="string" or row[field]=="" then return nil,G:Text("CANCEL_MISSING") end end
    if row.name=="UNKNOWN" or row.name==G.globals.UNKNOWN or not G.Compat:TooltipItemString(row.itemKey) then return nil,G:Text("CANCEL_MISSING") end
    for _,field in ipairs({"itemID","quantity","minBid","increment","buyout","bid"}) do
        if not G.Auction:Integer(row[field]) then return nil,G:Text("CANCEL_MISSING") end
    end
    if row.itemID==0 or row.quantity==0 then return nil,G:Text("CANCEL_MISSING") end
    return true
end
function T:CancelSnapshot()
    if not self.ownerReady then return nil,G:Text("CANCEL_REFRESH") end
    local snapshot,why=self:Snapshot("owner",{})
    if not snapshot then return nil,why end
    -- Bind only the loaded owner rows. The reported total can remain at its
    -- pre-cancellation value indefinitely; it is not a row identity. Never
    -- normalize it or claim unseen owner pages are complete. Continuation
    -- still requires exactly the submitted occurrence removed from this set.
    return snapshot
end
function T:SameCancelRows(snapshot,expected,revision)
    if not snapshot or snapshot.counts.batch~=table.getn(expected) then return false end
    if revision and snapshot.revision~=revision then return false end
    for i,signature in ipairs(expected) do if snapshot.rows[i].signature~=signature then return false end end
    return true
end
function T:PrepareCancellations(rows)
    if self.cancelQueue or self.action or self.pending or self.confirmation or self:CancellationHistoryBlocker() then return nil,G:Text("CANCEL_BUSY") end
    if G.Posting then local record=G.Posting:Unresolved(); if record then return nil,G:Text("CANCEL_BUSY") end end
    local now=G.Auction:Now(); local identity=G.Compat:Identity()
    if not G.Scan.opened or not identity or self.kind~="owner" or self.stale or not self.capturedAt or not now or now<self.capturedAt then return nil,G:Text("CANCEL_REFRESH") end
    if type(G.globals.CancelAuction)~="function" then return nil,"CancelAuction is unavailable" end
    if type(rows)~="table" or table.getn(rows)==0 or table.getn(rows)>100 then return nil,G:Text("CANCEL_SELECTION_LIMIT") end
    local acquired,why=G.Auction:Acquire("confirm"); if not acquired then return nil,why end
    local snapshot,reason=self:CancelSnapshot(); local expected={}; local entries={}; local seen={}
    if snapshot and self.counts and snapshot.counts.batch==self.counts.batch and snapshot.counts.total==self.counts.total and snapshot.revision==self.snapshotRevision then
        for i,row in ipairs(self.rows) do expected[i]=row.signature end
        if not self:SameCancelRows(snapshot,expected) then reason=G:Text("CANCEL_CHANGED") end
    else reason=reason or G:Text("CANCEL_CHANGED") end
    if snapshot and not self:CancellationKeys(snapshot) then reason=reason or G:Text("CANCEL_MISSING") end
    for _,row in ipairs(rows) do
        local valid,missing=self:CanCancel(row)
        if not valid then reason=reason or missing end
        if not row or not row.ordinal or self.rows[row.ordinal]~=row or seen[row.ordinal] then reason=reason or G:Text("CANCEL_CHANGED")
        else
            seen[row.ordinal]=true
            table.insert(entries,{index=row.ordinal,signature=row.signature,key=self:CancellationKey(row),name=row.name,itemKey=row.itemKey,quantity=row.quantity,bid=row.bid})
        end
    end
    if reason then G.Auction:Release("confirm"); return nil,reason end
    table.sort(entries,function(a,b) return a.index>b.index end)
    local token={operation="cancel",kind="owner",character=identity.key,created=now,expires=now+15,revision=snapshot.revision,
        cancelPlan=entries,expected=expected,index=entries[1].index,name=entries[1].name,quantity=entries[1].quantity}
    self.confirmation=token
    self.confirmationTask=G.Work:After(15,function()
        if T.confirmation==token then T:CancelConfirmation(); T.status=G:Text("CANCEL_EXPIRED"); T:Notify() end
    end)
    if not self.confirmationTask then self:CancelConfirmation(); return nil,"Confirmation timer unavailable" end
    self.status=G:Text("CANCEL_REVIEW"); self:Notify(); return token
end
function T:ValidateCancellation(token)
    local now=G.Auction:Now(); local identity=G.Compat:Identity()
    if not G.Scan.opened or self.pending or self.action or token.invalid or not now or now<token.created or now>token.expires
        or G.Auction.lease~="confirm" or not identity or token.character~=identity.key then return nil,G:Text("CANCEL_EXPIRED") end
    local snapshot,why=self:CancelSnapshot()
    if not self:SameCancelRows(snapshot,token.expected,token.revision) then return nil,why or G:Text("CANCEL_CHANGED") end
    for _,entry in ipairs(token.cancelPlan) do
        local row=snapshot.rows[entry.index]; local valid,reason=self:CanCancel(row)
        if not valid or row.signature~=entry.signature then return nil,reason or G:Text("CANCEL_CHANGED") end
    end
    return snapshot
end
function T:ConfirmCancellations(token)
    local snapshot,why=self:ValidateCancellation(token)
    if not snapshot then self:CancelConfirmation(); self.status=why; self:Notify(); return nil,why end
    G.Work:Cancel(self.confirmationTask); self.confirmationTask=nil; self.confirmation=nil
    self.cancelQueue={entries=token.cancelPlan,expected=token.expected,expectedKeys=self:CancellationKeys(snapshot),revision=snapshot.revision,character=token.character,index=1,completed=0,lastNow=G.Auction:Now()}
    G.Auction.lease="action"; self.stale=true
    local record,reason=self:SubmitCancellation(snapshot)
    if not record then self:FinishCancellations(reason); return nil,reason end
    self:ScheduleCancellations(); self:Notify(); return record
end
function T:SubmitCancellation(snapshot)
    local q=self.cancelQueue; local entry=q and q.entries[q.index]; local identity=G.Compat:Identity()
    if not entry or not identity or q.character~=identity.key or not G.Scan.opened or G.Storage.readOnly or self.action or self.pending or G.Auction.lease~="action" then return nil,G:Text("CANCEL_CHANGED") end
    if not self:SameCancelRows(snapshot,q.expected,q.revision) then return nil,G:Text("CANCEL_CHANGED") end
    local row=snapshot.rows[entry.index]; local valid,why=self:CanCancel(row)
    if not valid or row.signature~=entry.signature then return nil,why or G:Text("CANCEL_CHANGED") end
    local store,reason=self:IntentStore(true); if not store then return nil,reason end
    local retained,keepWhy=G.Archive:RetainIntents(store,200,1); if not retained then return nil,keepWhy end
    local count=0; for _ in pairs(store.entries) do count=count+1 end
    if count>=200 then return nil,"Action journal is full; records retained" end
    local db=G.Storage.db; local sequence=db.meta.nextLocalSequence
    if not G.Auction:Integer(sequence,9007199254740990) then return nil,"Invalid action sequence" end
    local id="action:"..string.format("%.0f",sequence)
    if G.Archive:IntentID(store,id) then return nil,"Action sequence collision; preserved" end
    local record={id=id,operation="cancel",character=q.character,itemKey=entry.itemKey,name=entry.name,quantity=entry.quantity,
        kind="owner",index=entry.index,createdAt=G.Compat:Epoch(),status="Submitted",outcome=G:Text("CANCEL_AWAIT"),moneyBefore=G.Compat:Money()}
    local sentAt=G.Auction:Now()
    -- Check again after journal/archive work, immediately before the sole call.
    local final=self:CancelSnapshot(); local current=G.Compat:Identity()
    if not sentAt or self.cancelQueue~=q or not G.Scan.opened or G.Storage.readOnly or G.Auction.lease~="action" or not current or current.key~=q.character
        or not self:SameCancelRows(final,q.expected,q.revision) then return nil,G:Text("CANCEL_CHANGED") end
    db.meta.nextLocalSequence=sequence+1; store.entries[id]=record
    self.action=record; q.sentAt=sentAt; q.after=nil
    q.removed=self:CancellationKeys(final); table.remove(q.removed,entry.index)
    record.callInProgress=true
    local ok=self:CallCancellation(entry.index)
    record.callInProgress=nil
    if self.cancelQueue~=q then return record end
    if not ok then record.callError=true; self:FinishCancellations(G:Text("CANCEL_CALL_ERROR"),true); return record end
    self.status=string.format(G:Text("CANCEL_PROGRESS"),q.completed,table.getn(q.entries)).." | "..G:Text("CANCEL_AWAIT")
    return record
end
function T:ScheduleCancellations()
    if self.cancelTask or not self.cancelQueue then return end
    self.cancelTask=G.Work:After(.1,function()
        T.cancelTask=nil
        local ok,why=pcall(T.StepCancellations,T)
        if not ok then G:ReportError("cancellation queue",why); T:FinishCancellations(G:Text("CANCEL_CALL_ERROR"),true) end
        T:ScheduleCancellations()
    end)
    if not self.cancelTask then self:FinishCancellations("Cancellation monitoring unavailable; verify the submitted auction",true) end
end
function T:RefreshAfterCancellation(snapshot,removal,now)
    local q=self.cancelQueue; local record=self.action
    if not q or not record or not record.cancelAccepted or record.ownerRefreshRequested or now-q.sentAt<.25 then return end
    if removal and snapshot and snapshot.revision>q.revision then return end
    -- Rows can be unavailable while native item data hydrates or changes.
    -- An unavailable snapshot can use the one read-only catch-up; it is never
    -- evidence of removal and cannot authorize the next action. A stale second
    -- count alone no longer needs a request when exact loaded-row removal exists.
    if snapshot and not removal and not self:SameCancellationSet(snapshot,q.expectedKeys) then return end
    if type(G.globals.GetOwnerAuctionItems)~="function" then return end
    local allowed,why=G.Auction:Permitted()
    if allowed==nil then self:FinishCancellations(why,true); return end
    if not allowed then self.status=G:Text("CANCEL_REFRESH_WAIT"); return end
    -- One read-only request after exact acceptance, only when the owner cache
    -- has not caught up. Never repeat the cancellation or a refresh request.
    record.ownerRefreshRequested=true; q.refreshAt=now
    self.ownerRequests=(self.ownerRequests or 0)+1
    local ok=pcall(G.globals.GetOwnerAuctionItems,0)
    if self.cancelQueue~=q then return end
    if not ok then self:FinishCancellations(G:Text("CANCEL_REFRESH_FAILED"),true); return end
    self.status=G:Text("CANCEL_REFRESH_SENT"); self:Notify()
end
function T:StepCancellations()
    local q=self.cancelQueue; if not q then return end
    local now=G.Auction:Now(); local identity=G.Compat:Identity()
    if not now or now<q.lastNow or not G.Scan.opened or not identity or identity.key~=q.character or G.Auction.lease~="action" then self:FinishCancellations(G:Text("CANCEL_CHANGED"),true); return end
    q.lastNow=now
    if not self.action then
        if q.stopRequested then self:FinishCancellations(G:Text("CANCEL_STOPPED")); return end
        local snapshot,why=self:CancelSnapshot()
        if self:SameCancellationSet(snapshot,q.expectedKeys) and self:RebindCancellations(snapshot) then
            q.expected={}; for i,row in ipairs(snapshot.rows) do q.expected[i]=row.signature end
            q.revision=snapshot.revision
        end
        local record,reason=self:SubmitCancellation(snapshot)
        if not record then self:FinishCancellations(reason or why) end
        self:Notify(); return
    end
    local record=self.action
    if record.clientError then self:FinishCancellations(G:Text("CANCEL_CLIENT_ERROR"),true); return end
    local snapshot,snapshotError=self:CancelSnapshot()
    local observed=snapshot and snapshot.counts or self:Counts("owner")
    local removal=self:SameCancellationSet(snapshot,q.removed)
    record.cancelEvidence="message="..tostring(record.cancelAccepted==true).."; ownerUpdates="..tostring(self.revision.owner-q.revision)
        .."; expectedRemaining="..table.getn(q.removed).."; observed="..tostring(observed and observed.batch or "unavailable")
        .."; reportedTotal="..tostring(observed and observed.total or "unavailable").."; snapshotError="..tostring(snapshotError or "none")
        .."; exactRemoval="..tostring(removal).."; ownerRefresh="..tostring(record.ownerRefreshRequested==true)
    if record.cancelAccepted and snapshot and snapshot.revision>q.revision and removal then
        if not q.after then q.after=true; return end
        record.status="Cancelled"; record.confirmedAt=G.Compat:Epoch(); record.moneyAfter=G.Compat:Money()
        record.outcome="Server cancellation message and two stable loaded owner reads with exactly one approved auction removed (order independent); unseen pages, mail return and costs unverified"
        self.action=nil; q.completed=q.completed+1; q.index=q.index+1; q.expected={}; q.revision=snapshot.revision
        for i,row in ipairs(snapshot.rows) do q.expected[i]=row.signature end
        q.expectedKeys=self:CancellationKeys(snapshot)
        self.rows=snapshot.rows; self.counts=snapshot.counts; self.snapshotRevision=snapshot.revision; self.capturedAt=now; self.captureSource="client-owner-buffer"
        if G.Inventory then G.Inventory:ObserveAuctions(self.rows,self.counts) end
        if q.stopRequested or q.index>table.getn(q.entries) then self:FinishCancellations(G:Text(q.stopRequested and "CANCEL_STOPPED" or "CANCEL_DONE")); return end
        if not self:RebindCancellations(snapshot) then self:FinishCancellations(G:Text("CANCEL_CHANGED")); return end
        self.status=string.format(G:Text("CANCEL_PROGRESS"),q.completed,table.getn(q.entries)); self:Notify(); return
    else q.after=nil end
    if snapshot and now-q.sentAt>=.5 and not self:SameCancelRows(snapshot,q.expected) and not removal then
        self:FinishCancellations(G:Text("CANCEL_CHANGED"),true); return
    end
    self:RefreshAfterCancellation(snapshot,removal,now)
    if self.cancelQueue==q and now-q.sentAt>15 then self:FinishCancellations(G:Text("CANCEL_TIMEOUT"),true) end
end
function T:FinishCancellations(reason,unknown)
    local q=self.cancelQueue; if not q then return end
    G.Work:Cancel(self.cancelTask); self.cancelTask=nil
    if self.action then self.action.status="Ambiguous"; self.action.outcome=reason; self.action.moneyAfter=G.Compat:Money(); unknown=true end
    self.lastCancellation=reason
    if self.action then self.lastCancellation=self.lastCancellation.." | "..tostring(self.action.cancelEvidence or "No response evidence") end
    self.action=nil; self.cancelQueue=nil; self.stale=unknown==true or self.snapshotRevision~=q.revision or q.completed==0
    self.cancelResult={completed=q.completed,total=table.getn(q.entries),unknown=unknown and 1 or 0}
    G.Auction:Release("action"); G.Auction.notBefore=(G.Auction:Now() or 0)+2
    self.status=string.format(G:Text("CANCEL_RESULT"),q.completed,table.getn(q.entries),unknown and 1 or 0).." | "..tostring(reason)
    self:Notify()
    if G.TradeUI then G.TradeUI:OwnedChanged() end
end
function T:StopCancellations()
    local q=self.cancelQueue; if not q then return end
    q.stopRequested=true
    if not self.action then self:FinishCancellations(G:Text("CANCEL_STOPPED"))
    else self.status=G:Text("CANCEL_STOP_WAIT"); self:Notify() end
end
