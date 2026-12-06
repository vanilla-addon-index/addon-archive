-- Receipt reconciliation never collects mail or creates cash. Sender rules are
-- owner-approved evidence, not cryptographic proof or an invoice API.
local G=Goblinomics
local F=G.Finance
local R={gains={},recent={},window=8}
G.Reconcile=R
function R:Store(create)
 if not F:Writable() then return nil,"Receipt storage unavailable" end
 local root=G.Storage.db.pendingReconciliation; local value=root.receipts
 if not value and create then value={version=1,sources={}}; root.receipts=value end
 if value~=nil and (type(value)~="table" or value.version~=1 or type(value.sources)~="table") then return nil,"Unsupported receipt rules preserved" end
 return value
end
function R:Profile()
 local id=G.Storage.identity; if not id then return nil end
 local version,build=G.Compat:SafeCall("GetBuildInfo")
 return id.key.."|"..tostring(version or "unknown").."|"..tostring(build or "unknown")
end
function R:ApproveSource(fingerprint,approved)
 if approved~=true or not G.Mail.open then return nil,"Review an open mailbox and confirm its genuine AH sender first" end
 local mail,why=G.Mail:Store(false); if not mail then return nil,why or "Observe the mailbox first" end
 local snap=mail.characters[G.Storage.identity.key]; local group=snap and snap.groups[fingerprint]
 if not group or not F:Text(group.sourceKey,512) then return nil,"This mailbox header does not expose a supported no-reply sender/stationery identity" end
 local store,reason=self:Store(true); if not store then return nil,reason end
 local profile=self:Profile(); local rules=store.sources[profile]
 if rules~=nil and not F:Array(rules,8) then return nil,"Unsupported sender rules preserved" end
 rules=rules or {}
 for _,rule in ipairs(rules) do if rule==group.sourceKey then return true end end
 if table.getn(rules)>=8 then return nil,"Sender rule capacity reached" end
 table.insert(rules,group.sourceKey); store.sources[profile]=rules
 F:Notify("AH receipt sender rule approved for this character/client. Sales still need invoice details or owner review."); self:Schedule(); return true
end
function R:ClearSources(approved)
 if approved~=true then return nil,"Explicit approval required" end
 local store,why=self:Store(false); if why then return nil,why end
 if store then store.sources[self:Profile()]=nil end; return true
end
function R:Trusted(event)
 if not F:Text(event.sourceKey,512) then return false end
 local store=self:Store(false); local rules=store and store.sources[self:Profile()]
 if not F:Array(rules,8) then return false end
 for _,value in ipairs(rules) do if value==event.sourceKey then return true end end
 return false
end
function R:Bags(before,after)
 local now=G.Auction:Now()
 if not before or not now or not after or not G.Storage.identity then return end
 local who=G.Storage.identity.key
 for key,q in pairs(after.totals) do
  local previous=before.totals[key] or 0
  if q>previous then
   local old=self.gains[key]
   if old and old.character==who and now>=old.at and now-old.at<=self.window then old.quantity=old.quantity+q-previous; old.at=now
   else self.gains[key]={quantity=q-previous,before=previous,at=now,character=who} end
  end
 end
 for key,gain in pairs(self.gains) do if now<gain.at or now-gain.at>self.window or gain.character~=who then self.gains[key]=nil end end
 self:Schedule()
end
function R:Mail(events)
 local now=G.Auction:Now(); if not now then return end
 for _,event in ipairs(events) do if table.getn(self.recent)<100 then table.insert(self.recent,{event=event,clock=now}) end end
 self:Schedule()
end
function R:Purchase(event,key,q,gain)
 local store,why=G.Trading:IntentStore(false); if why then return nil,why end
 local candidate; local matches=0; local now=G.Compat:Epoch()
 local ok,message=G.Archive:EachIntent(store,function(action)
  if type(action)=="table" and F:Text(action.id,64) and F:Int(action.amount) and action.amount>0 and action.character==event.character and action.operation=="buy" and action.itemKey==key and action.quantity==q
   and action.clientAccepted==true and not action.clientError and not action.callError and not action.receiptMailID
   and F:Int(action.createdAt) and F:Int(now) and now>=action.createdAt and now-action.createdAt<=30*86400 then
   local cash=action.cashID and G.Ledger:Find(action.cashID)
   if not cash then G.Ledger:Walk({},function(row) if row.reference==action.id and row.delta== -action.amount then cash=row; return false end end,true) end
   if cash and cash.character==event.character and cash.reference==action.id and cash.delta== -action.amount and cash.category=="auction_purchase" then candidate={action=action,cash=cash}; matches=matches+1 end
  end
 end)
 if not ok then return nil,message end
 if matches~=1 then return nil,"Purchase receipt is ambiguous or has no uniquely recorded controlled purchase" end
 local action,cash=candidate.action,candidate.cash
 local pool,problem=G.Inventory:Pool(key); if problem then return nil,problem end
 -- If pre-existing bags were never accounted, preserve them as unknown instead
 -- of turning an entire mixed stack into the one newly purchased lot.
 if not pool then pool={quantity=gain.before or 0,cost=0,unknownN=gain.before or 0,unknownD=1} end
 local added,reason=G.Inventory:Added(pool,q,action.amount); if not added then return nil,reason end
 local mail,mailWhy=G.Mail:Store(false); if not mail then return nil,mailWhy end
 local edit=G.Schema:CopyShallow(event); edit.status="receipt-matched"; edit.actionID=action.id; edit.cashID=cash.id
 edit.meaning="Approved AH sender + unique controlled purchase + exact variant/quantity collected + observed bag gain; existing cash reused"
 -- Validate both histories before the synchronous commit; no yield or game call.
 local costStore,costWhy=G.Inventory:Store(true); if not costStore then return nil,costWhy end
 if G.Archive:Count(costStore,"journal")>=G.Archive.maximum then return nil,"Cost audit capacity reached" end
 local applyMail,prepareWhy=G.Archive:Prepare(mail,"events",event.id,edit); if not applyMail then return nil,prepareWhy end
 local actionEdit=G.Schema:CopyShallow(action); actionEdit.receiptMailID=event.id; actionEdit.cashID=cash.id; actionEdit.status="ReceiptMatched"; actionEdit.receivedAt=G.Compat:Epoch()
 local applyAction
 if store.entries[action.id]==action then applyAction=function() for k,v in pairs(actionEdit) do action[k]=v end end
 else local problem; applyAction,problem=G.Archive:Prepare(store,"history",action.id,actionEdit); if not applyAction then return nil,problem end end
 local audit,auditWhy=G.Inventory:Commit({{character=event.character,key=key,pool=added}},"matched purchase receipt",event.id,{cashID=cash.id,actionID=action.id,quantity=q,source="Owner-approved AH sender and correlated receipt evidence"})
 if not audit then return nil,auditWhy end
 applyMail(); applyAction()
 gain.quantity=gain.quantity-q
 self.status="Purchase received: exact item cost recorded once; no new cash entry"; F:Notify(self.status); G.Trading:Notify(); return true
end
function R:Try(event)
 if event.status~="unresolved" or event.character~=G.Storage.identity.key or event.money~=0 or event.cod~=0 or not self:Trusted(event) then return end
 local lost={}; local n=0
 for key,before in pairs(event.items or {}) do
  local after=(event.remainingItems or {})[key] or 0
  if F:Int(before,100000000) and F:Int(after,before) and before>after then n=n+1; lost={key=key,quantity=before-after} end
 end
 if n~=1 or G.Compat:TooltipItemString(lost.key)~=lost.key then return end
 local gain=self.gains[lost.key]; local now=G.Auction:Now()
 if not gain or gain.character~=event.character or gain.quantity~=lost.quantity or not now or now<gain.at or now-gain.at>self.window then return end
 local ok,why=self:Purchase(event,lost.key,lost.quantity,gain)
 if not ok and why then self.status=why end
end
function R:Schedule()
 if self.task or table.getn(self.recent)==0 then return end
 self.task=G.Work:After(0.1,function()
  R.task=nil; local now=G.Auction:Now(); local keep={}
  for _,record in ipairs(R.recent) do
   if now and now>=record.clock and now-record.clock<=R.window then R:Try(record.event); if record.event.status=="unresolved" then table.insert(keep,record) end end
  end
  R.recent=keep
 end)
end
function R:Initialize()
 if self.initialized then return end; self.initialized=true
 G.Events:Subscribe("PLAYER_MONEY",function() R:Schedule() end)
 G.Events:Subscribe("PLAYER_LOGOUT",function() R.gains={}; R.recent={} end)
end
