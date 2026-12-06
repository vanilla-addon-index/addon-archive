-- PLAYER_MONEY is the cash authority. Item/sale explanations never add cash.
local G=Goblinomics
local F=G.Finance
local A=G.Archive
local L={last={},contexts={},claims={},observed={},revision=0,limit=50000}
G.Ledger=L
L.categories={"uncategorized","loot","quest","vendor_sale","vendor_purchase","repair","travel","training","trade","mail","auction_purchase","auction_bid","auction_sale","auction_deposit","auction_deposit_return","auction_fee","refund","transfer"}
L.allowed={split=true}; for _,name in ipairs(L.categories) do L.allowed[name]=true end
-- Presentation groups only; original categories and recorded cash stay intact.
L.groups={
 {id="auction",label="FIN_GROUP_AUCTION",categories={"auction_purchase","auction_bid","auction_sale","auction_deposit","auction_deposit_return","auction_fee"}},
 {id="merchants",label="FIN_GROUP_MERCHANTS",categories={"vendor_sale","vendor_purchase"}},
 {id="repair",label="CATEGORY_REPAIR",categories={"repair"}},
 {id="travel",label="CATEGORY_TRAVEL",categories={"travel"}},
 {id="training",label="CATEGORY_TRAINING",categories={"training"}},
 {id="loot",label="CATEGORY_LOOT",categories={"loot"}},
 {id="quest",label="CATEGORY_QUEST",categories={"quest"}},
 {id="trade",label="CATEGORY_TRADE",categories={"trade"}},
 {id="mail",label="CATEGORY_MAIL",categories={"mail"}},
 {id="refund",label="CATEGORY_REFUND",categories={"refund"}},
 {id="transfer",label="CATEGORY_TRANSFER",categories={"transfer"}},
 {id="uncategorized",label="CATEGORY_UNCATEGORIZED",categories={"uncategorized"}}
}
function L:CategorySet(category)
 if category==nil then return true end
 for _,group in ipairs(self.groups) do if group.id==category then local result={}; for _,name in ipairs(group.categories) do result[name]=true end; return result end end
 if self.allowed[category] and category~="split" then return {[category]=true} end
end
function L:CategoryMatches(row,set)
 if set==true then return true end
 for _,part in ipairs(row.parts or {{category=row.category}}) do if set[part.category] then return true end end
 return false
end
function L:Parts(parts,delta)
 if not F:Array(parts,20) then return nil end
 local sum=0
 for _,part in ipairs(parts) do
  if type(part)~="table" or not self.allowed[part.category] or part.category=="split" or not F:Signed(part.amount) or part.amount==0 or (delta>0 and part.amount<0) or (delta<0 and part.amount>0) then return nil end
  sum=F:Add(sum,part.amount); if not sum then return nil end
 end
 return sum==delta
end
function L:Valid(row)
 return type(row)=="table" and row.kind=="cash" and (row.hint==nil or F:Text(row.hint,256) or row.hint=="") and (row.evidence==nil or F:Text(row.evidence,512)) and F:Text(row.id,64) and F:Text(row.character) and F:Text(row.realm) and F:Text(row.faction) and F:Int(row.before) and F:Int(row.after) and F:Signed(row.delta) and row.delta~=0 and row.after-row.before==row.delta and self.allowed[row.category] and (row.at==nil or F:Int(row.at)) and (row.day==nil or F:Date(row.day)) and (row.reference==nil or F:Text(row.reference,128)) and (row.parts==nil or self:Parts(row.parts,row.delta)) and (row.category~="split" or row.parts~=nil)
end
function L:Store(create)
 local db=G.Storage.db
 if G.Storage.readOnly or not db then return nil,"Accounting storage is read-only" end
 local store=rawget(db.transactions,"ledger")
 if not store and create then store={version=1,entries={},adjustments={}}; db.transactions.ledger=store end
 if not store then return nil end
 if type(store)~="table" or store.version~=1 then return nil,"Unsupported ledger preserved" end
 local n,why=A:Count(store,"entries"); local a,reason=A:Count(store,"adjustments")
 if not n or not a or n>self.limit or a>self.limit then return nil,why or reason or "Malformed ledger preserved; accounting paused" end
 if self.checked~=store or self.checkedN~=n or self.checkedA~=a then
  local ids,refs={},{}; local problem
  local ok,message=A:Each(store,"entries",function(row) if not self:Valid(row) or ids[row.id] then problem="Malformed ledger row preserved; accounting paused"; return false end; ids[row.id]=true; if row.reference then refs[row.reference]=true end end)
  if not ok or problem then return nil,message or problem end
  ok,message=A:Each(store,"adjustments",function(row) if type(row)~="table" or not ids[row.id] or not self.allowed[row.from] or not self.allowed[row.to] then problem="Malformed adjustment preserved"; return false end end)
  if not ok or problem then return nil,message or problem end
  self.checked=store; self.checkedN=n; self.checkedA=a; self.ids=ids; self.refs=refs
 end
 A:Schedule(store,"entries",function(row) return L:Valid(row) end); A:Schedule(store,"adjustments")
 return store
end
function L:Notify(reason) self.status=reason or self.status; self.revision=self.revision+1; F:Notify(self.status or "Accounting updated") end
function L:Identity()
 local identity=G.Storage.identity; local native=G.Compat:Identity()
 if identity and native and identity.key==native.key then return identity end
end
function L:Day(at) return F:Day(at) end
function L:Hints()
 local now=G.Auction:Now() or 0; local values={}
 for name,expires in pairs(self.contexts) do if expires==true or expires>=now then table.insert(values,name) else self.contexts[name]=nil end end
 if G.Trading.action then table.insert(values,"auction action") end
 if G.Posting.active then table.insert(values,"posting") end
 table.sort(values); return table.concat(values,", ")
end
function L:Observe(baseline)
 local identity=self:Identity(); local money=G.Compat:Money(); local at=G.Compat:Epoch()
 if not identity or not F:Int(money) then return nil,"Current character cash unavailable" end
 local key=identity.key; local previous=self.last[key]
 if baseline or previous==nil then self.last[key]=money; return true end
 if money==previous then return true end
 local store,why=self:Store(true); if not store then self:Notify(why); return nil,why end
 if A:Count(store,"entries")>=self.limit then self:Notify("Ledger capacity reached; records preserved, accounting paused"); return nil,self.status end
 local id,reason=F:ID("cash:"); if not id then self:Notify(reason); return nil,reason end
 if self.ids and self.ids[id] then self:Notify("Cash sequence collision; records preserved"); return nil,self.status end
 local row={id=id,character=key,realm=identity.realm,faction=identity.faction,at=at,day=F:Day(at),before=previous,after=money,delta=money-previous,category="uncategorized",kind="cash",hint=self:Hints()}
 table.insert(store.entries,row); self.ids[id]=true; self.checkedN=A:Count(store,"entries"); self.last[key]=money
 self.observed[id]=G.Auction:Now(); self.observedOrder=self.observedOrder or {}; table.insert(self.observedOrder,id); if table.getn(self.observedOrder)>256 then self.observed[table.remove(self.observedOrder,1)]=nil end; self.lastRow=row
 self:MatchClaims(row); self:Notify("Cash recorded; unexplained amounts remain uncategorized")
 if G.Mail then G.Mail:Cash(row) end
 return row
end
function L:Claim(amount,category,reference)
 if not F:Signed(amount) or amount==0 or category=="split" or not self.allowed[category] or not F:Text(reference,128) then return nil,"Invalid cash explanation" end
 local identity=self:Identity(); local now=G.Auction:Now()
 if not identity or not now then return nil,"Identity or monotonic clock unavailable" end
 local store,why=self:Store(false); if why then return nil,why end
 if self.refs and self.refs[reference] then return true end
 local count=0; for ref,claim in pairs(self.claims) do if now<claim.created or now-claim.created>3 or claim.used then self.claims[ref]=nil else count=count+1 end end
 if self.claims[reference] then return true end
 if count>=100 then return nil,"Cash explanation capacity reached" end
 self.claims[reference]={amount=amount,category=category,reference=reference,character=identity.key,created=now}
 if self.lastRow then self:MatchClaims(self.lastRow) end
 return true
end
function L:MatchClaims(row)
 local clock=self.observed[row.id]; local now=G.Auction:Now()
 if row.category~="uncategorized" or row.reference or not clock or not now or now<clock or now-clock>3 then return end
 local candidate; local count=0
 for _,claim in pairs(self.claims) do
  if not claim.used and claim.character==row.character and claim.amount==row.delta and math.abs(clock-claim.created)<=3 and now>=claim.created and now-claim.created<=3 then candidate=claim; count=count+1 end
 end
 if count~=1 then return end
 row.category=candidate.category; row.reference=candidate.reference; row.evidence="Exact cash delta matched current controlled-action evidence; not settlement proof"; candidate.used=true; self.refs[candidate.reference]=true
 local store=self:Store(false); if store then A:Save(store,"entries",row.id,row) end
end
function L:Walk(options,callback,reverse)
 options=options or {}; local identity=G.Storage.identity; local store,why=self:Store(false)
 if why then return nil,why end
 if not identity then return nil,"Character identity unavailable" end
 local categorySet=self:CategorySet(options.category); if not categorySet then return nil,"Unsupported cash category filter" end
 if options.period=="custom" and (not F:Date(options.from) or not F:Date(options.to) or options.from>options.to) then return nil,"Use a valid YYYY-MM-DD date range" end
 local now=G.Compat:Epoch(); local today=F:Day(now)
 if (options.period=="today" or options.period=="month") and not today then return nil,"Native calendar unavailable; choose all time" end
 return A:Each(store,"entries",function(row)
  local match=options.scope=="realm" and row.realm==identity.realm and row.faction==identity.faction or options.scope~="realm" and row.character==identity.key
  if options.period=="today" then match=match and today and row.day==today
  elseif options.period=="week" then match=match and now and row.at and row.at<=now and now-row.at<7*86400
  elseif options.period=="month" then match=match and today and row.day and string.sub(row.day,1,7)==string.sub(today,1,7)
  elseif options.period=="custom" then match=match and row.day and row.day>=options.from and row.day<=options.to end
  if match and self:CategoryMatches(row,categorySet) then return callback(row) end
 end,reverse)
end
function L:ReportFilter(options)
 options=options or {}; local identity=G.Storage.identity
 if not identity then return nil,"Character identity unavailable" end
 local categorySet=self:CategorySet(options.category); if not categorySet then return nil,"Unsupported cash category filter" end
 if options.period=="custom" and (not F:Date(options.from) or not F:Date(options.to) or options.from>options.to) then return nil,"Use a valid YYYY-MM-DD date range" end
 local now=G.Compat:Epoch(); local today=F:Day(now)
 if (options.period=="today" or options.period=="month") and not today then return nil,"Native calendar unavailable; choose all time" end
 local key=identity.key.."|"..tostring(options.scope).."|"..tostring(options.period).."|"..tostring(options.from).."|"..tostring(options.to).."|"..tostring(options.period=="week" and now or today).."|"..tostring(options.category)
 return function(row)
  local match=options.scope=="realm" and row.realm==identity.realm and row.faction==identity.faction or options.scope~="realm" and row.character==identity.key
  if options.period=="today" then match=match and row.day==today
  elseif options.period=="week" then match=match and now and row.at and row.at<=now and now-row.at<7*86400
  elseif options.period=="month" then match=match and row.day and string.sub(row.day,1,7)==string.sub(today,1,7)
  elseif options.period=="custom" then match=match and row.day and row.day>=options.from and row.day<=options.to end
  return match and self:CategoryMatches(row,categorySet)
 end,nil,key
end
local function empty() return {income=0,expenses=0,net=0,transfers=0,escrow=0,unexplained=0,count=0,received=0,spent=0,categories={},categoryFlows={}} end
function L:Accumulate(result,row)
 result.count=result.count+1; result.net=F:Add(result.net,row.delta)
 local direction=row.delta>0 and "received" or "spent"
 result[direction]=F:Add(result[direction],math.abs(row.delta))
 if not result[direction] then return nil,"Report exceeds exact money range; narrow the period" end
 for _,part in ipairs(row.parts or {{category=row.category,amount=row.delta}}) do
  local key=part.category=="transfer" and "transfers" or ((part.category=="auction_deposit" or part.category=="auction_deposit_return") and "escrow") or part.amount>0 and "income" or "expenses"
  local value=(key=="expenses" or key=="escrow") and -part.amount or part.amount
  result[key]=F:Add(result[key],value); result.categories[part.category]=F:Add(result.categories[part.category] or 0,part.amount)
  local flow=result.categoryFlows[part.category] or {received=0,spent=0}; result.categoryFlows[part.category]=flow
  local side=part.amount>0 and "received" or "spent"; flow[side]=F:Add(flow[side],math.abs(part.amount))
  if not flow[side] then return nil,"Category exceeds exact money range" end
  if part.category=="uncategorized" then result.unexplained=F:Add(result.unexplained,math.abs(part.amount)) end
  if not result.net or not result[key] or not result.unexplained or not result.categories[part.category] then return nil,"Report exceeds exact money range; narrow the period" end
 end
 return true
end
function L:ChunkTotals(chunk,filter,key)
 self.reportCache=self.reportCache or setmetatable({},{__mode="k"})
 local cached=self.reportCache[chunk]
 if cached and cached.data==chunk.data and cached.checksum==chunk.checksum and cached.values[key] then return cached.values[key] end
 if not cached or cached.data~=chunk.data or cached.checksum~=chunk.checksum then cached={data=chunk.data,checksum=chunk.checksum,values={},keys={}}; self.reportCache[chunk]=cached end
 local rows,why=A:Decode(chunk); if not rows then return nil,why end
 local total=empty()
 for _,row in ipairs(rows) do if filter(row) then local ok,reason=self:Accumulate(total,row); if not ok then return nil,reason end end end
 if table.getn(cached.keys)>=8 then cached.values[table.remove(cached.keys,1)]=nil end
 table.insert(cached.keys,key); cached.values[key]=total; return total
end
function L:Totals(options)
 local filter,why,key=self:ReportFilter(options); if not filter then return nil,why end
 local store,reason=self:Store(false); if reason then return nil,reason end
 local result=empty(); if not store then return result end
 local chunks,message=A:Chunks(store,"entries"); if not chunks then return nil,message end
 for _,chunk in ipairs(chunks) do
  local total,problem=self:ChunkTotals(chunk,filter,key); if not total then return nil,problem end
  for _,field in ipairs({"income","expenses","net","transfers","escrow","unexplained","count","received","spent"}) do result[field]=F:Add(result[field],total[field]); if not result[field] then return nil,"Report exceeds exact money range; narrow the period" end end
  for category,value in pairs(total.categories) do result.categories[category]=F:Add(result.categories[category] or 0,value); if not result.categories[category] then return nil,"Category exceeds exact money range" end end
  for category,flow in pairs(total.categoryFlows) do
   local resultFlow=result.categoryFlows[category] or {received=0,spent=0}; result.categoryFlows[category]=resultFlow
   for _,side in ipairs({"received","spent"}) do resultFlow[side]=F:Add(resultFlow[side],flow[side]); if not resultFlow[side] then return nil,"Category exceeds exact money range" end end
  end
 end
 for _,row in ipairs(store.entries) do if filter(row) then local ok,problem=self:Accumulate(result,row); if not ok then return nil,problem end end end
 return result
end
function L:Rows(options)
 options=options or {}
 if options.limit==nil then local rows={}; local ok,why=self:Walk(options,function(row) table.insert(rows,row) end,true); if not ok then return nil,why end; return rows,nil,table.getn(rows) end
 if not F:Int(options.limit,1000) or not F:Int(options.offset or 0,A.maximum) then return nil,"Invalid report page" end
 local total,why=self:Totals(options); if not total then return nil,why end
 local filter,reason,key=self:ReportFilter(options); if not filter then return nil,reason end
 local store=self:Store(false); if not store then return {},nil,0 end
 local rows={}; local skip=options.offset or 0
 local function visit(values)
  for i=table.getn(values),1,-1 do if filter(values[i]) then
   if skip>0 then skip=skip-1 elseif table.getn(rows)<options.limit then table.insert(rows,values[i]) end
   if table.getn(rows)>=options.limit then return end
  end end
 end
 visit(store.entries)
 local chunks=A:Chunks(store,"entries")
 for i=table.getn(chunks),1,-1 do
  if table.getn(rows)>=options.limit then break end
  local summary,problem=self:ChunkTotals(chunks[i],filter,key); if not summary then return nil,problem end
  if skip>=summary.count then skip=skip-summary.count else local values,message=A:Decode(chunks[i]); if not values then return nil,message end; visit(values) end
 end
 return rows,nil,total.count
end
function L:Find(id)
 local store,why=self:Store(false); if why then return nil,why end
 local found; local ok,message=A:Each(store,"entries",function(row) if row.id==id then found=row; return false end end,true); if not ok then return nil,message end; if found then return found end
 return nil,"Select an existing cash entry"
end
function L:ClassificationPlan(id,category,reference)
 if category=="split" or not self.allowed[category] or (reference~=nil and not F:Text(reference,128)) then return nil,"Unsupported cash explanation" end
 local row,why=self:Find(id); if not row then return nil,why end
 local ok,reason=self:CanExplain(row); if not ok then return nil,reason end
 local store=self:Store(false); local edit=G.Schema:CopyShallow(row); edit.parts=nil; edit.category=category; edit.reference=reference; edit.evidence="Explicit owner classification"
 local adjustment={id=id,from=row.category,to=category,at=G.Compat:Epoch(),oldReference=row.reference,oldParts=row.parts,reference=reference}
 local apply,problem=A:Prepare(store,"entries",row.id,edit); if not apply then return nil,problem end
 return function() apply(); table.insert(store.adjustments,adjustment); L.checkedA=nil; L:Notify("Cash explanation updated; original amount and balances preserved") end
end
function L:Categorize(id,category,reference)
 local apply,why=self:ClassificationPlan(id,category,reference); if not apply then return nil,why end; apply(); return true
end
function L:CanExplain(row)
 local identity=self:Identity(); local store,why=self:Store(false)
 if not store then return nil,why or "Cash ledger unavailable" end
 if not row or not identity or row.character~=identity.key then return nil,"Choose cash recorded on this character" end
 if A:Count(store,"adjustments")>=self.limit then return nil,"Cash adjustment capacity reached" end
 return true
end
function L:AllocationPlan(id,parts,reference)
 local row,why=self:Find(id); if not row then return nil,why end
 local ok,reason=self:CanExplain(row); if not ok then return nil,reason end
 if not self:Parts(parts,row.delta) or not F:Text(reference,128) then return nil,"Cash explanations must exactly sum to the original movement" end
 local store=self:Store(false); local frozen={}; for _,part in ipairs(parts) do table.insert(frozen,{category=part.category,amount=part.amount}) end
 local adjustment={id=id,from=row.category,to="split",oldReference=row.reference,oldParts=row.parts,reference=reference,at=G.Compat:Epoch()}
 local edit=G.Schema:CopyShallow(row); edit.parts=frozen; edit.category="split"; edit.reference=reference; edit.evidence="Explicit owner allocation; components explain the original cash once"
 local apply,problem=A:Prepare(store,"entries",row.id,edit); if not apply then return nil,problem end
 return function() apply(); table.insert(store.adjustments,adjustment); L.checkedA=nil; L:Notify("Cash allocated; returned deposits are separate from sale proceeds") end
end
function L:Allocate(id,parts,reference)
 local apply,why=self:AllocationPlan(id,parts,reference); if not apply then return nil,why end; apply(); return true
end
function L:Export(options)
 local lines={"Goblinomics "..G.version.." cash-flow export (not a profit statement)","id	day	delta_copper	category	reference	character_key	realm	faction"}
 local ok,why=self:Walk(options,function(row)
  table.insert(lines,row.id.."	"..tostring(row.day or "unknown").."	"..string.format("%.0f",row.delta).."	"..row.category.."	"..tostring(row.reference or "").."	"..row.character.."	"..row.realm.."	"..row.faction)
  for _,part in ipairs(row.parts or {}) do table.insert(lines,"component	"..row.id.."	"..string.format("%.0f",part.amount).."	"..part.category) end
 end,true)
 if not ok then return nil,why end; return table.concat(lines,"\n")
end
function L:Initialize()
 if self.initialized then return end; self.initialized=true; self:Observe(true)
 G.Events:Subscribe("PLAYER_MONEY",function() L:Observe() end)
 for opening,entry in pairs({MERCHANT_SHOW={"merchant","MERCHANT_CLOSED"},TAXIMAP_OPENED={"travel","TAXIMAP_CLOSED"},TRADE_SHOW={"trade","TRADE_CLOSED"},MAIL_SHOW={"mail","MAIL_CLOSED"},TRAINER_SHOW={"training","TRAINER_CLOSED"},QUEST_COMPLETE={"quest","QUEST_FINISHED"}}) do
  local name=entry[1]; G.Events:Subscribe(opening,function() L.contexts[name]=true end)
  G.Events:Subscribe(entry[2],function() L.contexts[name]=(G.Auction:Now() or 0)+1 end)
 end
 G.Events:Subscribe("PLAYER_LOGOUT",function() L:Observe() end)
end
