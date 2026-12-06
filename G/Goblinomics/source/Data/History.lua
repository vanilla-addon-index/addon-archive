-- Lossless field-key encoding for the client's normal SavedVariables flush.
local G=Goblinomics
local H={}
G.HistoryCodec=H
H.fields={"version","itemKey","itemID","name","rawLink","quantity","latest","days","at","source","segment","query","mode","scope","count","observations","bidOnly","low","high","median","robust","sample","unknownSellers","ownExcluded","concentrated","partial","algorithm","total","otherTotal","otherQuantity","excluded","zeroIQR","isolatedLow","wideRange","splitBands","latestDay"}
H.ids={}; for id,field in ipairs(H.fields) do H.ids[field]=id end
function H:Tree(value,expand,depth,budget)
 if type(value)~="table" then return value end
 depth=depth or 0; budget=budget or {n=0}
 if depth>10 then error("Unsupported deep history preserved") end
 local result={}
 for key,child in pairs(value) do
  budget.n=budget.n+1; if budget.n>12000 then error("Oversized history entry preserved") end
  local translated=key
  if expand and type(key)=="number" then translated=self.fields[key]; if not translated then error("Unknown history field encoding preserved") end
  elseif not expand then
   if type(key)~="string" then error("Unsupported history key preserved") end
   translated=self.ids[key] or key
  end
  if result[translated]~=nil then error("Conflicting history fields preserved") end
  result[translated]=self:Tree(child,expand,depth+1,budget)
 end
 return result
end
function H:Entry(value,expand)
 local entry
 if expand then
  entry=self:Tree(value,true)
  if entry.latestDay then
   if entry.latest~=nil or type(entry.days)~="table" or not entry.days[entry.latestDay] then error("Invalid latest-history pointer preserved") end
   entry.latest=entry.days[entry.latestDay]; entry.latestDay=nil
  end
 else
  entry=G.Schema:CopyShallow(value)
  for day,point in pairs(entry.days) do
   if point==entry.latest then entry.latest=nil; entry.latestDay=day; break end
  end
  entry=self:Tree(entry,false)
 end
 return entry
end
function H:Store(store,expand)
 local target=G.Schema:CopyShallow(store); target.series={}
 local count,points=0,0
 for key,entry in pairs(store.series) do
  count=count+1; if count>G.Market.maxCohorts then error("Oversized market preserved") end
  local value=expand and self:Entry(entry,true) or entry
  if type(key)~="string" or type(value)~="table" or value.version~=1 or type(value.days)~="table" or type(value.itemKey)~="string" or type(value.name)~="string" or not G.Auction:Integer(value.quantity,100000) or value.quantity<1 or not G.Auction:Integer(value.itemID) then error("Unsupported history entry preserved") end
  if value.latest and not G.Market:ValidPoint(value.latest) then error("Invalid latest history preserved") end
  local days=0
  for day,point in pairs(value.days) do
   days=days+1; points=points+1
   if days>31 or points>G.Market.maxPoints or type(day)~="string" or not G.Market:ValidPoint(point) then error("Invalid daily history preserved") end
  end
  target.series[key]=expand and value or self:Entry(value,false)
 end
 target.priceVersion=expand and 1 or 2; target.encoding=expand and nil or "fieldkeys-v1"
 return target
end
function H:Packed(store)
 local target=G.Schema:CopyShallow(store); target.series=nil; target.chunks={}
 local count,points=0,0
 local rows={}
 local function flush(batch)
  if table.getn(batch)==0 then return end
  local chunk,why=G.Archive:Encode(batch)
  if chunk then table.insert(target.chunks,chunk); return end
  if table.getn(batch)==1 then error(why) end
  local left,right={},{}; local middle=math.floor(table.getn(batch)/2)
  for i,row in ipairs(batch) do table.insert(i<=middle and left or right,row) end
  flush(left); flush(right)
 end
 for key,entry in pairs(store.series) do
  count=count+1; if count>G.Market.maxCohorts then error("Oversized market preserved") end
  -- Validate and encode one cohort at a time, avoiding a second full history
  -- tree during the client's save. Only one small batch remains temporary.
  local encoded=self:Store({series={[key]=entry}},false).series[key]
  for _ in pairs(entry.days) do points=points+1; if points>G.Market.maxPoints then error("Oversized daily history preserved") end end
  table.insert(rows,{key=key,value=encoded})
  if table.getn(rows)==32 then flush(rows); rows={} end
 end
 flush(rows); target.priceVersion=3; target.encoding="archive-fieldkeys-v1"
 return target
end
function H:Unpacked(store)
 if type(store)~="table" or store.priceVersion~=3 or store.encoding~="archive-fieldkeys-v1" or not G.Finance:Array(store.chunks,G.Market.maxCohorts) then error("Unsupported market chunks preserved") end
 local target=G.Schema:CopyShallow(store); target.chunks=nil; target.series={}; local count,points=0,0
 for _,chunk in ipairs(store.chunks) do
  local rows,why=G.Archive:Decode(chunk); if not rows then error(why) end
  for _,row in ipairs(rows) do
   count=count+1
   if count>G.Market.maxCohorts or type(row)~="table" or type(row.key)~="string" or type(row.value)~="table" or target.series[row.key]~=nil then error("Invalid market chunk entry preserved") end
   local expanded=self:Store({series={[row.key]=row.value}},true).series[row.key]
   for _ in pairs(expanded.days) do points=points+1; if points>G.Market.maxPoints then error("Oversized daily history preserved") end end
   target.series[row.key]=expanded
  end
 end
 target.priceVersion=1; target.encoding=nil
 return target
end
H.ready=setmetatable({},{__mode="k"})
H.prior=setmetatable({},{__mode="k"})
function H:Invalidate(store)
 if self.ready[store] then self.prior[store]=self.ready[store]; self.ready[store]=nil end
end
function H:UnpackedAsync(store,callback,onProgress)
 if type(store)~="table" or store.priceVersion~=3 or store.encoding~="archive-fieldkeys-v1" or not G.Finance:Array(store.chunks,G.Market.maxCohorts) then return nil,"Unsupported market chunks preserved" end
 local chunks=store.chunks; local total=table.getn(chunks)
 local job={phase="decode",completed=0,total=total}; local target=G.Schema:CopyShallow(store); target.chunks=nil; target.series={}; local index,count,points=1,0,0
 local function step()
  if job.cancelled then return end
  local ok,why=pcall(function()
   if store.priceVersion~=3 or store.encoding~="archive-fieldkeys-v1" or store.chunks~=chunks then error("Unsupported market chunks preserved") end
   if index>total then
    -- Check the index at both boundaries, rather than rescanning it per chunk.
    if not G.Finance:Array(chunks,G.Market.maxCohorts) or table.getn(chunks)~=total then error("Changed market chunks preserved") end
    target.priceVersion=1; target.encoding=nil; H.prior[target]=store; callback(target); return
   end
   local chunk=chunks[index]; if not chunk then error("Missing market chunk preserved") end
   local rows,problem=G.Archive:Decode(chunk); if not rows then error(problem) end
   for _,row in ipairs(rows) do
    count=count+1
    if count>G.Market.maxCohorts or type(row)~="table" or type(row.key)~="string" or type(row.value)~="table" or target.series[row.key]~=nil then error("Invalid market chunk entry preserved") end
    local expanded=H:Store({series={[row.key]=row.value}},true).series[row.key]
    for _ in pairs(expanded.days) do points=points+1; if points>G.Market.maxPoints then error("Oversized daily history preserved") end end
    target.series[row.key]=expanded
   end
   job.completed=index; if onProgress then onProgress() end
   index=index+1; job.task=G.Work:After(0,step); if not job.task then error("History work queue full") end
  end)
  if not ok then callback(nil,why) end
 end
 job.task=G.Work:After(0,step); if not job.task then return nil,"History work queue full" end
 return job
end
function H:PackedAsync(store,callback,total,onProgress)
 local job={phase="pack",completed=0,total=total}; local target=G.Schema:CopyShallow(store); target.series=nil; target.chunks={}; local key,count,points=nil,0,0
 local function append(rows)
  if table.getn(rows)==0 then return end
  local chunk,why=G.Archive:Encode(rows)
  if chunk then table.insert(target.chunks,chunk); return end
  if table.getn(rows)==1 then error(why) end
  local a,b={},{}; for i,row in ipairs(rows) do table.insert(i<=math.floor(table.getn(rows)/2) and a or b,row) end
  append(a); append(b)
 end
 local function step()
  if job.cancelled then return end
  local ok,why=pcall(function()
   local rows={}
   for _=1,8 do
    local entry; key,entry=next(store.series,key)
    if not key then
     append(rows); job.completed=count; target.priceVersion=3; target.encoding="archive-fieldkeys-v1"; H.ready[store]=target; callback(target); return
    end
    count=count+1; if count>G.Market.maxCohorts then error("Oversized market preserved") end
    local encoded=H:Store({series={[key]=entry}},false).series[key]
    for _ in pairs(entry.days) do points=points+1; if points>G.Market.maxPoints then error("Oversized daily history preserved") end end
    table.insert(rows,{key=key,value=encoded})
   end
   append(rows); job.completed=count; if onProgress then onProgress() end
   job.task=G.Work:After(0,step); if not job.task then error("History work queue full") end
  end)
  if not ok then callback(nil,why) end
 end
 job.task=G.Work:After(0,step); if not job.task then return nil,"History work queue full" end
 return job
end
function H:OnLogout()
 local db=G.Storage.db
 if not db or G.Storage.readOnly then return end
 local candidate={}
 for scope,store in pairs(db.markets) do
  if type(store)=="table" and store.priceVersion==1 and type(store.series)=="table" then
   -- Never encode the complete history during logout. Use a completed immutable
   -- snapshot, or its prior version while new raw observations remain retained.
   candidate[scope]=self.ready[store] or self.prior[store] or store
  else candidate[scope]=store end
 end
 db.markets=candidate
end
