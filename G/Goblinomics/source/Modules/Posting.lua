-- Independent posting queue. Exactly one StartAuction per approved entry.
local G=Goblinomics
local P={draft={},index=1,state="Idle",status="Select a bag item to prepare an auction",durations={120,480,1440},maxQueue=100}
G.Posting=P
local function api(name,...) local fn=G.globals[name]; if type(fn)~="function" then return false end; return pcall(fn,unpack(arg)) end
function P:Notify()
 if G.Status then G.Status:Record("Sell",self.status) end
 if G.SellUI and G.SellUI.frame then local ok,why=pcall(G.SellUI.Refresh,G.SellUI); if not ok then G:ReportError("sell display",why) end end
end
function P:Key(link) return G.Compat:TooltipItemString(link) end
function P:Bag(bag,slot)
 local ok,texture,count,locked,quality=api("GetContainerItemInfo",bag,slot)
 local yes,link=api("GetContainerItemLink",bag,slot)
 if not ok or not yes then return nil,"Bag API unavailable" end
 if not link then return nil end
 local key=self:Key(link)
 if locked~=nil and locked~=false and locked~=true and locked~=0 and locked~=1 then return nil,"Unsupported bag lock state" end
 if not key or not G.Auction:Integer(count,100000) or count<1 or type(texture)~="string" then return nil,"Item data not ready" end
 local _,_,name=string.find(link,"%[([^%]]+)%]")
 return {bag=bag,slot=slot,itemKey=key,rawLink=link,name=name or key,quantity=count,locked=locked==true or locked==1,quality=quality,texture=texture}
end
function P:Inventory()
 local rows={}
 for bag=0,4 do
  local ok,count=api("GetContainerNumSlots",bag)
  if not ok or not G.Auction:Integer(count,100) then return nil,"Bag slots unavailable" end
  for slot=1,count do
   local row,why=self:Bag(bag,slot); if why then return nil,why end
   if row then table.insert(rows,row) end
  end
 end
 return rows
end
function P:Total(key)
 local rows,why=self:Inventory(); if not rows then return nil,why end
 local n=0; for _,row in ipairs(rows) do if row.itemKey==key then n=n+row.quantity end end
 return n
end
function P:Cursor()
 local ok,value=api("CursorHasItem")
 if not ok or (value~=nil and value~=false and value~=true and value~=0 and value~=1) then return nil,"Cursor state unavailable" end
 return value==true or value==1
end
function P:SellSlot()
 local ok,name,texture,count,quality,usable,vendor,maxStack,link=api("GetAuctionSellItemInfo")
 if not ok then return nil,"Sell slot unavailable" end
 if not name then return false end
 if not G.Auction:Integer(count,100000) or count<1 then return nil,"Sell slot data not ready" end
 return {name=name,texture=texture,quantity=count,quality=quality,itemKey=self:Key(link)}
end
function P:Store(create)
 if G.Storage.readOnly or not G.Storage.db then return nil,"Storage is read-only" end
 local value=G.Storage.db.intents.posting
 if value==nil and create then value={version=1,entries={}}; G.Storage.db.intents.posting=value end
 if value~=nil and (type(value)~="table" or value.version~=1 or type(value.entries)~="table") then return nil,"Unknown posting journal preserved" end
 return value
end
function P:Unresolved()
 local store,why=self:Store(false); if why then return true,why end
 local identity=G.Storage.identity
 local visited=0
 if store then for id,record in pairs(store.entries) do
  visited=visited+1; if visited>500 then return true,"Oversized posting journal preserved" end
  if type(record)~="table" then return true,"Invalid posting journal preserved" end
  if identity and record.character==identity.key and (record.status=="Preparing" or record.status=="Submitted" or record.status=="Ambiguous") then return record end
 end end
 return nil
end
function P:Busy() return self.active==true end
function P:Add(source,size,number,bid,buyout,duration,strategy,stackExplicit)
 if self.active or self.stage then return nil,"Finish the current queue or return its staged item" end
 if self.state=="Paused" and self.queue then return nil,"Resume or clear the paused queue before adding new entries" end
 if type(source)~="table" then return nil,"Select a bag item" end
 local options,optionWhy=G.Pricing:Options({strategy=strategy or "Smart Pricing"}); if not options then return nil,optionWhy end
 local current,why=self:Bag(source.bag,source.slot)
 if not current or current.locked or current.itemKey~=source.itemKey or current.quantity~=source.quantity then return nil,why or "Bag stack changed or is locked; refresh bags" end
 if not G.Auction:Integer(size,100000) or not G.Auction:Integer(number,100) or not G.Auction:Integer(bid,2147483647) or not G.Auction:Integer(buyout,2147483647) then return nil,"Enter whole, nonnegative amounts" end
 if size<1 or number<1 or bid<1 or (buyout>0 and buyout<bid) or not self.durations[duration] then return nil,"Check stack size, count, bid, buyout and duration" end
 if table.getn(self.draft)+number>self.maxQueue then return nil,"Queue limit: 100 auctions" end
 local reserved=0
 for _,entry in ipairs(self.draft) do if entry.source.bag==source.bag and entry.source.slot==source.slot then
  if entry.source.itemKey~=source.itemKey or entry.source.quantity~=source.quantity then return nil,"Queued bag stack changed" end
  reserved=reserved+entry.quantity
 end end
 if size*number+reserved>source.quantity then return nil,"Not enough items in this bag stack; choose another stack for additional entries" end
 for i=1,number do
  table.insert(self.draft,{source=G.Schema:CopyShallow(source),quantity=size,expectedCount=source.quantity-reserved-(i-1)*size,bid=bid,buyout=buyout,duration=duration,strategy=options.strategy,stackExplicit=stackExplicit~=false})
 end
 self.preview=nil; self.status="Added to queue; review prices and deposit budget before posting"; self:Notify(); return true
end
function P:Clear()
 if self.active or self.stage then return nil,"Stop the queue and return the staged item first" end
 self.draft={}; self.queue=nil; self.preview=nil; self.lastProgress=nil; self.state="Idle"; self.spent=0; self.status="Queue cleared; posted records retained"; self:Notify(); return true
end
function P:Quote(source,size,options,sameCohortOnly)
 if not G.Market:Scope() or not G.Auction:Integer(size,100000) or size<1 then return {reason="Choose a valid stack size after character identity is ready",warnings={}} end
 if G.Market.scope and G.Market.scope~=G.Market:Scope() then return {reason="Prepare prices for the current market first",warnings={}} end
 local checked=G.Pricing:Options(options); local strategy=checked and checked.strategy
 local now=G.Compat:Epoch(); local maximum=not sameCohortOnly and self:ItemShape(source.itemKey)
 local scalable=maximum and maximum>1 and size<=maximum
 local entry,best,freshEntry,superseded
 for _,candidate in ipairs(G.Market.index) do
  if candidate.itemKey==source.itemKey and (candidate.quantity==size or (scalable and candidate.quantity<=maximum)) then
   local latest=candidate.latest; local sample=latest and latest.sample
   local age=latest and G:IsFinite(latest.at) and G:IsFinite(now) and now-latest.at
   local current=not G.Market.store or not G.Market.store.currentFull or (G.Market.store.currentItems and G.Market.store.currentItems[candidate.itemKey.."/stack:"..candidate.quantity]) or (latest and G:IsFinite(latest.at) and G:IsFinite(G.Market.store.currentFullAt) and latest.at>G.Market.store.currentFullAt)
   if candidate.quantity==size then entry=candidate; superseded=not current end
   if checked and current and age and age>=0 and age<=checked.staleSeconds and sample and (sample.count or 0)>0 then
    local point=(strategy=="Undercut" or (strategy=="Smart Pricing" and not sample.isolatedLow)) and sample.low or sample.robust
    local value=G.Pricing:Value(point)
    if value and (not best or value<best or (value==best and candidate.quantity==size)) then freshEntry=candidate; best=value end
   end
  end
 end
 if freshEntry and strategy~="Last Price" and strategy~="Fixed Price" and strategy~="Market Value" and strategy~="Profit Margin" then entry=freshEntry; superseded=false end
 local key=G.Pricing:MemoryKey(G.Market:Scope(),source.itemKey,size)
 local memory=G.Storage.db and G.Storage.db.personalPriceHistory[key] or {}
 if type(memory)~="table" then memory={} end
 local latest=not superseded and entry and entry.latest or {}
 return G.Pricing:Recommend({options=options,fee=G.Deals and G.Deals:PricingFees(),cost=G.Inventory and G.Inventory:Cost(source.itemKey,size),quantity=size,cohortQuantity=entry and entry.quantity or size,scaleStackable=scalable,sample=latest.sample,at=latest.at,now=now,days=entry and entry.days or {},manual=memory.manual,listed=memory.listed,partial=latest.partial,unknownSellers=latest.unknownSellers,chargeCaveat=true})
end
function P:Preview(budget)
 if self.active or self.stage then return nil,"A posting queue or staged item already exists" end
 if table.getn(self.draft)==0 then return nil,"Add at least one auction" end
 if not G.Auction:Integer(budget,2147483647) then return nil,"Enter a maximum total deposit budget" end
 local unresolved,why=self:Unresolved(); if unresolved then return nil,why or "Review the unresolved posting in My auctions first" end
 local blocker=G.Trading:PostingBlocker(); if blocker then return nil,blocker end
 local seen={}; local warnings={}
 for _,entry in ipairs(self.draft) do
  local source=entry.source; local key=source.bag..":"..source.slot
  if not seen[key] then
   local current=self:Bag(source.bag,source.slot)
   if not current or current.locked or current.itemKey~=source.itemKey or current.quantity~=source.quantity then return nil,"Inventory changed; clear and rebuild the queue" end
   seen[key]=true
  end
  local _,_,id=string.find(source.itemKey,"^item:(%d+)"); local vendor=G.Vendor:Lookup(tonumber(id))
  if vendor and (entry.buyout>0 and entry.buyout or entry.bid)<vendor*entry.quantity then table.insert(warnings,"Below static vendor value: "..source.name) end
  for _,cohort in ipairs(G.Market.index) do
   if cohort.itemKey==source.itemKey and cohort.quantity==entry.quantity and cohort.latest then
    local at=cohort.latest.at; local now=G.Compat:Epoch()
    if G:IsFinite(at) and G:IsFinite(now) and now-at>86400 then table.insert(warnings,"Stale observed market price: "..source.name) end
    local comparable=G.Pricing:Total(cohort.latest.median,entry.quantity)
    if comparable and entry.buyout>0 and (entry.buyout<comparable/4 or entry.buyout>comparable*4) then table.insert(warnings,"Large difference from observed median: "..source.name) end
    break
   end
  end
 end
 self.preview={entries=G.Schema:CopyTree(self.draft),budget=budget,at=G.Auction:Now(),character=G.Storage.identity and G.Storage.identity.key,warnings=warnings}
 self.status="Review complete queue. Deposits are measured per staged stack and must fit your total budget. AH cut/profit remain unknown."
 self:Notify(); return self.preview
end
function P:Approve()
 local preview=self.preview
 if not preview then return nil,"Review the queue first" end
 if not G.Scan.opened then return nil,"Open the Auction House" end
 if not G.Storage.identity or preview.character~=G.Storage.identity.key then return nil,"Character context changed; review again" end
 local now=G.Auction:Now()
 if not now or not preview.at or now-preview.at>60 or now<preview.at then self.preview=nil; return nil,"Preview expired; review again" end
 local unresolved,why=self:Unresolved(); if unresolved then return nil,why or "Resolve the previous posting first" end
 local blocker=G.Trading:PostingBlocker(); if blocker then return nil,blocker end
 for _,name in ipairs({"GetContainerNumSlots","GetContainerItemInfo","GetContainerItemLink","CursorHasItem","GetAuctionSellItemInfo","PickupContainerItem","SplitContainerItem","ClickAuctionSellItemButton","CalculateAuctionDeposit","StartAuction","GetOwnerAuctionItems"}) do
  if type(G.globals[name])~="function" then return nil,"Missing posting API: "..name end
 end
 local cursor,reason=self:Cursor(); if cursor==nil or cursor then return nil,reason or "Put down the cursor item first" end
 local slot,slotReason=self:SellSlot(); if slot==nil or slot then return nil,slotReason or "Clear the native sell slot first" end
 local store,errorMessage=self:Store(true); if not store then return nil,errorMessage end
 local kept,keepWhy=G.Archive:RetainIntents(store,500,table.getn(preview.entries)); if not kept then return nil,keepWhy end
 local count=0; for _ in pairs(store.entries) do count=count+1 end
 if count+table.getn(preview.entries)>500 then return nil,"Posting journal capacity reached; existing intents preserved" end
 if not G.Storage.identity then return nil,"Waiting for character identity" end
 local preferences=G.Storage.db.pricePreferences.posting
 if preferences==nil then preferences={version=1,items={}}; G.Storage.db.pricePreferences.posting=preferences end
 if type(preferences)~="table" or preferences.version~=1 or type(preferences.items)~="table" then return nil,"Unknown posting preferences preserved" end
 local remembered={}
 for _,entry in ipairs(preview.entries) do
  local key=G.Pricing:MemoryKey(G.Market:Scope(),entry.source.itemKey,entry.quantity)
  local itemKey=G.Pricing:MemoryKey(G.Market:Scope(),entry.source.itemKey,1)
  local count=0; for _ in pairs(preferences.items) do count=count+1 end
  if preferences.items[itemKey]==nil and count>=1000 then return nil,"Posting preference capacity reached" end
  preferences.items[itemKey]={stack=entry.quantity,stackExplicit=entry.stackExplicit==true,duration=entry.duration,strategy=entry.strategy,at=G.Compat:Epoch()}
  local current=G.Storage.db.pricePreferences[key] or G.Storage.db.pricePreferences.defaults
  local options=G.Pricing:Options(current)
  if options then options.strategy=entry.strategy; G.Storage.db.pricePreferences[key]=options end
  local price=entry.buyout>0 and entry.buyout or entry.bid
  local signature=key..":"..price
  if not remembered[signature] then
   local ok,reason=G.Pricing:SaveManual(key,price,entry.quantity,true,preview.warnings)
   if not ok then return nil,reason end
   remembered[signature]=true
  end
 end
 local acquired,leaseWhy=G.Auction:Acquire("posting"); if not acquired then return nil,leaseWhy end
 self.lastClientError=nil; self.lastStageCheck=nil
 self.ownerRequests=0; self.lastProgress=nil; self.queue=G.Schema:CopyTree(preview.entries); self.budget=preview.budget; self.spent=0; self.index=1; self.active=true; self.pauseRequested=false; self.cancelRequested=false; self.lastNow=now; self.character=G.Storage.identity.key; self.intent=nil
 self.preview=nil; self.draft={}; self:LoadOwner(); return true
end
function P:Progress()
 if not self.queue then return self.lastProgress end
 local value={total=table.getn(self.queue),posted=0,unknown=0}
 for _,entry in ipairs(self.queue) do if entry.result=="Posted" then value.posted=value.posted+1 elseif entry.result=="Unknown" then value.unknown=value.unknown+1 end end
 value.remaining=value.total-value.posted; return value
end
function P:ProgressText()
 local value=self:Progress(); if not value then return "" end
 return string.format(G:Text("SELL_QUEUE_PROGRESS"),value.posted,value.total,value.remaining,value.unknown)
end
function P:LoadOwner()
 local warm=G.Trading.ownerReady==true; local now=G.Auction:Now()
 self.phase=warm and "owner" or "ownerThrottle"; self.state="Posting"; self.waitStarted=now; self.ownerRead=nil
 self.ownerReady=warm; self.ownerReadyAt=warm and now or nil; self.ownerSentAt=nil; self.ownerRequestPending=false
 self.signal=false; self.ownerChanged=false
 self.status=warm and "Checking the current owner list locally before the next stack" or "Loading your auctions once for this Auction House visit"
 self:Schedule(); self:Notify()
end
function P:SameOwner(a,b)
 return a and b and a.count==b.count and a.matching==b.matching and a.revision==b.revision and a.signature==b.signature
end
function P:Owner(entry)
 local revision=self.ownerRevision or 0
 local ok,batch,total=api("GetNumAuctionItems","owner")
 if not ok or not G.Auction:Integer(batch,1000) or not G.Auction:Integer(total,1000000) then return nil,"Owner-auction counts unavailable for posting confirmation" end
 local matching=0; local rows={}
 for index=1,batch do
  local yes,name,texture,quantity,quality,usable,level,bid,increment,buyout,current,high,owner,sale=api("GetAuctionItemInfo","owner",index)
  local linked,link=api("GetAuctionItemLink","owner",index)
  if not yes or not linked or not self:Key(link) or not G.Auction:Integer(quantity,100000) or not G.Auction:Integer(bid) or not G.Auction:Integer(buyout) then return nil,"Owner-auction data not ready" end
  table.insert(rows,self:Key(link).."/"..quantity.."/"..bid.."/"..buyout.."/"..tostring(sale))
  if self:Key(link)==entry.source.itemKey and quantity==entry.quantity and bid==entry.bid and buyout==entry.buyout and (sale==nil or sale==0) then matching=matching+1 end
 end
 local after,n,t=api("GetNumAuctionItems","owner")
 if not after or n~=batch or t~=total or revision~=(self.ownerRevision or 0) then return nil,"Owner-auction buffer changed" end
 return {count=batch,reportedTotal=total,matching=matching,revision=revision,signature=table.concat(rows,";")}
end
function P:Journal(entry)
 local store,why=self:Store(true); if not store then return nil,why end
 local sequence=G.Storage.db.meta.nextLocalSequence
 if not G.Auction:Integer(sequence,9007199254740990) then return nil,"Invalid action sequence" end
 local id="post:"..sequence
 if G.Archive:IntentID(store,id) then return nil,"Posting ID collision preserved" end
 local r={version=1,id=id,character=G.Storage.identity.key,itemKey=entry.source.itemKey,bag=entry.source.bag,slot=entry.source.slot,
  quantity=entry.quantity,bid=entry.bid,buyout=entry.buyout,duration=entry.duration,createdAt=G.Compat:Epoch(),status="Preparing"}
 G.Storage.db.meta.nextLocalSequence=sequence+1; store.entries[id]=r; self.intent=r; return r
end
function P:Pickup(bag,slot) return api("PickupContainerItem",bag,slot) end
function P:GeneralBag(bag)
 if bag==0 then return true,"backpack" end
 local ok,_,family=api("GetContainerNumFreeSlots",bag)
 if ok and G.Auction:Integer(family) then return family==0,"family="..family end
 local yes,inventorySlot=api("ContainerIDToInventoryID",bag)
 if not yes or not G.Auction:Integer(inventorySlot,100) then return false,"bag inventory slot unavailable" end
 local linked,link=api("GetInventoryItemLink","player",inventorySlot)
 local key=linked and self:Key(link)
 if not key then return false,"equipped bag item code unavailable" end
 -- Vanilla item metadata expects an item code, not a colored chat hyperlink.
 local maximum,kind,subkind=self:ItemShape(key)
 if not kind or not subkind then return false,"bag item metadata unavailable" end
 -- Read localized native class/subclass labels, never English bag names.
 local got,list=pcall(function() return {G.globals.GetAuctionItemClasses()} end)
 local subs,ordinary=api("GetAuctionItemSubClasses",3)
 if not got or type(list[3])~="string" or not subs or type(ordinary)~="string" then return false,"bag classification unavailable" end
 if kind~=list[3] or subkind~=ordinary then return false,"specialized bag metadata" end
 return true,"native ordinary-bag metadata"
end
function P:EmptySlot(bag,slot)
 local yes,link=api("GetContainerItemLink",bag,slot)
 local read,texture=api("GetContainerItemInfo",bag,slot)
 return yes and read and not link and not texture
end
function P:EmptySplitSlot()
 local checked={}; local unknown=false
 for bag=0,4 do
  local general,reason=self:GeneralBag(bag)
  local ok,count=api("GetContainerNumSlots",bag)
  local valid=ok and G.Auction:Integer(count,100)
  table.insert(checked,"bag "..bag..": "..(valid and tostring(count) or "unknown").." slots, "..reason)
  if valid and count>0 and not general and reason~="specialized bag metadata" and string.sub(reason,1,7)~="family=" then unknown=true end
  if general and valid then
   for slot=1,count do if self:EmptySlot(bag,slot) then
    self.lastSplitSpace=table.concat(checked,"; ").."; selected bag "..bag.." slot "..slot
    self.splitSpaceReason=nil; return {bag=bag,slot=slot}
   end end
  end
 end
 self.lastSplitSpace=table.concat(checked,"; ").."; no verified empty regular-bag slot"
 self.splitSpaceReason=unknown and "Could not identify all equipped bags; see the split bag check in Report for testing" or "Free one slot in a regular bag to prepare a smaller auction stack"
end
function P:PlaceStack(entry,bag,slot)
 if not self.active or not G.Scan.opened or G.Auction.lease~="posting" then return nil,"Auction context changed before pickup" end
 if not self:Pickup(bag,slot) then return nil,"Could not pick up the approved bag stack; check cursor before continuing" end
 if not self.active or not G.Scan.opened then return nil,"Auction context changed during pickup; inspect the cursor" end
 if self:Cursor()~=true then return nil,"Pickup did not produce the expected cursor item" end
 if not api("ClickAuctionSellItemButton") then return nil,"Could not place the approved stack in the sell slot" end
 if not self.active or not G.Scan.opened then return nil,"Auction context changed during placement" end
 self.phase="staged"; self.stagedAt=G.Auction:Now(); self.status="Validating staged stack and its deposit"; return true
end
function P:Stage(entry,expectedOwner)
 if not G.BetaAccess:Require() then return nil,G.BetaAccess:Message() end
 local source,why=self:Bag(entry.source.bag,entry.source.slot)
 if not source or source.locked or source.itemKey~=entry.source.itemKey or source.quantity~=entry.expectedCount then return nil,why or "Bag slot, identity, lock or quantity changed" end
 local cursor,reason=self:Cursor(); local slot,slotReason=self:SellSlot()
 if cursor==nil or cursor or slot==nil or slot then return nil,reason or slotReason or "Cursor/sell slot is occupied" end
 local before,ownerWhy=self:Owner(entry); if not before then return nil,ownerWhy or "Owner-auction snapshot unavailable" end
 if expectedOwner and not self:SameOwner(before,expectedOwner) then return nil,"Owner-auction list changed before pickup; current stack was not submitted" end
 local total,totalWhy=self:Total(source.itemKey); if not total then return nil,totalWhy end
 local splitSlot
 if source.quantity>entry.quantity then
  splitSlot=self:EmptySplitSlot()
  if not splitSlot then return nil,self.splitSpaceReason end
 end
 if not self.active or not G.Scan.opened or G.Auction.lease~="posting" then return nil,"Auction context changed before pickup" end
 local intent,journalWhy=self:Journal(entry); if not intent then return nil,journalWhy end
 self.ownerBefore=before; self.inventoryBefore=total; self.stage=entry
 if not splitSlot then return self:PlaceStack(entry,source.bag,source.slot) end
 -- Vanilla's sell slot can reference the entire original bag stack even if
 -- only part is on the cursor. Materialize the approved split in a real bag
 -- slot, wait for exact bag evidence, then pick up that whole prepared stack.
 self.splitTarget=splitSlot; self.splitAt=G.Auction:Now(); self.phase="split"
 if not api("SplitContainerItem",source.bag,source.slot,entry.quantity) then return nil,"Could not split the approved stack; inspect your cursor" end
 if not self.active or not G.Scan.opened or self:Cursor()~=true then return nil,"Stack split interrupted; inspect your cursor and bags" end
 if not self:EmptySlot(splitSlot.bag,splitSlot.slot) then return nil,"The prepared bag slot became occupied; inspect your cursor" end
 if not self:Pickup(splitSlot.bag,splitSlot.slot) then return nil,"Could not place the split in your bag; inspect your cursor" end
 self.status="Preparing the exact auction stack in your bags"; return true
end
function P:SlotMatches(entry,returning)
 local slot,why=self:SellSlot(); local cursor,reason=self:Cursor()
 local function bounded(value) return string.sub(string.gsub(tostring(value),"[%c]"," "),1,160) end
 local source=entry.source
 self.lastStageCheck="expected key="..bounded(source.itemKey)..", count="..bounded(entry.quantity)..", name="..bounded(source.name)..", texture="..bounded(source.texture)..", quality="..bounded(source.quality).."; observed key="..bounded(slot and slot.itemKey)..", count="..bounded(slot and slot.quantity)..", name="..bounded(slot and slot.name)..", texture="..bounded(slot and slot.texture)..", quality="..bounded(slot and slot.quality)..", cursor="..bounded(cursor)
 if slot==nil or cursor==nil then return nil,why or reason end
 if not slot then return nil,"Sell slot is empty; no auction submitted" end
 if cursor then return nil,"Cursor is occupied; no auction submitted" end
 if slot.quantity~=entry.quantity and not (returning and slot.itemKey==source.itemKey and slot.quantity==entry.expectedCount) then return nil,"Staged stack quantity changed; no auction submitted" end
 if slot.itemKey and slot.itemKey~=source.itemKey then return nil,"Staged variant changed; posting stopped" end
 if slot.name~=source.name then return nil,"Staged item name changed; no auction submitted" end
 -- MPQ texture paths are case-insensitive. Bag quality is unavailable (-1/nil)
 -- on some 1.12 clients; a verified full item key is stronger identity evidence.
 local function texture(value) return type(value)=="string" and string.lower(string.gsub(value,"/","\\")) end
 if not texture(slot.texture) or texture(slot.texture)~=texture(source.texture) then return nil,"Staged item icon changed; no auction submitted" end
 if not slot.itemKey and G.Auction:Integer(slot.quality,6) and G.Auction:Integer(source.quality,6) and slot.quality~=source.quality then return nil,"Staged item quality changed; no auction submitted" end
 return true
end
function P:RefreshStageState()
 -- AH closure can clear the native slot after AUCTION_HOUSE_CLOSED fires.
 -- This only releases obsolete local custody; journal outcomes stay untouched.
 if not self.active and self.stage and self:Cursor()==false and self:SellSlot()==false then self.stage=nil; return true end
end
function P:Submit(entry)
 if not G.BetaAccess:Require() then return nil,G.BetaAccess:Message() end
 if not G.Scan.opened or G.Auction.lease~="posting" or G.Storage.readOnly then return nil,"Auction context changed" end
 local matches,why=self:SlotMatches(entry); if not matches then return nil,why end
 local source,sourceWhy=self:Bag(entry.source.bag,entry.source.slot)
 local remaining=entry.expectedCount-entry.quantity
 if sourceWhy or (source and (source.itemKey~=entry.source.itemKey or (source.quantity~=remaining and source.quantity~=entry.expectedCount))) or (not source and remaining>0) then return nil,"Source bag stack changed after staging" end
 local total=self:Total(entry.source.itemKey)
 if total~=self.inventoryBefore and total~=self.inventoryBefore-entry.quantity then return nil,"Inventory changed after staging" end
 local ok,deposit=api("CalculateAuctionDeposit",self.durations[entry.duration])
 if ok and deposit==nil then return nil,"Waiting for the staged stack deposit",true end
 if not ok or not G.Auction:Integer(deposit,2147483647) then return nil,"Deposit is unknown; no auction submitted" end
 local money=G.Compat:Money()
 if not money or money<deposit or self.spent+deposit>self.budget then return nil,"Deposit exceeds available money or your approved queue budget" end
 local baseline=self:Owner(entry)
 if not self:SameOwner(baseline,self.ownerBefore) then return nil,"Owner auctions changed before submission; review again" end
 local store=self:Store(false)
 if not self.active or not G.Scan.opened or G.Auction.lease~="posting" or not store or not self.intent or store.entries[self.intent.id]~=self.intent or not G.Storage.identity or self.character~=G.Storage.identity.key then return nil,"Posting context or journal changed before submission" end
 self.intent.deposit=deposit; self.intent.status="Submitted"; self.intent.submittedAt=G.Compat:Epoch(); self.intent.moneyBefore=money
 self.phase="submitted"; self.submittedAt=G.Auction:Now(); self.signal=false; self.ownerChanged=false
 -- Persist intent and arm listeners before the sole value-moving call.
 local called,callError=pcall(G.globals.StartAuction,entry.bid,entry.buyout,self.durations[entry.duration])
 if not called then
  if type(callError)=="string" then self.lastClientError=string.sub(callError,1,256) end
  self.intent.callError=true; self:Stop("StartAuction raised an error; submission outcome is unknown",true); return true end
 if not self.active then return true end
 self.status="Submitted once; waiting for auction, item and server evidence"; return true
end
function P:Remember(entry)
 local key=G.Pricing:MemoryKey(G.Market:Scope(),entry.source.itemKey,entry.quantity)
 local memory=G.Storage.db.personalPriceHistory[key]
 if memory~=nil and not G.Pricing:ValidMemory(memory) then self.intent.memoryWarning="Unknown price memory preserved"; return end
 if not memory then memory={version=1,entries={}}; G.Storage.db.personalPriceHistory[key]=memory end
 -- Bid-only postings are not a buyout-price observation.
 if entry.buyout>0 then memory.listed={total=entry.buyout,quantity=entry.quantity,at=G.Compat:Epoch(),kind="listed",source=self.intent.id} end
end
function P:Check(entry)
 local slot=self:SellSlot(); local cursor=self:Cursor(); local after=self:Owner(entry); local total=self:Total(entry.source.itemKey)
 if self.active and self.signal and self.ownerChanged and slot==false and cursor==false and after and after.count==self.ownerBefore.count+1 and after.matching==self.ownerBefore.matching+1 and total==self.inventoryBefore-entry.quantity then
  entry.result="Posted"; self.intent.status="Posted"; self.intent.custody="auction"; self.intent.confirmedAt=G.Compat:Epoch(); self.intent.evidence="Exact server-start message, matching owner-row/count increase, empty sell slot and matching bag delta; no server token"
  if G.Ledger and G.Compat:Money() and self.intent.moneyBefore-G.Compat:Money()==self.intent.deposit then
   G.Ledger:Observe(); if self.intent.deposit>0 then G.Ledger:Claim(-self.intent.deposit,"auction_deposit",self.intent.id) end
  end
  self.spent=self.spent+self.intent.deposit; self:Remember(entry); self.stage=nil; self.intent=nil; self.index=self.index+1
  if self.cancelRequested then self:Stop("Queue canceled after the submitted auction settled",false); self.queue=nil
  elseif self.index>table.getn(self.queue) then self:Stop("Posting queue complete; confirmed listings are not confirmed sales",false)
  elseif self.pauseRequested then self.active=false; self.state="Paused"; self.status="Paused after confirmed stack"; G.Auction:Release("posting")
  else self:LoadOwner() end
  self:Notify(); return true
 end
 return false
end
function P:Schedule()
 if self.task or not self.active then return end
 self.task=G.Work:After(0.1,function()
  P.task=nil; if not P.active then return end
  local ok,why=pcall(P.Step,P)
  if not ok then G:ReportError("posting queue",why); P:Stop("Posting component error; verify item and auction state",P.phase=="submitted") end
  P:Schedule(); P:Notify()
 end)
 if not self.task then self:Stop("Posting work queue unavailable",self.phase=="submitted") end
end
function P:Step()
 local now=G.Auction:Now(); if not now or (self.lastNow and now<self.lastNow) or not G.Scan.opened or not G.Storage.identity or self.character~=G.Storage.identity.key or G.Auction.lease~="posting" then self:Stop("Auction House or posting context closed",self.phase=="submitted"); return end
 self.lastNow=now
 local entry=self.queue[self.index]; if not entry then self:Stop("Queue complete",false); return end
 if self.phase=="ownerThrottle" then
  if G.Trading.ownerReady then
   self.phase="owner"; self.ownerReady=true; self.ownerReadyAt=now; self.ownerRead=nil
   self.status="Checking the current owner list locally before the next stack"; return
  end
  if now-self.waitStarted>120 then self:Stop("Auction permission wait timed out before the current stack",false); return end
  local permitted=G.Auction:Permitted(); if not permitted then return end
  self.phase="owner"; self.ownerSentAt=now; self.ownerRequestPending=true; self.ownerRequests=(self.ownerRequests or 0)+1
  if not api("GetOwnerAuctionItems",0) then self:Stop("Initial owner-list load failed; current stack was not submitted",false) end
 elseif self.phase=="owner" then
  if self.ownerReady then
   local baseline,why=self:Owner(entry)
   local expired=now-(self.ownerReadyAt or self.ownerSentAt or self.waitStarted)>3
   if not baseline then
    self.ownerRead=nil
    if expired then self:Stop(why,false) else self.status="Waiting for your auction item data" end
   elseif not self:SameOwner(baseline,self.ownerRead) then
    self.ownerRead=baseline
    if expired then self:Stop("Owner-auction list did not settle; current stack was not submitted",false) end
   else local ok,reason=self:Stage(entry,baseline); if not ok then self:Stop(reason,false) end end
  elseif self.ownerSentAt and now-self.ownerSentAt>15 then self:Stop("Initial owner-list load timed out; current stack was not submitted",false) end
 elseif self.phase=="split" then
  local source,sourceWhy=self:Bag(entry.source.bag,entry.source.slot)
  local prepared,preparedWhy=self:Bag(self.splitTarget.bag,self.splitTarget.slot)
  local ready=not sourceWhy and not preparedWhy and source and not source.locked and source.itemKey==entry.source.itemKey and source.quantity==entry.expectedCount-entry.quantity
   and prepared and not prepared.locked and prepared.itemKey==entry.source.itemKey and prepared.quantity==entry.quantity and self:Cursor()==false and self:SellSlot()==false and self:Total(entry.source.itemKey)==self.inventoryBefore
  if ready then
   if not self:SameOwner(self:Owner(entry),self.ownerBefore) then self:Stop("Owner auctions changed while preparing the stack; no auction submitted",false); return end
   local ok,reason=self:PlaceStack(entry,self.splitTarget.bag,self.splitTarget.slot); if not ok then self:Stop(reason,false) end
  elseif now-self.splitAt>3 then self:Stop("Could not verify the split stack in your bags; no auction submitted",false) end
 elseif self.phase=="staged" then
  if self.pauseRequested then self:Stop("Stopped before submission; return the staged item",false); return end
  local valid,why=self:SlotMatches(entry)
  if valid then
   local ok,reason,waiting=self:Submit(entry)
   if not ok then
    if waiting and now-self.stagedAt<=3 then self.status=reason else self:Stop(reason,false) end
   end
  elseif now-self.stagedAt>3 then self:Stop(why,false) end
 elseif self.phase=="submitted" then
  if self:Check(entry) then return end
  if now-self.submittedAt>15 then self:Stop("Posting response is ambiguous; no retry or next auction",true) end
 end
end
function P:Stop(reason,ambiguous)
 if self.intent and (self.intent.status=="Submitted" or self.intent.status=="Ambiguous") then ambiguous=true end
 if self.queue then
  for i=self.index,table.getn(self.queue) do if self.queue[i].result~="Posted" then self.queue[i].result=(i==self.index and ambiguous) and "Unknown" or "Not submitted" end end
 end
 G.Work:Cancel(self.task); self.task=nil; self.active=false; self.preview=nil
 if self.intent then
  self.intent.status=ambiguous and "Ambiguous" or "StoppedBeforeSubmission"; self.intent.outcome=reason
 end
 self.lastProgress=self:Progress(); self.state=ambiguous and "Needs review" or "Stopped"; self.status=reason..(self.lastProgress and (" | "..self:ProgressText()) or ""); G.Auction:Release("posting")
 if ambiguous then G.Auction.notBefore=(G.Auction:Now() or 0)+2
 elseif self.ownerRequestPending then G.Auction.notBefore=(G.Auction:Now() or 0)+17 end
 self:Notify()
end
function P:Pause()
 if not self.active then return nil,"No running posting queue" end
 if self.phase=="split" then
  self:Stop("Paused while preparing a bag stack; review your bags and create a fresh queue",false)
  self.queue=nil; self:RefreshStageState(); return true
 end
 self.pauseRequested=true
 if self.phase~="submitted" then self:Stop(self.stage and "Paused before submission; return the staged item before resuming" or "Paused before the next auction; resume only the remaining approved entries",false); self.state="Paused" end
 self:Notify(); return true
end
function P:Resume()
 if self.active or self.stage or self.state~="Paused" or not self.queue or not self.queue[self.index] then return nil,"No resumable queue; return the staged item first" end
 if self:Unresolved() then return nil,"Review the unresolved posting first" end
 local blocker=G.Trading:PostingBlocker(); if blocker then return nil,blocker end
 if not G.Scan.opened then return nil,"Open the Auction House" end
 local ok,why=G.Auction:Acquire("posting"); if not ok then return nil,why end
 self.active=true; self.pauseRequested=false; self.lastNow=G.Auction:Now(); self:LoadOwner(); return true
end
function P:Cancel()
 if not self.active then self:Stop("Queue stopped; return any staged item before rebuilding",false); return true end
 if self.phase=="submitted" then self.pauseRequested=true; self.cancelRequested=true; self.status="Stopping after this submitted auction settles"; return true end
 self:Stop("Queue canceled before submission; return any staged item",false); self.queue=nil; return true
end
function P:ReturnItem()
 if self.intent and self.intent.status=="Ambiguous" and self.submittedAt and (G.Auction:Now() or 0)-self.submittedAt<15 then return nil,"Wait for the submission response window before returning or reviewing" end
 if self.active then return nil,"Pause or cancel the posting queue first" end
 local cursor,why=self:Cursor(); if cursor==nil or cursor then return nil,why or "Put down the cursor item first" end
 local slot=self:SellSlot()
 if slot==false then self.stage=nil; return true end
 if not self.stage or not self:SlotMatches(self.stage,true) then return nil,"Sell slot was changed; return that item manually" end
 if type(G.globals.ClearCursor)~="function" then return nil,"Return the staged item manually" end
 -- Explicit owner click; only the stack staged by this queue can be returned.
 if not api("ClickAuctionSellItemButton") then return nil,"Could not pick up the staged item" end
 if self:Cursor()~=true then return nil,"Check the native sell slot" end
 if not api("ClearCursor") or self:Cursor()~=false or self:SellSlot()~=false then return nil,"Item return unverified; inspect your cursor and bags" end
 self.stage=nil; self:Notify(); return true
end
function P:Review(id)
 if self.submittedAt and (G.Auction:Now() or 0)-self.submittedAt<15 then return nil,"Wait for the submission response window before reviewing" end
 if self.active or self.stage then return nil,"Wait for posting to stop and return any staged item" end
 local store=self:Store(false); local record=store and store.entries[id]
 if not record or record.character~=G.Storage.identity.key then return nil,"Select this character's unresolved posting" end
 record.status="ReviewedUnknown"; record.reviewedAt=G.Compat:Epoch(); record.reviewMeaning="Acknowledged uncertainty; no success or sale inferred"
 self.intent=nil; self.queue=nil; self.state="Idle"; self.status="Unknown posting acknowledged. Refresh My auctions before making a new queue."; self:Notify(); return true
end
function P:Initialize()
 if self.initialized then return end; self.initialized=true
 G.Events:Subscribe("AUCTION_OWNED_LIST_UPDATE",function() P.ownerRevision=(P.ownerRevision or 0)+1; if P.active then if P.phase=="owner" then P.ownerReady=true; P.ownerRequestPending=false; P.ownerReadyAt=P.ownerReadyAt or G.Auction:Now() elseif P.phase=="submitted" then P.ownerChanged=true end end end)
 G.Events:Subscribe("CHAT_MSG_SYSTEM",function(event,message)
  if P.active and P.phase=="submitted" and type(G.globals.ERR_AUCTION_STARTED)=="string" and message==G.globals.ERR_AUCTION_STARTED then P.signal=true end
 end)
 G.Events:Subscribe("UI_ERROR_MESSAGE",function(event,first,second)
  if not P.active then return end
  P:Stop("Client error during posting; check cursor, bags and My auctions",P.phase=="submitted")
  local message=type(second)=="string" and second or first
  if type(message)=="string" then P.lastClientError=string.sub(message,1,256); P:Notify() end
 end)
 G.Events:Subscribe("AUCTION_HOUSE_CLOSED",function()
  if P.active then P:Stop("Auction House closed; queue stopped",P.phase=="submitted") end
  if P.stage and P:SellSlot()==false then P.stage=nil end
 end)
end

function P:Stock(itemKey,size)
 local inventory,why=self:Inventory(); if not inventory then return nil,why end
 local result={total=0,available=0,stacks=0,rows={}}
 for _,row in ipairs(inventory) do
  if row.itemKey==itemKey then
   result.total=result.total+row.quantity
   if not row.locked then
    result.available=result.available+row.quantity; table.insert(result.rows,row)
    if G.Auction:Integer(size,100000) and size>0 then result.stacks=result.stacks+math.floor(row.quantity/size) end
   end
  end
 end
 return result
end
function P:ItemShape(item)
 local ok,name,link,quality,level,a,b,c,d=api("GetItemInfo",item)
 if not ok or type(name)~="string" then return nil end
 local kind,subkind,maximum
 if type(a)=="string" then kind=a; subkind=b; maximum=c else kind=b; subkind=c; maximum=d end
 if not G.Auction:Integer(maximum,100000) or maximum<1 then maximum=nil end
 return maximum,kind,subkind
end
function P:MaximumStack(source) return self:ItemShape(source.itemKey) or source.quantity end
function P:SuggestedStack(source,stock)
 local maximum=self:ItemShape(source.itemKey); local largest=0
 for _,row in ipairs(stock and stock.rows or {}) do if not maximum or row.quantity<=maximum then largest=math.max(largest,row.quantity) end end
 return largest>0 and largest or source.quantity
end
function P:AddStock(source,size,number,bid,buyout,duration,strategy,stackExplicit)
 if type(source)~="table" or not G.Auction:Integer(size,100000) or size<1 or not G.Auction:Integer(number,self.maxQueue) or number<1 then return nil,"Choose an item, stack size and number of auctions" end
 local stock,why=self:Stock(source.itemKey,size); if not stock then return nil,why end
 local ready=0; local parts={}
 for _,row in ipairs(stock.rows) do
  local reserved=0
  for _,entry in ipairs(self.draft) do if entry.source.bag==row.bag and entry.source.slot==row.slot then reserved=reserved+entry.quantity end end
  local n=math.floor(math.max(0,row.quantity-reserved)/size)
  if n>0 then table.insert(parts,{source=row,count=n}); ready=ready+n end
 end
 if ready<number then return nil,"Only "..ready.." complete stacks of "..size.." are ready; reduce stack size/count or combine smaller stacks" end
 if table.getn(self.draft)+number>self.maxQueue then return nil,"Queue limit: 100 auctions" end
 local old=self.draft; self.draft=G.Schema:CopyTree(old)
 local remaining=number
 for _,part in ipairs(parts) do
  local n=math.min(remaining,part.count)
  if n>0 then
   local ok,errorMessage=self:Add(part.source,size,n,bid,buyout,duration,strategy,stackExplicit)
   if not ok then self.draft=old; return nil,errorMessage end
   remaining=remaining-n
  end
 end
 return true
end
