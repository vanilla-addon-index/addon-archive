-- Schema-specific, inert copies of loaded source data. Never executes foreign code.
local G=Goblinomics
local F=G.Finance
local U={limit=10000,sources={"Auctionator","Auctioneer","aux","Accountant","AuctionFilterPlus","IntensityAH","SellValue"}}
G.Imports=U
local function get(t,k) if type(t)=="table" then return rawget(t,k) end end
local function atom(v) if type(v)=="number" then return string.format("%.0f",v) elseif type(v)=="boolean" then return v and "true" or "false" elseif type(v)=="string" then return v end; return "unknown" end
function U:Signature(row)
 local values={}; for _,field in ipairs({"source","scope","key","kind","total","quantity","count","input","output","text","caveat","formatVersion","bucketAt","bucketEnd"}) do local v=atom(row[field]); table.insert(values,string.len(v)..":"..v) end
 return table.concat(values,"|")
end
function U:Valid(row)
 return type(row)=="table" and F:Text(row.source,32) and F:Text(row.scope,256) and F:Text(row.key,512) and F:Text(row.kind,64) and (row.total==nil or F:Int(row.total)) and (row.quantity==nil or F:Int(row.quantity,100000000) and row.quantity>0) and (row.count==nil or F:Int(row.count,100000000)) and (row.input==nil or F:Int(row.input)) and (row.output==nil or F:Int(row.output)) and (row.text==nil or F:Text(row.text,512)) and (row.formatVersion==nil or F:Text(row.formatVersion,128)) and (row.bucketAt==nil or F:Int(row.bucketAt)) and (row.bucketEnd==nil or F:Int(row.bucketEnd)) and F:Text(row.caveat,512)
end
function U:Store()
 if not F:Writable() then return nil,"Import storage unavailable" end
 local db=G.Storage.db; local store=db.legacySummaries.imports
 if store==nil then return {version=1,records={}},nil,true end
 if type(store)~="table" or store.version~=1 or type(store.records)~="table" then return nil,"Unsupported imports preserved" end
 local count=0; for _,row in pairs(store.records) do count=count+1; if count>self.limit or not self:Valid(row) then return nil,"Malformed or excessive imported summaries preserved" end end
 return store
end
function U:Source(source)
 local identity=G.Storage.identity; if not identity then return nil,"Character identity unavailable" end
 local realm=G.Compat:SafeCall("GetCVar","realmName"); if not F:Text(realm) then realm=identity.realm end
 local root; local scope; local data
 if source=="Auctionator" then
  root=get(G.globals,"AUCTIONATOR_PRICE_DATABASE"); if get(root,"__dbversion")~=2 then return nil,"Load a supported Auctionator v2 database first" end
  scope=identity.realm.."_"..identity.faction; data=get(root,scope)
 elseif source=="Auctioneer" then
  root=get(G.globals,"AuctionConfig"); if get(root,"version")~=30600 then return nil,"Unsupported or unloaded Auctioneer cached schema" end
  scope=realm.."-"..identity.faction; data=get(get(get(root,"stats"),"histmed"),scope)
 elseif source=="aux" then
  root=get(G.globals,"aux"); scope=realm.."|"..(realm=="Nordanaar" and "Horde" or identity.faction)
  data=get(get(get(root,"faction"),scope),"history")
 elseif source=="Accountant" then
  root=get(get(G.globals,"Accountant_SaveData"),identity.name)
  if get(get(root,"options"),"version")~="2.3" then return nil,"Load an Accountant 2.3 profile for this character first" end
  scope=identity.name; data=get(root,"data")
 elseif source=="AuctionFilterPlus" then scope="loaded settings"; data=get(G.globals,"afp_SavedSettings")
 elseif source=="IntensityAH" then scope="loaded settings"; data=get(G.globals,"IMA_Settings")
 elseif source=="SellValue" then scope="static vendor candidates"; data=get(G.globals,"SellValues")
 else return nil,"Unsupported import source" end
 if type(data)~="table" then return nil,"Source globals/scope not loaded. Disabled addons cannot expose saved files in game." end
 return {source=source,scope=scope,data=data,root=root,identity=identity.key,rows={},seen=0,rejected=0}
end
function U:Record(p,k,v)
 local row={source=p.source,scope=p.scope,key=atom(k),formatVersion=p.source=="Auctionator" and "price database v2" or p.source=="Auctioneer" and "AuctionConfig 30600 cached stats" or p.source=="Accountant" and "Accountant profile 2.3" or "Recognized source shape; addon version unverified",kind="legacy price",caveat="External statistic; not a current auction, sale or own history"}
 if p.source=="Auctionator" then
  if not F:Text(k,256) or not F:Int(v) or v<1 then return nil end
  row.total=v; row.quantity=1; row.caveat="Name only; variant, stack and item age unknown; source floor rounding"
 elseif p.source=="Auctioneer" then
  if not F:Text(k,128) or not string.find(k,"^%d+:%-?%d+:%d+$") or not G:IsFinite(v) or v<=0 or not F:Int(v*2) then return nil end
  local count=get(get(get(get(p.root,"stats"),"histcount"),p.scope),k); if not F:Int(count,100000000) or count<1 then return nil end
  row.total=v*2; row.quantity=2; row.count=count; row.caveat="Cached median, not a sale; dates unknown; observations are not unique auctions"
 elseif p.source=="aux" then
  if not F:Text(k,128) or not string.find(k,"^%d+:%-?%d+$") then return nil end
  local value=G.Comparison:AuxRecord(v,G.Compat:Epoch()); if not value then return nil end
  row.total=value.point.total; row.quantity=value.point.quantity; row.count=value.count; row.bucketAt=value.bucketAt; row.bucketEnd=value.bucketEnd; row.caveat="Weighted daily minima; quantity may mean charges; enchant/age and shared provenance uncertain"
 elseif p.source=="Accountant" then
  if not F:Text(k,64) or type(v)~="table" then return nil end
  local value=get(v,"Total"); local inc,out=get(value,"In"),get(value,"Out")
  if not F:Int(inc) or not F:Int(out) then return nil end
  row.kind="legacy cash summary"; row.input=inc; row.output=out; row.caveat="All-time source category summary, name-only profile; realm/faction and exact transaction dates unknown; excluded from cash ledger"
 elseif p.source=="SellValue" then
  local id=tonumber(k); if not F:Int(id) or id<1 or not F:Int(v) then return nil end
  row.key=string.format("%.0f",id); row.total=v; row.quantity=1; row.kind="vendor candidate"; row.caveat="Unverified third-party candidate, including known zero; NOT activated as Goblinomics vendor data. License and Octo semantics need review."
 else
  local allowed=p.source=="IntensityAH" and (k=="DropDown" or type(k)=="string" and string.find(k,"^duration%d+$")) or type(k)=="string" and string.find(k,"^afp_OptionButton_")
  if not allowed or (type(v)~="boolean" and not F:Int(v,1000) and not F:Text(v,100)) then return nil end
  row.kind="legacy setting"; row.text=atom(v); row.caveat="Inert source setting for comparison only; never executes a strategy or changes Goblinomics controls"
 end
 return self:Valid(row) and row or nil
end
function U:Preview(source)
 G.Work:Cancel(self.task); self.task=nil; self.preview=nil
 local p,why=self:Source(source); if not p then self.status=why; F:Notify(why); return nil,why end
 self.build=p; self.status="Reading loaded "..source.." data (bounded preview)..."; self:Schedule(); return true
end
function U:Schedule()
 self.task=G.Work:After(0,function() U.task=nil; U:Step() end)
 if not self.task then self.build=nil; self.status="Import work queue unavailable" end
end
function U:Step()
 local p=self.build; if not p then return end
 for i=1,100 do
  local good,k,v=pcall(next,p.data,p.cursor); if not good then self.build=nil; self.status="Source changed during preview; restart preview"; F:Notify(self.status); return end; p.cursor=k
  if k==nil then
   self.build=nil; p.data=nil; p.root=nil; self.preview=p
   self.status=string.format("%s preview: %d supported records; %d skipped. Review before Apply. Nothing imported yet.",p.source,table.getn(p.rows),p.rejected); F:Notify(self.status); return
  end
  p.seen=p.seen+1
  if p.seen>self.limit then self.build=nil; self.status="Source exceeds bounded import capacity; no partial import applied"; F:Notify(self.status); return end
  local row=self:Record(p,k,v); if row then row.signature=self:Signature(row); table.insert(p.rows,row) else p.rejected=p.rejected+1 end
 end
 self:Schedule()
end
function U:Apply(approved)
 local p=self.preview
 if approved~=true or not p or self.build then return nil,"Review a finished preview and explicitly Apply" end
 if p.identity~=G.Storage.identity.key then return nil,"Character changed; rebuild preview" end
 local store,why,fresh=self:Store(); if not store then return nil,why end
 local history=G.Storage.db.importRuns.history
 if history~=nil and not F:Array(history,20) then return nil,"Unsupported import audit preserved" end
 history=history or {}
 local records={}; local count=0; for k,v in pairs(store.records) do records[k]=v; count=count+1 end
 local retained=0
 for _,run in ipairs(history) do
  if type(run)~="table" or not F:Text(run.id,64) or not F:Array(run.changes,self.limit) then return nil,"Malformed import audit preserved" end
  retained=retained+table.getn(run.changes)
 end
 local changes={}; local seen={}
 for _,row in ipairs(p.rows) do
  if not self:Valid(row) or row.signature~=self:Signature(row) then return nil,"Preview validation failed; rebuild" end
  local id=string.len(row.source)..":"..row.source..string.len(row.scope)..":"..row.scope..row.key
  if seen[id] then return nil,"Duplicate source identity in preview" end; seen[id]=true
  if not records[id] or records[id].signature~=row.signature then
   if not records[id] then count=count+1 end
   if count>self.limit then return nil,"Imported summary capacity reached; nothing applied" end
   local copied={}; for k,v in pairs(row) do copied[k]=v end
   table.insert(changes,{id=id,before=records[id],after=copied}); records[id]=copied
  end
 end
 if retained+table.getn(changes)>self.limit then return nil,"Retained import audit capacity reached; nothing applied" end
 if table.getn(changes)==0 then self.status="Already imported; no duplicate records or cash created"; F:Notify(self.status); return true end
 if table.getn(history)>=20 then return nil,"Import audit capacity reached; prior imports preserved" end
 local auditID,reason=F:ID("import:"); if not auditID then return nil,reason end
 for _,run in ipairs(history) do if run.id==auditID then return nil,"Import audit sequence collision; records preserved" end end
 table.insert(history,{id=auditID,at=G.Compat:Epoch(),source=p.source,scope=p.scope,character=p.identity,changes=changes})
 G.Storage.db.legacySummaries.imports={version=1,records=records}; G.Storage.db.importRuns.history=history
 self.status=string.format("Imported %d isolated %s summaries; ledger and own prices unchanged",table.getn(changes),p.source); F:Notify(self.status); return true
end
function U:Rollback(id,approved)
 if approved~=true then return nil,"Explicit rollback approval required" end
 local store,why=self:Store(); if not store then return nil,why end
 local history=G.Storage.db.importRuns.history; if not F:Array(history,20) then return nil,"No supported import audit" end
 local run; for _,r in ipairs(history) do if r.id==id then run=r end end
 if not run or run.rolledBack or not F:Array(run.changes,self.limit) then return nil,"Choose an applied import run" end
 for _,c in ipairs(run.changes) do if store.records[c.id]~=c.after and (not store.records[c.id] or store.records[c.id].signature~=c.after.signature) then return nil,"Later import changed these records; roll it back first" end end
 for _,c in ipairs(run.changes) do store.records[c.id]=c.before end
 run.rolledBack=true; F:Notify("Import rolled back in its own namespace; cash and own prices unchanged"); return true
end

-- Compatible settings are a separate explicit operation from inert summaries.
-- Never translate name-only external prices into personal sales/cost memory.
local function same(a,b,depth)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 if (depth or 0)>8 then return false end
 for k,v in pairs(a) do if not same(v,b[k],(depth or 0)+1) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
function U:SettingsPreview()
 local p=self.preview
 if not p or self.build or p.identity~=G.Storage.identity.key then return nil,"Build a finished settings preview on this character first" end
 local values={}
 for _,row in ipairs(p.rows) do if not self:Valid(row) or row.signature~=self:Signature(row) then return nil,"Preview validation failed; rebuild" end; values[row.key]=row.text end
 if p.source=="AuctionFilterPlus" then
  local parts={}; local map={afp_OptionButton_HideNoBuyout="buyout > 0",afp_OptionButton_HideUnaffordable="affordable = true",afp_OptionButton_HideKnown="recipe != true",afp_OptionButton_StacksOf20="stack = 20",afp_OptionButton_StacksOf10="stack = 10",afp_OptionButton_StacksOf5="stack = 5"}
  local keys={}; for k in pairs(map) do table.insert(keys,k) end; table.sort(keys)
  for _,k in ipairs(keys) do if values[k]=="1" or values[k]=="true" then table.insert(parts,map[k]) end end
  if table.getn(parts)==0 then return nil,"No enabled compatible filters. Exact-name, colors and deal heuristics are not translated." end
  local expression=table.concat(parts," AND "); if not G.Search:Compile(expression) then return nil,"Mapped filter failed validation" end
  return {kind="search",source=p.source,expression=expression,description="Saved local filter: "..expression..". Exact-name, colors, sorting and heuristic deal flags remain unchanged."}
 elseif p.source=="IntensityAH" then
  local duration
  for k,v in pairs(values) do if string.find(k,"^duration%d+$") then
   local n=tonumber(v); if not F:Int(n,3) or n<1 then return nil,"Unsupported duration preserved" end
   if duration and duration~=n then return nil,"Different per-slot durations cannot become one global default. Choose a Goblinomics duration manually." end; duration=n
  end end
  if not duration then return nil,"No compatible saved duration. External pricing schemes are not translated." end
  return {kind="duration",source=p.source,duration=duration,description="Fallback sell duration: "..G.Posting.durations[duration].." minutes. Per-item choices take priority; no prices or external strategy functions are imported."}
 end
 return nil,"This source supplies summaries/candidates, not compatible controls"
end
function U:ApplySettings(name,approved)
 if approved~=true or not F:Writable() then return nil,"Review and explicitly approve the mapped settings" end
 local p,why=self:SettingsPreview(); if not p then return nil,why end
 local before,after,container
 if p.kind=="search" then
  if not F:Text(name,64) then return nil,"Enter a saved search name (1-64 characters)" end
  container=G.Storage.db.pricePreferences.searches
  if container~=nil and (type(container)~="table" or container.version~=1 or type(container.entries)~="table") then return nil,"Unsupported searches preserved" end
  before=container and container.entries[name]; after={query="",expression=p.expression,shopping=false,server={}}
  local count=0; for _ in pairs(container and container.entries or {}) do count=count+1 end
  if not before and count>=100 then return nil,"Saved search capacity reached" end
 else
  before=G.Storage.db.pricePreferences.importedDefaults
  if before~=nil and (type(before)~="table" or before.version~=1) then return nil,"Unsupported defaults preserved" end
  after={version=1,duration=p.duration,source=p.source}
 end
 if same(before,after) then return true,"Compatible settings already applied" end
 local runs=G.Storage.db.importRuns.settings
 if runs~=nil and not F:Array(runs,20) then return nil,"Unsupported settings audit preserved" end
 runs=runs or {}; if table.getn(runs)>=20 then return nil,"Settings import audit capacity reached" end
 local id,reason=F:ID("settings-import:"); if not id then return nil,reason end
 for _,run in ipairs(runs) do if run.id==id then return nil,"Settings audit collision preserved" end end
 local record={version=1,id=id,source=p.source,kind=p.kind,name=name,character=G.Storage.identity.key,at=G.Compat:Epoch(),before=G.Schema:CopyTree(before),after=G.Schema:CopyTree(after)}
 if p.kind=="search" then container=container or {version=1,entries={}}; container.entries[name]=after; G.Storage.db.pricePreferences.searches=container
 else G.Storage.db.pricePreferences.importedDefaults=after end
 table.insert(runs,record); G.Storage.db.importRuns.settings=runs
 F:Notify("Compatible settings applied with separate undo; no cash or personal prices imported"); return true
end
function U:RollbackSettings(id,approved)
 if approved~=true or not F:Writable() then return nil,"Explicit settings rollback required" end
 local runs=G.Storage.db.importRuns.settings; if not F:Array(runs,20) then return nil,"No supported settings audit" end
 local run; for _,r in ipairs(runs) do if r.id==id then run=r end end
 if not run or run.version~=1 or run.rolledBack or run.character~=G.Storage.identity.key or (run.kind~="search" and run.kind~="duration") then return nil,"Unsupported settings run preserved" end
 local container=G.Storage.db.pricePreferences.searches
 local value=run.kind=="search" and container and container.entries[run.name] or run.kind=="duration" and G.Storage.db.pricePreferences.importedDefaults
 if not same(value,run.after) then return nil,"Settings were changed later; preserve the newer choice" end
 if run.kind=="search" then container.entries[run.name]=G.Schema:CopyTree(run.before) else G.Storage.db.pricePreferences.importedDefaults=G.Schema:CopyTree(run.before) end
 run.rolledBack=true; F:Notify("Compatible settings restored; financial and market data unchanged"); return true
end
