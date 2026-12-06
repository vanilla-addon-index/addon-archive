-- Lossless financial chunks. This is a bounded data codec, never executable Lua.
local G=Goblinomics
local F=G.Finance
local A={batch=250,keep=500,maximum=50000,cache={}}
G.Archive=A
local function sum(s,a,b)
 a=a or 1; b=b or 0
 for i=1,string.len(s) do a=a+string.byte(s,i); b=b+a; if math.mod(i,4096)==0 then a=math.mod(a,65521); b=math.mod(b,65521) end end
 return math.mod(a,65521),math.mod(b,65521)
end
function A:Checksum(data,dict)
 local a,b=sum(data)
 for _,s in ipairs(dict) do a,b=sum(string.len(s)..":"..s,a,b) end
 return b*65536+a
end
function A:Encode(rows)
 local dict,index,tokens,seen={}, {}, {}, {}; local nodes=0
 local function write(value,depth)
  nodes=nodes+1; if nodes>200000 or depth>20 then error("Archive record complexity limit") end
  local kind=type(value)
  if kind=="string" then
   if string.len(value)>8192 then error("Archive string limit") end
   local n=index[value]; if not n then n=table.getn(dict)+1; index[value]=n; dict[n]=value end
   table.insert(tokens,"s"..n..";")
  elseif kind=="number" then if not F:Signed(value) then error("Archive only accepts exact integers") end; table.insert(tokens,"n"..string.format("%.0f",value)..";")
  elseif kind=="boolean" then table.insert(tokens,value and "b1;" or "b0;")
  elseif kind=="table" then
   if seen[value] then error("Cyclic archive record") end; seen[value]=true
   local keys={}; for k in pairs(value) do if type(k)~="string" and type(k)~="number" then error("Unsupported archive key") end; table.insert(keys,k) end
   table.sort(keys,function(a,b) if type(a)~=type(b) then return type(a)<type(b) end; return a<b end)
   table.insert(tokens,"t"..table.getn(keys)..";")
   for _,k in ipairs(keys) do write(k,depth+1); write(value[k],depth+1) end
   seen[value]=nil
  else error("Unsupported archive value") end
 end
 local ok,why=pcall(function() write(rows,0) end)
 if not ok then return nil,tostring(why) end
 local data=table.concat(tokens); local dictBytes=0; for _,value in ipairs(dict) do dictBytes=dictBytes+string.len(value) end
 if string.len(data)+dictBytes>1000000 or table.getn(dict)>20000 then return nil,"Archive chunk budget exceeded" end
 return {version=1,count=table.getn(rows),dict=dict,data=data,checksum=self:Checksum(data,dict)}
end
function A:Decode(chunk)
 if type(chunk)~="table" or chunk.version~=1 or not F:Int(chunk.count,self.batch) or chunk.count<1 or type(chunk.data)~="string" or string.len(chunk.data)>1000000 or not F:Array(chunk.dict,20000) or not F:Int(chunk.checksum,4294967295) then return nil,"Unsupported financial archive preserved" end
 local bytes=string.len(chunk.data)
 for _,s in ipairs(chunk.dict) do if type(s)~="string" or string.len(s)>8192 then return nil,"Malformed archive dictionary preserved" end; bytes=bytes+string.len(s); if bytes>1000000 then return nil,"Archive byte budget exceeded; records preserved" end end
 for _,cached in ipairs(self.cache) do if cached.chunk==chunk and cached.data==chunk.data and cached.dict==chunk.dict and cached.checksum==chunk.checksum and cached.count==chunk.count then
  if table.getn(cached.dictValues)~=table.getn(chunk.dict) then return nil,"Financial archive dictionary changed; records preserved" end
  for i,value in ipairs(cached.dictValues) do if value~=chunk.dict[i] then return nil,"Financial archive dictionary changed; records preserved" end end
  return cached.rows
 end end
 if self:Checksum(chunk.data,chunk.dict)~=chunk.checksum then return nil,"Financial archive checksum failed; records preserved" end
 local pos,nodes=1,0
 local function read(depth)
  nodes=nodes+1; if nodes>200000 or depth>20 then error("Archive decoding budget exceeded") end
  local endAt=string.find(chunk.data,";",pos,true); if not endAt or endAt-pos>32 then error("Truncated archive token") end
  local kind=string.sub(chunk.data,pos,pos); local raw=string.sub(chunk.data,pos+1,endAt-1); pos=endAt+1
  if not string.find(raw,"^%-?%d+$") then error("Invalid archive number") end
  local n=tonumber(raw); if not F:Signed(n) then error("Archive number out of range") end
  if kind=="n" then return n
  elseif kind=="s" then if not F:Int(n,table.getn(chunk.dict)) or n<1 then error("Missing archive string") end; return chunk.dict[n]
  elseif kind=="b" then if n~=0 and n~=1 then error("Invalid archive boolean") end; return n==1
  elseif kind=="t" then
   if not F:Int(n,20000) then error("Archive table out of range") end
   local value={}
   for i=1,n do local k=read(depth+1); if type(k)~="number" and type(k)~="string" then error("Invalid archive key") end; if value[k]~=nil then error("Duplicate archive key") end; value[k]=read(depth+1) end
   return value
  end
  error("Unsupported archive token")
 end
 local ok,rows=pcall(function() return read(0) end)
 if not ok or pos~=string.len(chunk.data)+1 or F:Array(rows,self.batch)~=chunk.count then return nil,"Malformed financial archive preserved" end
 for _,row in ipairs(rows) do if type(row)~="table" then return nil,"Malformed archive row preserved" end end
 local dictValues={}; for i,value in ipairs(chunk.dict) do dictValues[i]=value end
 table.insert(self.cache,1,{chunk=chunk,data=chunk.data,dict=chunk.dict,dictValues=dictValues,checksum=chunk.checksum,count=chunk.count,rows=rows}); while table.getn(self.cache)>4 do table.remove(self.cache) end
 return rows
end
function A:Chunks(store,field)
 if store.archives==nil then return {} end
 if type(store.archives)~="table" or store.archives.version~=1 or (store.archives[field]~=nil and type(store.archives[field])~="table") then return nil,"Unsupported financial archive index preserved" end
 local chunks=store.archives[field] or {}
 if not F:Array(chunks,200) then return nil,"Archive chunk capacity or index invalid" end
 return chunks
end
function A:Unchanged(saved,chunks)
 if not saved or table.getn(saved)~=table.getn(chunks) then return false end
 for i,c in ipairs(chunks) do local old=saved[i]; if old.chunk~=c or old.data~=c.data or old.dict~=c.dict or old.checksum~=c.checksum or old.count~=c.count then return false end end
 return true
end
function A:Manifest(chunks)
 local saved={}; for i,c in ipairs(chunks) do saved[i]={chunk=c,data=c.data,dict=c.dict,checksum=c.checksum,count=c.count} end; return saved
end
function A:Count(store,field)
 if not store then return 0 end
 local n=F:Array(store[field],self.maximum); if not n then return nil,"Invalid active financial records" end
 local chunks,why=self:Chunks(store,field); if not chunks then return nil,why end
 for _,chunk in ipairs(chunks) do if type(chunk)~="table" or chunk.version~=1 or type(chunk.data)~="string" or type(chunk.dict)~="table" or not F:Int(chunk.checksum,4294967295) or not F:Int(chunk.count,self.batch) or chunk.count<1 then return nil,"Invalid financial archive header/count preserved" end; n=n+chunk.count end
 if n>self.maximum then return nil,"Financial archive budget reached; records retained" end
 return n
end
function A:Each(store,field,callback,reverse)
 if not store then return true end
 local chunks,why=self:Chunks(store,field); if not chunks then return nil,why end
 local function visit(rows,back)
  if back then for i=table.getn(rows),1,-1 do if callback(rows[i])==false then return false end end
  else for _,row in ipairs(rows) do if callback(row)==false then return false end end end
  return true
 end
 if reverse and not visit(store[field],true) then return true end
 local first,last,step=1,table.getn(chunks),1; if reverse then first,last,step=last,1,-1 end
 for i=first,last,step do local rows,reason=self:Decode(chunks[i]); if not rows then return nil,reason end; if not visit(rows,reverse) then return true end end
 if not reverse then visit(store[field],false) end
 return true
end
function A:List(store,field,reverse)
 local rows={}; local ok,why=self:Each(store,field,function(row) table.insert(rows,row) end,reverse)
 if not ok then return nil,why end; return rows
end
function A:Prepare(store,field,id,row)
 if type(store)~="table" or type(store[field])~="table" then return nil,"Financial target unavailable" end
 local function update(old)
  if old~=row then for k in pairs(old) do old[k]=nil end; for k,v in pairs(row) do old[k]=v end end
 end
 for _,old in ipairs(store[field]) do if old.id==id then return function() update(old) end end end
 local chunks,why=self:Chunks(store,field); if not chunks then return nil,why end
 for i=table.getn(chunks),1,-1 do
  local rows,reason=self:Decode(chunks[i]); if not rows then return nil,reason end
  for n,old in ipairs(rows) do if old.id==id then
   local replacement={}; for j,value in ipairs(rows) do replacement[j]=j==n and row or value end
   local chunk,message=self:Encode(replacement); if not chunk then return nil,message end
   return function() chunks[i]=chunk; update(old) end
  end end
 end
 return nil,"Archived financial record not found"
end
function A:Save(store,field,id,row)
 local apply,why=self:Prepare(store,field,id,row); if not apply then return nil,why end; apply(); return true
end
function A:Compact(store,field,validator)
 local n=F:Array(store[field],self.maximum); if not n then return nil,"Invalid active financial records" end
 if n<=self.keep then return true end
 local chunks,why=self:Chunks(store,field); if not chunks then return nil,why end
 if table.getn(chunks)>=200 then return nil,"Financial archive capacity reached; active records preserved" end
 local count=math.min(self.batch,n-self.keep); local rows={}
 for i=1,count do if validator and not validator(store[field][i]) then return nil,"Invalid financial record; compaction refused" end; rows[i]=store[field][i] end
 local chunk,reason=self:Encode(rows); if not chunk then return nil,reason end
 local check,decodeReason=self:Decode(chunk); if not check or table.getn(check)~=count then return nil,decodeReason or "Archive verification failed" end
 local tail={}; for i=count+1,n do tail[table.getn(tail)+1]=store[field][i] end
 store.archives=store.archives or {version=1}; store.archives[field]=store.archives[field] or {}
 table.insert(store.archives[field],chunk); store[field]=tail
 return true
end
function A:Schedule(store,field,validator)
 if table.getn(store[field])<=self.keep+self.batch then return end
 self.pending=self.pending or setmetatable({},{__mode="k"}); self.pending[store]=self.pending[store] or {}
 if self.pending[store][field] then return end
 self.pending[store][field]=true
 local task=G.Work:After(0,function()
  A.pending[store][field]=nil
  local ok,why=A:Compact(store,field,validator)
  if not ok then F:Notify(why) else A:Schedule(store,field,validator) end
 end)
 if not task then self.pending[store][field]=nil end
end

-- Bounded active intent maps retain unresolved operations; completed/reviewed
-- records move losslessly into the same non-executable archive format.
function A:RetainIntents(store,limit,needed)
 if not store or type(store.entries)~="table" then return nil,"Unsupported intent map preserved" end
 local candidates={}; local count=0
 for id,row in pairs(store.entries) do
  count=count+1
  if type(row)~="table" or row.id~=id then return nil,"Malformed intent identity preserved" end
  if row.status=="Cancelled" or row.status=="ReviewedUnknown" or row.status=="ReceiptMatched" or row.status=="Posted" or row.status=="StoppedBeforeSubmission" or (G.Trading and G.Trading:AcceptedPayment(row)) then table.insert(candidates,row) end
 end
 if count+(needed or 1)<=limit-20 then return true end
 if store.history==nil then store.history={} end
 local old,why=self:Count(store,"history"); if not old then return nil,why end
 table.sort(candidates,function(a,b) return a.id<b.id end)
 local move=math.min(table.getn(candidates),math.max(0,count+(needed or 1)-(limit-40)))
 if old+move>self.maximum then return nil,"Intent archive capacity reached; records retained" end
 local ids={}; local ok,reason=self:Each(store,"history",function(r) if type(r)~="table" or not r.id or ids[r.id] then why="Malformed intent archive preserved"; return false end; ids[r.id]=true end)
 if not ok or why then return nil,reason or why end
 for i=1,move do if ids[candidates[i].id] then return nil,"Intent archive collision; records retained" end end
 for i=1,move do local row=candidates[i]; table.insert(store.history,row); store.entries[row.id]=nil end
 self:Schedule(store,"history"); return true
end
function A:EachIntent(store,callback)
 if not store then return true end
 if store.history~=nil then local ok,why=self:Each(store,"history",callback); if not ok then return nil,why end end
 for _,row in pairs(store.entries) do if callback(row)==false then break end end
 return true
end
function A:IntentID(store,id)
 if store.entries[id] then return true end
 local found=false; local ok,why=self:EachIntent(store,function(row) if row.id==id then found=true; return false end end)
 if not ok then return true,why end; return found
end
