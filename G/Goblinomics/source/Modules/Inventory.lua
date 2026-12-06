-- Observed custody is not an acquisition or a sale. Cost changes require explicit evidence.
local G=Goblinomics
local F=G.Finance
local A=G.Archive
local I={limit=2000}
G.Inventory=I
local function copy(t) local r={}; for k,v in pairs(t) do r[k]=v end; return r end
local function gcd(a,b) while b~=0 do a,b=b,math.mod(a,b) end; return a end
local function fraction(n,d)
 if not F:Int(n) or not F:Int(d) or d<1 then return nil end
 local g=gcd(n,d); return n/g,d/g
end
function I:Valid(p)
 return type(p)=="table" and F:Int(p.quantity,1000000) and F:Int(p.cost) and F:Int(p.unknownN) and F:Int(p.unknownD) and p.unknownD>0 and p.unknownN/p.unknownD<=p.quantity and (p.quantity>0 or p.cost==0) and (p.name==nil or F:Text(p.name,256))
end
function I:Store(create)
 if not F:Writable() then return nil,"Inventory storage is read-only or identity unavailable" end
 local store=G.Storage.db.costPools.weightedAverage
 if not store and create then store={version=1,model="weighted-average",characters={},journal={}}; G.Storage.db.costPools.weightedAverage=store end
 if not store then return nil end
 if type(store)~="table" or store.version~=1 or store.model~="weighted-average" or type(store.characters)~="table" or not A:Count(store,"journal") then return nil,"Unsupported cost records preserved" end
 local chunks,archiveReason=A:Chunks(store,"journal"); if not chunks then return nil,archiveReason end
 local cache=self.auditCache
 if not cache or cache.store~=store or not A:Unchanged(cache.manifest,chunks) then
  cache={store=store,ids={},refs={}}
  local archived={}; for _,chunk in ipairs(chunks) do local rows,why=A:Decode(chunk); if not rows then return nil,why end; for _,row in ipairs(rows) do table.insert(archived,row) end end
  local auditIDs,refs=cache.ids,cache.refs
  for _,event in ipairs(archived) do
  if type(event)~="table" or not F:Text(event.id,64) or not F:Text(event.reference,128) or not F:Text(event.kind,64) or not F:Array(event.changes,20) then return nil,"Malformed inventory audit preserved" end
  if auditIDs[event.id] or refs[event.reference] then return nil,"Duplicate inventory audit identity preserved" end; auditIDs[event.id]=true; refs[event.reference]=true
  for _,change in ipairs(event.changes) do if type(change)~="table" or not F:Text(change.character) or G.Compat:TooltipItemString(change.key)~=change.key or not self:Valid(change.after) or (change.before~=nil and not self:Valid(change.before)) then return nil,"Malformed cost audit preserved" end end
  if event.kind=="owner-confirmed sale" then
   local d=event.details; if type(d)~="table" or (d.name~=nil and not F:Text(d.name,256)) or not F:Int(d.net) or not F:Int(d.cost) or not F:Int(d.quantity,1000000) or not F:Int(d.unknownN) or not F:Int(d.unknownD) or d.unknownD<1 or not F:Text(d.cashID,64) or (d.profit~=nil and (not F:Signed(d.profit) or d.unknownN~=0 or d.profit~=d.net-d.cost)) then return nil,"Malformed sale accounting preserved" end
  end
  end
  cache.manifest=A:Manifest(chunks); self.auditCache=cache
 end
 local auditIDs=setmetatable({},{__index=cache.ids}); local refs=setmetatable({},{__index=cache.refs})
 for _,event in ipairs(store.journal) do
  if type(event)~="table" or not F:Text(event.id,64) or not F:Text(event.reference,128) or not F:Text(event.kind,64) or not F:Array(event.changes,20) then return nil,"Malformed inventory audit preserved" end
  if auditIDs[event.id] or refs[event.reference] then return nil,"Duplicate inventory audit identity preserved" end; auditIDs[event.id]=true; refs[event.reference]=true
  for _,change in ipairs(event.changes) do if type(change)~="table" or not F:Text(change.character) or G.Compat:TooltipItemString(change.key)~=change.key or not self:Valid(change.after) or (change.before~=nil and not self:Valid(change.before)) then return nil,"Malformed cost audit preserved" end end
  if event.kind=="owner-confirmed sale" then
   local d=event.details; if type(d)~="table" or (d.name~=nil and not F:Text(d.name,256)) or not F:Int(d.net) or not F:Int(d.cost) or not F:Int(d.quantity,1000000) or not F:Int(d.unknownN) or not F:Int(d.unknownD) or d.unknownD<1 or not F:Text(d.cashID,64) or (d.profit~=nil and (not F:Signed(d.profit) or d.unknownN~=0 or d.profit~=d.net-d.cost)) then return nil,"Malformed sale accounting preserved" end
  end
 end
 self.auditIDs=auditIDs; self.auditRefs=refs
 local count=0; local characters=0
 for character,pools in pairs(store.characters) do
  characters=characters+1
  if characters>100 or not F:Text(character) or type(pools)~="table" then return nil,"Malformed cost records preserved" end
  for key,pool in pairs(pools) do count=count+1; if count>self.limit or not G.Compat:TooltipItemString(key) or not self:Valid(pool) then return nil,"Malformed or excessive cost pools preserved" end end
 end
 A:Schedule(store,"journal")
 return store
end
function I:Pool(key,character)
 local store,why=self:Store(false); if why then return nil,why end
 local pools=store and store.characters[character or G.Storage.identity.key]
 return pools and pools[key]
end
function I:Commit(changes,kind,reference,details,reservedID)
 local store,why=self:Store(true); if not store then return nil,why end
 if not F:Text(reference,128) then return nil,"Explicit inventory evidence required" end
 if self.auditRefs[reference] then return nil,"Inventory evidence already applied" end
 if A:Count(store,"journal")>=A.maximum then return nil,"Cost audit capacity reached; records preserved" end
 local count=0; local characters=0; for _,pools in pairs(store.characters) do characters=characters+1; for _ in pairs(pools) do count=count+1 end end
 local addedCharacters={}
 for _,change in ipairs(changes) do
  if not F:Text(change.character) or G.Compat:TooltipItemString(change.key)~=change.key or not self:Valid(change.pool) then return nil,"Invalid cost change" end
  if not store.characters[change.character] then addedCharacters[change.character]=true end
  if not store.characters[change.character] or not store.characters[change.character][change.key] then count=count+1 end
 end
 for _ in pairs(addedCharacters) do characters=characters+1 end
 if characters>100 then return nil,"Cost character capacity reached" end
 if count>self.limit then return nil,"Cost pool capacity reached" end
 local id,reason=reservedID; if not id then id,reason=F:ID("stock:") end; if not id then return nil,reason end
 if self.auditIDs[id] then return nil,"Cost audit sequence collision; preserved" end
 local audit={id=id,kind=kind,reference=reference,at=G.Compat:Epoch(),changes={},details=details}
 for _,change in ipairs(changes) do
  local pools=store.characters[change.character] or {}; store.characters[change.character]=pools
  table.insert(audit.changes,{character=change.character,key=change.key,before=pools[change.key] and copy(pools[change.key]),after=copy(change.pool)})
  local saved=copy(change.pool)
  local snapshot=self:Snapshot("bags",change.character); local meta=snapshot and snapshot.items[change.key]
  if meta and F:Text(meta.name,256) then saved.name=meta.name elseif pools[change.key] then saved.name=pools[change.key].name end
  pools[change.key]=saved
 end
 table.insert(store.journal,audit); A:Schedule(store,"journal"); self.revision=(self.revision or 0)+1; F:Notify("Inventory accounting updated; cash is unchanged"); return audit
end
function I:Added(pool,quantity,cost)
 if not F:Int(quantity,1000000) or quantity<1 or (cost~=nil and not F:Int(cost)) then return nil,"Invalid acquisition quantity or total cost" end
 local p=pool and copy(pool) or {quantity=0,cost=0,unknownN=0,unknownD=1}
 if not self:Valid(p) or p.quantity+quantity>1000000 then return nil,"Unsupported pool quantity" end
 p.quantity=p.quantity+quantity
 if cost==nil then local add=quantity*p.unknownD; if not F:Int(add) or not F:Add(p.unknownN,add) then return nil,"Unknown-cost precision limit reached" end; p.unknownN=p.unknownN+add
 else p.cost=F:Add(p.cost,cost); if not p.cost then return nil,"Cost exceeds exact money range" end end
 p.unknownN,p.unknownD=fraction(p.unknownN,p.unknownD); return p
end
function I:Removed(pool,quantity)
 if not self:Valid(pool) or not F:Int(quantity,pool.quantity) or quantity<1 then return nil,"Quantity exceeds accounted stock" end
 local left=pool.quantity-quantity; local p=copy(pool); local cost=F:Allocate(pool.cost,quantity,pool.quantity)
 local g=gcd(quantity,pool.quantity); local n=pool.unknownN*(quantity/g); local d=pool.unknownD*(pool.quantity/g)
 if not F:Int(n) or not F:Int(d) then return nil,"Unknown-cost precision limit reached; reconcile pool first" end
 n,d=fraction(n,d)
 local unknownLeftN=pool.unknownN*left; local unknownLeftD=pool.unknownD*pool.quantity
 if not F:Int(unknownLeftN) or not F:Int(unknownLeftD) then return nil,"Unknown-cost precision limit reached" end
 p.quantity=left; p.cost=pool.cost-cost; p.unknownN,p.unknownD=fraction(unknownLeftN,unknownLeftD)
 return p,{quantity=quantity,cost=cost,unknownN=n,unknownD=d}
end
function I:Observe(location)
 if not F:Writable() then return nil,"Inventory identity unavailable" end
 local rows,why
 if location=="bags" then rows,why=G.Posting:Inventory()
 elseif location=="bank" and self.bankOpen then
  rows={}
  for _,bag in ipairs({-1,5,6,7,8,9,10}) do
   local n=G.Compat:SafeCall("GetContainerNumSlots",bag)
   if not F:Int(n,100) then return nil,"Bank API data unavailable" end
   for slot=1,n do local row,reason=G.Posting:Bag(bag,slot); if reason then return nil,reason end; if row then table.insert(rows,row) end end
  end
 else return nil,"Location must be observed while open" end
 if not rows then self.status=why; return nil,why end
 local totals={}; local items={}
 for _,row in ipairs(rows) do
  totals[row.itemKey]=(totals[row.itemKey] or 0)+row.quantity
  items[row.itemKey]={name=row.name,texture=row.texture,quality=row.quality}
 end
 local root=G.Storage.db.inventorySnapshots; local old=root[G.Storage.identity.key]
 if old~=nil and (type(old)~="table" or old.version~=1) then return nil,"Unsupported snapshot preserved" end
 local count=0; for _ in pairs(root) do count=count+1 end; if not old and count>=100 then return nil,"Character snapshot capacity reached" end
 old=old or {version=1}; root[G.Storage.identity.key]=old
 local previous=old[location]
 old[location]={at=G.Compat:Epoch(),items=items,totals=totals,source="Native observed slots",complete=true}
 if location=="bags" and G.Reconcile then G.Reconcile:Bags(previous,old[location]) end
 self.status="Inventory observed; unrecorded acquisition costs remain unknown"; F:Notify(self.status); return old[location]
end
function I:ObserveAuctions(rows,counts)
 if not F:Writable() or type(rows)~="table" or type(counts)~="table" then return nil,"Owner inventory unavailable" end
 local totals,items={},{}; local complete=counts.batch==counts.total
 for _,row in ipairs(rows) do
  if row.saleStatus==0 and G.Compat:TooltipItemString(row.itemKey)==row.itemKey and F:Int(row.quantity,100000) and row.quantity>0 then
   totals[row.itemKey]=(totals[row.itemKey] or 0)+row.quantity; items[row.itemKey]={name=row.name,texture=row.texture,quality=row.quality}
  elseif row.saleStatus~=1 then complete=false end
 end
 local root=G.Storage.db.inventorySnapshots; local old=root[G.Storage.identity.key]
 if old~=nil and (type(old)~="table" or old.version~=1) then return nil,"Unsupported inventory snapshot preserved" end
 if not old then local n=0; for _ in pairs(root) do n=n+1 end; if n>=100 then return nil,"Inventory character capacity reached" end end
 old=old or {version=1}; root[G.Storage.identity.key]=old
 old.auction={at=G.Compat:Epoch(),items=items,totals=totals,source="Last observed native owner list; disappearance is not sale evidence",complete=complete}
 F:Notify("Active auction inventory observed; quantities are custody, not sales or new purchases"); return old.auction
end
function I:Snapshot(location,character)
 local db=G.Storage.db; local identity=G.Storage.identity
 local who=character or identity and identity.key
 if location=="mail" then
  local root=db and db.pendingReconciliation.mail; local saved=type(root)=="table" and type(root.characters)=="table" and root.characters[who]
  if type(saved)~="table" or type(saved.groups)~="table" then return nil end
  local snapshot={at=saved.at,totals={},items={},complete=false,source="Last observed mail attachments"}
  for _,group in pairs(saved.groups) do
   if type(group)~="table" or type(group.items)~="table" then return nil end
   for key,q in pairs(group.items) do if not F:Text(key,1024) or not F:Int(q,100000000) then return nil end; snapshot.totals[key]=(snapshot.totals[key] or 0)+q; snapshot.items[key]={name=string.sub(key,1,5)=="name:" and string.sub(key,6) or key} end
  end
  return snapshot
 end
 local record=db and db.inventorySnapshots[who]
 local snapshot=type(record)=="table" and record.version==1 and record[location or "bags"]
 if type(snapshot)=="table" and type(snapshot.totals)=="table" and type(snapshot.items)=="table" then return snapshot end
end
function I:SetOpening(key,totalCost,approved,expectedQuantity)
 if approved~=true or (totalCost~=nil and not F:Int(totalCost)) then return nil,"Confirm the opening basis explicitly" end
 local snapshot,why=self:Observe("bags"); if not snapshot then return nil,why end
 local q=snapshot.totals[key]; if not q or q<1 then return nil,"Choose an observed bag item" end
 if expectedQuantity~=nil and q~=expectedQuantity then return nil,"Bag quantity changed; reopen the opening-basis review" end
 local p={quantity=q,cost=totalCost or 0,unknownN=totalCost==nil and q or 0,unknownD=1}
 local ref,reason=F:ID("opening:"); if not ref then return nil,reason end
 return self:Commit({{character=G.Storage.identity.key,key=key,pool=p}},"owner opening balance",ref,{bagsOnly=true,warning="Opening quantity excludes bank, mail and AH; replace only after explicit review"})
end
function I:Acquire(key,q,cost,reference,approved)
 if not approved then return nil,"Confirm actual receipt and consideration explicitly" end
 local pool,why=self:Pool(key); if why then return nil,why end
 local p,reason=self:Added(pool,q,cost); if not p then return nil,reason end
 return self:Commit({{character=G.Storage.identity.key,key=key,pool=p}},"owner-confirmed acquisition",reference)
end
function I:Sale(key,q,net,cashID,approved,gross,returnedDeposit)
 if not approved or not F:Int(net) then return nil,"Confirm net proceeds excluding returned deposits" end
 local cash,why=G.Ledger:Find(cashID); if not cash then return nil,why end
 if cash.character~=G.Storage.identity.key or cash.delta<net or cash.delta<=0 or (cash.category~="uncategorized" and cash.category~="auction_sale") then return nil,"Choose matching positive cash on this character" end
 local permitted,blocked=G.Ledger:CanExplain(cash); if not permitted then return nil,blocked end
 returnedDeposit=returnedDeposit or 0
 if not F:Int(returnedDeposit) or returnedDeposit>cash.delta-net or (gross~=nil and (not F:Int(gross) or gross<net)) then return nil,"Gross, net and returned deposit do not reconcile" end
 local pool,reason=self:Pool(key); if reason then return nil,reason end
 if not pool then pool={quantity=q,cost=0,unknownN=q,unknownD=1}
 elseif pool.quantity<q then local added,why=self:Added(pool,q-pool.quantity,nil); if not added then return nil,why end; pool=added end
 local p,used=self:Removed(pool,q); if not p then return nil,used end
 local details={key=key,name=pool.name,quantity=q,net=net,cost=used.cost,unknownN=used.unknownN,unknownD=used.unknownD,cashID=cashID,gross=gross,returnedDeposit=returnedDeposit,profit=used.unknownN==0 and net-used.cost or nil}
 local id,idWhy=F:ID("stock:"); if not id then return nil,idWhy end
 local parts={}; if net>0 then table.insert(parts,{category="auction_sale",amount=net}) end
 if returnedDeposit>0 then table.insert(parts,{category="auction_deposit_return",amount=returnedDeposit}) end
 local rest=cash.delta-net-returnedDeposit; if rest>0 then table.insert(parts,{category="uncategorized",amount=rest}) end
 local applyCash,applyWhy=G.Ledger:AllocationPlan(cashID,parts,id); if not applyCash then return nil,applyWhy end
 local audit,message=self:Commit({{character=G.Storage.identity.key,key=key,pool=p}},"owner-confirmed sale",cashID,details,id)
 if audit then
  applyCash()
  if gross~=nil then
   local memoryKey=G.Pricing:MemoryKey(G.Market:Scope(),key,q); local memory=G.Storage.db.personalPriceHistory[memoryKey]
   if memory and not G.Pricing:ValidMemory(memory) then audit.memoryWarning="Unsupported price memory preserved"
   else
    local count=0; for _ in pairs(G.Storage.db.personalPriceHistory) do count=count+1 end
    if memory or count<10000 then
     memory=memory or {version=1,entries={}}; G.Storage.db.personalPriceHistory[memoryKey]=memory
     memory.sold={total=gross,quantity=q,at=G.Compat:Epoch(),kind="owner-confirmed gross sale",source=audit.id}
    else audit.memoryWarning="Personal price capacity reached" end
   end
  end
 end
 return audit,message
end
function I:Transfer(key,q,target,reference,approved)
 if not approved or not F:Text(target) or target==G.Storage.identity.key then return nil,"Explicit distinct destination character required" end
 local character=G.Storage.db.characters[target]; if type(character)~="table" or character.realm~=G.Storage.identity.realm or character.faction~=G.Storage.identity.faction then return nil,"Destination must be an observed character in this realm/faction" end
 local old,why=self:Pool(key); if not old then return nil,why or "Source cost unknown" end
 local left,used=self:Removed(old,q); if not left then return nil,used end
 local dest,reason=self:Pool(key,target); if reason then return nil,reason end
 dest=dest or {quantity=0,cost=0,unknownN=0,unknownD=1}
 local n=dest.unknownN*used.unknownD+used.unknownN*dest.unknownD; local d=dest.unknownD*used.unknownD
 if not F:Int(n) or not F:Int(d) or not F:Add(dest.cost,used.cost) then return nil,"Transfer precision limit" end
 local added=copy(dest); added.quantity=dest.quantity+q; added.cost=dest.cost+used.cost; added.unknownN,added.unknownD=fraction(n,d)
 return self:Commit({{character=G.Storage.identity.key,key=key,pool=left},{character=target,key=key,pool=added}},"owner-confirmed custody transfer",reference)
end
function I:Cost(key,quantity)
 local p,why=self:Pool(key); if not p then return nil,why or "Acquisition cost unknown" end
 if p.unknownN~=0 then return nil,"Pool contains unknown acquisition cost" end
 if not F:Int(quantity,p.quantity) or quantity<1 then return nil,"Quantity exceeds accounted stock" end
 return F:Allocate(p.cost,quantity,p.quantity)
end
function I:Valuation(location,character)
 local snap=self:Snapshot(location,character); if not snap then return nil,"Location not observed" end
 local store,why=self:Store(false); if why then return nil,why end
 local pools=store and store.characters[character or G.Storage.identity.key] or {}
 local result={vendor=0,vendorUnknown=0,market=0,marketUnknown=0,pricedBasis=0,unrealizedGross=0,unrealizedUnknown=0,at=snap.at,location=location or "bags"}
 for key,q in pairs(snap.totals) do
  local _,_,id=string.find(key,"^item:(%d+)"); local vendor=id and G.Vendor:Lookup(tonumber(id)); local value=vendor and vendor*q
  if value and F:Int(value) and F:Add(result.vendor,value) then result.vendor=result.vendor+value else result.vendorUnknown=result.vendorUnknown+q end
  local newest
  for _,entry in ipairs(G.Market.index) do if entry.itemKey==key and entry.latest and entry.latest.low and (not newest or (entry.latest.at or 0)>(newest.latest.at or 0)) then newest=entry end end
  local low=newest and G.Pricing:Value(newest.latest.low); local estimate=low and math.floor(low*q)
  if estimate and F:Int(estimate) and F:Add(result.market,estimate) then result.market=result.market+estimate else result.marketUnknown=result.marketUnknown+q end
  local pool=pools and pools[key]; local cost=pool and pool.unknownN==0 and pool.quantity>=q and F:Allocate(pool.cost,q,pool.quantity)
  if cost and estimate and F:Signed(estimate-cost) and F:Add(result.unrealizedGross,estimate-cost) and F:Add(result.pricedBasis,cost) then result.pricedBasis=result.pricedBasis+cost; result.unrealizedGross=result.unrealizedGross+estimate-cost else result.unrealizedUnknown=result.unrealizedUnknown+q end
 end
 return result
end
function I:Craft(inputs,outputKey,outputQuantity,reference,approved)
 if approved~=true or not F:Array(inputs,10) or not F:Int(outputQuantity,1000000) or outputQuantity<1 or G.Compat:TooltipItemString(outputKey)~=outputKey then return nil,"Confirm actual consumed ingredients and received output" end
 local consumed={}; for _,input in ipairs(inputs) do
  if type(input)~="table" or G.Compat:TooltipItemString(input.key)~=input.key or not F:Int(input.quantity,1000000) or input.quantity<1 then return nil,"Invalid crafting ingredient" end
  consumed[input.key]=(consumed[input.key] or 0)+input.quantity
 end
 if next(consumed)==nil then return nil,"At least one actual ingredient is required" end
 local changes={}; local staged={}; local cost=0; local unresolved=false
 for key,quantity in pairs(consumed) do
  local old,why=self:Pool(key); if why then return nil,why end
  old=old or {quantity=quantity,cost=0,unknownN=quantity,unknownD=1}
  local left,used=self:Removed(old,quantity); if not left then return nil,used end
  cost=F:Add(cost,used.cost); if not cost then return nil,"Crafting cost exceeds exact range" end
  if used.unknownN>0 then unresolved=true end
  staged[key]=left
 end
 local previous,why=self:Pool(outputKey); if why then return nil,why end
 previous=staged[outputKey] or previous
 local newCost=cost; if unresolved then newCost=nil end
 local output,reason=self:Added(previous,outputQuantity,newCost); if not output then return nil,reason end
 if unresolved then output.cost=F:Add(output.cost,cost); if not output.cost then return nil,"Crafting cost exceeds exact range" end end
 staged[outputKey]=output
 for key,pool in pairs(staged) do table.insert(changes,{character=G.Storage.identity.key,key=key,pool=pool}) end
 return self:Commit(changes,"owner-confirmed crafting",reference,{knownInputCost=cost,unknownInputs=unresolved,output=outputKey,outputQuantity=outputQuantity})
end
function I:Capital(character)
 local store,why=self:Store(false); if why then return nil,why end
 local pools=store and store.characters[character or G.Storage.identity.key] or {}
 local cost=0; local unknown=0
 for _,pool in pairs(pools or {}) do cost=F:Add(cost,pool.cost); if not cost then return nil,"Capital exceeds exact range" end; if pool.unknownN>0 then unknown=unknown+1 end end
 return cost,unknown
end
function I:Results(options)
 local store,why=self:Store(false); if why then return nil,why end
 local allowed={}; local ok,reason=G.Ledger:Walk(options,function(row) allowed[row.id]=true end); if not ok then return nil,reason end
 local rows={}; local total=0; local unknown=0
 for _,event in ipairs(A:List(store,"journal",true) or {}) do
  if event.kind=="owner-confirmed sale" and type(event.details)=="table" and allowed[event.details.cashID] then
   local row=copy(event.details); row.id=event.id; row.at=event.at; table.insert(rows,row)
   if row.profit==nil then unknown=unknown+1 else total=F:Add(total,row.profit); if total==nil then return nil,"Profit report exceeds exact range" end end
  end
 end
 return rows,total,unknown
end
function I:Receive(key,quantity,cashID,approved)
 if approved~=true then return nil,"Confirm actual received item quantity" end
 local cash,why=G.Ledger:Find(cashID); if not cash then return nil,why end
 if cash.character~=G.Storage.identity.key or cash.delta>=0 or (cash.category~="uncategorized" and cash.category~="auction_purchase") then return nil,"Choose the actual purchase cash outflow on this character" end
 local allowed,reason=G.Ledger:CanExplain(cash); if not allowed then return nil,reason end
 local pool,problem=self:Pool(key); if problem then return nil,problem end
 local p,addedWhy=self:Added(pool,quantity,-cash.delta); if not p then return nil,addedWhy end
 local id,idWhy=F:ID("stock:"); if not id then return nil,idWhy end
 local applyCash,applyWhy=G.Ledger:ClassificationPlan(cash.id,"auction_purchase",id); if not applyCash then return nil,applyWhy end
 local result,message=self:Commit({{character=G.Storage.identity.key,key=key,pool=p}},"owner-confirmed acquisition",cash.id,nil,id)
 if result then applyCash() end
 return result,message
end
function I:Schedule()
 if self.task then return end
 self.task=G.Work:After(0.3,function() I.task=nil; I:Observe("bags"); if I.bankOpen then I:Observe("bank") end end)
end
function I:Initialize()
 if self.initialized then return end; self.initialized=true
 G.Events:Subscribe("BAG_UPDATE",function() I:Schedule() end)
 G.Events:Subscribe("PLAYER_ENTERING_WORLD",function() I:Schedule() end)
 G.Events:Subscribe("BANKFRAME_OPENED",function() I.bankOpen=true; I:Schedule() end)
 G.Events:Subscribe("BANKFRAME_CLOSED",function() I.bankOpen=false end)
 self:Schedule()
end
