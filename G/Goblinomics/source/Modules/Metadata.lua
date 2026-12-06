-- Bounded, demand-driven metadata for actual listed items; no item-ID sweeps.
local G=Goblinomics
local M={cache={},queue={},pending={},waiting={},count=0,limit=1000}
G.Metadata=M
local function plain(s)
 if type(s)~="string" then return nil end
 s=string.gsub(s,"|c%x%x%x%x%x%x%x%x",""); return string.gsub(s,"|r","")
end
function M:Read(row)
 local result={}; local fn=G.globals.GetItemInfo
 if type(fn)~="function" then return result end
 local ok,name,link,quality,level,a,b=pcall(fn,row.itemKey)
 if not ok or type(name)~="string" then result.waiting=true; return result end
 local classes={}; if type(G.globals.GetAuctionItemClasses)=="function" then local good,values=pcall(function() return {G.globals.GetAuctionItemClasses()} end); if good then classes=values end end
 local recipe=classes[8]; local kind
 for _,label in ipairs(classes) do if label==a then kind=a elseif label==b then kind=b end end
 if kind and recipe and kind~=recipe then result.recipe=false end
 if not self.tip then
  local good,tip=pcall(CreateFrame,"GameTooltip","GoblinomicsMetadataTooltip",UIParent,"GameTooltipTemplate")
  if not good then return result end; self.tip=tip
 end
 local tip=self.tip; local lines={}
 local good=pcall(function()
  tip:SetOwner(UIParent,"ANCHOR_NONE"); if tip.ClearLines then tip:ClearLines() end; tip:SetHyperlink(row.itemKey)
  local n=tip.GetNumLines and tip:GetNumLines()
  if not G.Auction:Integer(n,100) or n<1 then return end
  for i=1,n do
   local left=G.globals["GoblinomicsMetadataTooltipTextLeft"..i]; local right=G.globals["GoblinomicsMetadataTooltipTextRight"..i]
   if left and left.GetText then local value=plain(left:GetText()); if value then table.insert(lines,value) end end
   if right and right.GetText then local value=plain(right:GetText()); if value then table.insert(lines,value) end end
  end
 end)
 pcall(tip.Hide,tip)
 if good and table.getn(lines)>0 and plain(name)==lines[1] then
  result.tooltip=string.sub(table.concat(lines,"\n"),1,8192)
  if kind==recipe and recipe and table.getn(lines)>1 then
   local known=plain(G.globals.ITEM_SPELL_KNOWN)
   if known and known~="" then result.recipe=false; for _,line in ipairs(lines) do if line==known then result.recipe=true end end end
  end
 end
 return result
end
function M:Request(row)
 if type(row)~="table" or not G.Compat:TooltipItemString(row.itemKey) then return nil end
 local found=self.cache[row.itemKey]; if found then return found end
 if not self.pending[row.itemKey] and self.count<self.limit then
  self.pending[row.itemKey]=true; self.count=self.count+1; table.insert(self.queue,{itemKey=row.itemKey,itemID=row.itemID,name=row.name}); self:Schedule()
 end
 return nil
end
function M:Schedule()
 if self.task or table.getn(self.queue)==0 then return end
 self.task=G.Work:After(0,function()
  M.task=nil
  for i=1,2 do
   local row=table.remove(M.queue,1); if not row then break end
   local ok,result=pcall(M.Read,M,row); result=ok and result or {}
   M.cache[row.itemKey]=result; M.pending[row.itemKey]=nil
   if result.waiting and row.itemID then M.waiting[row.itemID]=M.waiting[row.itemID] or {}; M.waiting[row.itemID][row.itemKey]=row end
  end
  if G.TradeUI and G.TradeUI.frame and G.TradeUI.frame:IsShown() then G.TradeUI:Refresh() end
  M:Schedule()
 end)
end
function M:Initialize()
 if self.initialized then return end; self.initialized=true
 G.Events:Subscribe("GET_ITEM_INFO_RECEIVED",function(event,id,success)
  if success==true or success==1 then local rows=M.waiting[id]; if rows then M.waiting[id]=nil; for _,row in pairs(rows) do M.cache[row.itemKey]=nil; M.pending[row.itemKey]=true; table.insert(M.queue,row) end; M:Schedule() end end
 end,true)
 G.Events:Subscribe("SPELLS_CHANGED",function() G.Work:Cancel(M.task); M.task=nil; M.cache={}; M.waiting={}; M.pending={}; M.queue={}; M.count=0 end)
end
