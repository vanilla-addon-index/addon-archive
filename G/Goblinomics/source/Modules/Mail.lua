-- Read-only mail observations. Indices are positions; groups retain multiplicity.
local G=Goblinomics
local F=G.Finance
local A=G.Archive
local M={}
G.Mail=M
local categories={mail=true,auction_sale=true,refund=true,transfer=true,auction_purchase=true}
local function packed(...) return arg end
local function key(s) return string.len(s)..":"..s end
function M:Store(create)
 if not F:Writable() then return nil,"Mail accounting storage unavailable" end
 local root=G.Storage.db.pendingReconciliation
 local store=root.mail
 if not store and create then store={version=1,characters={},events={}}; root.mail=store end
 if not store then return nil end
 if type(store)~="table" or store.version~=1 or type(store.characters)~="table" or not A:Count(store,"events") then return nil,"Unsupported mail reconciliation preserved" end
 local chunks,reason=A:Chunks(store,"events"); if not chunks then return nil,reason end
 local cache=self.auditCache
 if not cache or cache.store~=store or not A:Unchanged(cache.manifest,chunks) then
  cache={store=store,ids={}}
  local eventIDs=cache.ids
  for _,chunk in ipairs(chunks) do
   local rows,why=A:Decode(chunk); if not rows then return nil,why end
   for _,event in ipairs(rows) do
  if type(event)~="table" or not F:Text(event.id,64) or not F:Text(event.character) or not F:Int(event.money) or not F:Int(event.cod) or not F:Int(event.count,1000) or not F:Int(event.beforeCount,1000) or not F:Int(event.afterCount,1000) or not F:Text(event.meaning,256) or not F:Text(event.sender,128) or not F:Text(event.subject,256) or (event.status~="unresolved" and event.status~="owner-matched" and event.status~="receipt-matched") then return nil,"Malformed mail records preserved" end
  if eventIDs[event.id] then return nil,"Duplicate mailbox event identity preserved" end; eventIDs[event.id]=true
   end
  end
  cache.manifest=A:Manifest(chunks); self.auditCache=cache
 end
 local eventIDs=setmetatable({},{__index=cache.ids})
 for _,event in ipairs(store.events) do
  if type(event)~="table" or not F:Text(event.id,64) or not F:Text(event.character) or not F:Int(event.money) or not F:Int(event.cod) or not F:Int(event.count,1000) or not F:Int(event.beforeCount,1000) or not F:Int(event.afterCount,1000) or not F:Text(event.meaning,256) or not F:Text(event.sender,128) or not F:Text(event.subject,256) or (event.status~="unresolved" and event.status~="owner-matched" and event.status~="receipt-matched") then return nil,"Malformed mail records preserved" end
  if eventIDs[event.id] then return nil,"Duplicate mailbox event identity preserved" end; eventIDs[event.id]=true
 end
 self.eventIDs=eventIDs
 local characters=0
 for who,snapshot in pairs(store.characters) do
  characters=characters+1
  if characters>100 or not F:Text(who) or type(snapshot)~="table" or type(snapshot.groups)~="table" then return nil,"Malformed mailbox snapshot preserved" end
  local groups=0
  for fingerprint,group in pairs(snapshot.groups) do
   groups=groups+1
   if groups>1000 or not F:Text(fingerprint,512) or type(group)~="table" or not F:Int(group.money) or not F:Int(group.cod) or not F:Int(group.count,1000) or not F:Text(group.sender,128) or not F:Text(group.subject,256) or type(group.items)~="table" then return nil,"Malformed mailbox group preserved" end
  end
 end
 A:Schedule(store,"events")
 return store
end
function M:Read(index)
 local fn=G.globals.GetInboxHeaderInfo
 if type(fn)~="function" then return nil,"Mailbox header API unavailable" end
 local values=packed(pcall(fn,index))
 local ok,package,stationery,sender,subject,money,cod,days,hasItem,wasRead=unpack(values)
 local canReply=values[13]; local sourceKey
 if values.n>=13 and (canReply==nil or canReply==false or canReply==0) and (type(stationery)=="string" or F:Int(stationery)) and F:Text(sender or "",128) then sourceKey=key(sender)..key(tostring(stationery)) end
 if not ok or not F:Text(sender or "",128) or not F:Text(subject or "",256) or not F:Int(money) or not F:Int(cod) then return nil,"Mailbox headers are incomplete; prior observation preserved" end
 local name,count,itemKey
 if hasItem and hasItem~=0 then
  if type(G.globals.GetInboxItem)~="function" then return nil,"Mail attachment API unavailable" end
  local yes,n,texture,q=pcall(G.globals.GetInboxItem,index)
  if not yes or not F:Text(n or "",256) or not F:Int(q,100000) or q<1 then return nil,"Mail attachment data incomplete" end
  name=n; count=q
  if type(G.globals.GetInboxItemLink)=="function" then local good,link=pcall(G.globals.GetInboxItemLink,index); if good then itemKey=G.Compat:TooltipItemString(link) end end
 end
 return {sourceKey=sourceKey,fingerprint=key(sender)..key(subject),sender=sender,subject=subject,money=money,cod=cod,itemName=name,itemKey=itemKey,quantity=count or 0}
end
function M:Begin()
 if not self.open or self.task then self.dirty=true; return end
 local n=G.Compat:SafeCall("GetInboxNumItems")
 if not F:Int(n,1000) then self.status="Mailbox count unavailable; previous observation retained"; F:Notify(self.status); return end
 self.batch={count=n,index=1,groups={},at=G.Compat:Epoch(),character=G.Storage.identity and G.Storage.identity.key}; self.dirty=false
 self:Schedule()
end
function M:Schedule()
 if self.task then return end
 self.task=G.Work:After(0,function() M.task=nil; M:Step() end)
end
function M:Step()
 local b=self.batch
 if not b or not self.open or not G.Storage.identity or b.character~=G.Storage.identity.key then self.batch=nil; return end
 for i=1,25 do
  if b.index>b.count then break end
  local row,why=self:Read(b.index)
  if not row then self.batch=nil; self.status=why; F:Notify(why); return end
  local group=b.groups[row.fingerprint]
  if not group then group={sender=row.sender,subject=row.subject,count=0,money=0,cod=0,items={},sourceKey=row.sourceKey}
  elseif group.sourceKey~=row.sourceKey then group.sourceKey=nil end
  group.count=group.count+1; group.money=F:Add(group.money,row.money); group.cod=F:Add(group.cod,row.cod)
  if not group.money or not group.cod then self.batch=nil; self.status="Mailbox money exceeds exact range"; F:Notify(self.status); return end
  if row.itemName then local ik=row.itemKey or "name:"..row.itemName; group.items[ik]=(group.items[ik] or 0)+row.quantity end
  b.groups[row.fingerprint]=group; b.index=b.index+1
 end
 if b.index<=b.count then self:Schedule(); return end
 local n=G.Compat:SafeCall("GetInboxNumItems")
 self.batch=nil
 if self.dirty or n~=b.count then self:Begin(); return end
 self:Commit(b)
end
function M:Commit(b)
 local store,why=self:Store(true); if not store then self.status=why; F:Notify(why); return end
 local old=store.characters[b.character]
 if old~=nil and (type(old)~="table" or type(old.groups)~="table") then self.status="Unsupported mailbox snapshot preserved"; F:Notify(self.status); return end
 if not old then local characters=0; for _ in pairs(store.characters) do characters=characters+1 end; if characters>=100 then self.status="Mailbox character capacity reached"; F:Notify(self.status); return end end
 local changes={}
 if old then for fingerprint,group in pairs(old.groups) do
  if type(group)~="table" or not F:Int(group.money) or not F:Int(group.cod) or not F:Int(group.count,1000) then self.status="Malformed mailbox snapshot preserved"; F:Notify(self.status); return end
  local after=b.groups[fingerprint] or {money=0,cod=0,count=0,items={}}
  local money=math.max(0,group.money-after.money); local cod=math.max(0,group.cod-after.cod)
  local lostItems=false; for item,q in pairs(group.items or {}) do if not F:Int(q,100000000) then self.status="Malformed mail attachment snapshot preserved"; return end; if q>(after.items[item] or 0) then lostItems=true end end
  if money>0 or cod>0 or after.count<group.count or lostItems then table.insert(changes,{fingerprint=fingerprint,money=money,cod=cod,count=math.max(0,group.count-after.count),beforeCount=group.count,afterCount=after.count,subject=group.subject,sender=group.sender,sourceKey=group.sourceKey,items=group.items,remainingItems=after.items}) end
 end end
 local seq=G.Storage.db.meta.nextLocalSequence; if not F:Int(seq,F.maximum-table.getn(changes)-1) then self.status="Mail event sequence unavailable; previous observation retained"; F:Notify(self.status); return end
 if A:Count(store,"events")+table.getn(changes)>A.maximum then self.status="Mail reconciliation capacity reached; previous records retained"; F:Notify(self.status); return end
 local ids=setmetatable({},{__index=self.eventIDs})
 local staged={}
 for _,change in ipairs(changes) do
  local id,reason=F:ID("mail:"); if not id then self.status=reason; F:Notify(reason); return end
  if ids[id] then self.status="Mail event sequence collision; previous records retained"; F:Notify(self.status); return end; ids[id]=true
  change.id=id; change.character=b.character; change.at=b.at; change.status="unresolved"; change.meaning="Mailbox changed; collection, return or sale not proven"
  table.insert(staged,change)
 end
 for _,event in ipairs(staged) do table.insert(store.events,event) end
 A:Schedule(store,"events")
 store.characters[b.character]={at=b.at,groups=b.groups,count=b.count,source="Read-only native mailbox; multiplicity retained"}
 if G.Reconcile then G.Reconcile:Mail(staged) end
 self.status=string.format("Mailbox observed: %d mails; %d changes need explanation",b.count,table.getn(changes)); F:Notify(self.status)
end
function M:Events()
 local store,why=self:Store(false); if why then return nil,why end
 local rows={}; local ok,message=A:Each(store,"events",function(e) if e.character==G.Storage.identity.key then table.insert(rows,e) end end,true); if not ok then return nil,message end; return rows
end
function M:Cash(row)
 -- Deliberately no classification from header disappearance or a cash event alone.
 self.lastCashID=row.id
end
function M:Match(eventID,cashID,category,approved)
 if approved~=true or not categories[category] then return nil,"Explicit mail explanation required" end
 local events,why=self:Events(); if not events then return nil,why end
 local event; for _,candidate in ipairs(events) do if candidate.id==eventID then event=candidate end end
 if not event or event.status~="unresolved" then return nil,"Choose an unresolved mailbox change" end
 local cash,reason=G.Ledger:Find(cashID); if not cash then return nil,reason end
 if cash.character~=G.Storage.identity.key or cash.reference or (cash.category~="uncategorized" and cash.category~="mail") then return nil,"Choose unexplained cash on this character" end
 if cash.delta~=event.money and cash.delta~= -event.cod then return nil,"Cash and mailbox change amounts differ; keep unresolved" end
 local applyCash,message=G.Ledger:ClassificationPlan(cashID,category,event.id); if not applyCash then return nil,message end
 local edit=G.Schema:CopyShallow(event); edit.status="owner-matched"; edit.cashID=cashID; edit.category=category; edit.explanation="Explicit owner match; item cost, gross, cut and returned deposit remain separate"
 local store=self:Store(false); local applyEvent,problem=A:Prepare(store,"events",event.id,edit); if not applyEvent then return nil,problem end
 applyCash(); applyEvent()
 F:Notify("Mail explained using existing cash; income was not added again"); return true
end
function M:Receivable()
 local store,why=self:Store(false); if why then return nil,why end
 local snap=store and store.characters[G.Storage.identity.key]; if not snap then return nil,"Mailbox not observed" end
 local total=0; for _,g in pairs(snap.groups) do if not F:Int(g.money) then return nil,"Unsupported mail snapshot" end; total=F:Add(total,g.money); if not total then return nil,"Mailbox total exceeds exact range" end end
 return total,snap.at
end
function M:Initialize()
 if self.initialized then return end; self.initialized=true
 G.Events:Subscribe("MAIL_SHOW",function() M.open=true; M:Begin() end)
 G.Events:Subscribe("MAIL_INBOX_UPDATE",function() if M.open then M:Begin() end end)
 G.Events:Subscribe("MAIL_CLOSED",function() M.open=false; M.batch=nil; G.Work:Cancel(M.task); M.task=nil end)
end
