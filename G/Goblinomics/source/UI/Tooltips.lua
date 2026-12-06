-- Optional decorations chain native/third-party methods. Never query the AH or scan vendor prices.
local G=Goblinomics
local F=G.Finance
local U={installed={},limit=1000}
G.Tooltips=U
local function pack(...) return arg end
function U:Lines(item)
 local _,_,id=string.find(item,"^item:(%d+)"); if not id then return {} end
 local stamp=tostring(G.Market.generation)..":"..tostring(G.Market.building)..":"..table.getn(G.Market.index)..":"..tostring(G.Inventory.revision)..":"..tostring(G.Storage.identity and G.Storage.identity.key)
 if self.stamp~=stamp or self.db~=G.Storage.db then self.cache={}; self.cacheCount=0; self.stamp=stamp; self.db=G.Storage.db end
 local currentVendor=G.Vendor:Lookup(tonumber(id)); local old=self.cache[item]
 if old and old.vendor==currentVendor then return old.lines end
 local lines={"|cffffd700Goblinomics|r"}; local money=function(n) return G.FinanceUI:Money(n) end
 local vendor=G.Vendor:Lookup(tonumber(id)); table.insert(lines,G:Text("TIP_VENDOR")..": "..money(vendor))
 local latest
 for _,entry in ipairs(G.Market.index) do if entry.itemKey==item and entry.latest and entry.latest.low and (not latest or (entry.latest.at or 0)>(latest.latest.at or 0)) then latest=entry end end
 if latest then table.insert(lines,G:Text("TIP_AH")..": "..money(latest.latest.low.total).." / "..latest.latest.low.quantity.." ("..tostring(G.Compat:SafeCall("date","%Y-%m-%d %H:%M",latest.latest.at) or "?")..")")
 else table.insert(lines,G:Text("TIP_AH")..": "..G:Text("UNKNOWN")) end
 if latest then
  local history=G.Pricing:Historical(latest.days,G.Compat:Epoch()); local historical=history and G.Pricing:Total(history,latest.quantity)
  table.insert(lines,G:Text("TIP_HISTORY")..": "..money(historical).." / "..latest.quantity)
  local quote=G.Posting:Quote({itemKey=item},latest.quantity,{strategy="Smart Pricing"},true)
  table.insert(lines,G:Text("TIP_RECOMMEND")..": "..money(quote.total).." / "..latest.quantity.." ("..tostring(quote.confidence or "low")..")")
 end
 local pool=G.Inventory:Pool(item)
 if pool then table.insert(lines,G:Text("TIP_COST")..": "..(pool.unknownN==0 and money(pool.cost).." / "..pool.quantity or G:Text("UNKNOWN")))
 else table.insert(lines,G:Text("TIP_COST")..": "..G:Text("UNKNOWN")) end
 if not self.cache[item] then self.cacheCount=self.cacheCount+1 end
 if self.cacheCount>self.limit then self.cache={}; self.cacheCount=1 end
 self.cache[item]={vendor=currentVendor,lines=lines}; return lines
end
function U:Decorate(tip,item,quantity,bagged)
 if G.BetaAccess.allowed~=true then return end
 local basic=bagged and G.Storage:GetSetting("bagPriceTooltips")
 local detailed=G.Storage:GetSetting("tooltipPrices")
 if not (basic or detailed) or not G.Compat:TooltipItemString(item) then return end
 local lines=basic and self:BagLines(item,quantity) or self:Lines(item)
 for _,line in ipairs(lines) do tip:AddLine(line,1,1,1) end
 if basic and detailed then
  local extra=self:Lines(item)
  for i=4,table.getn(extra) do tip:AddLine(extra[i],1,1,1) end
 end
 tip:Show()
end
function U:Wrap(tip,name,link)
 local original=tip[name]
 if type(original)~="function" or self.installed[name] then return end
 self.installed[name]=original
 tip[name]=function(...)
  -- The outermost wrapped call decorates once even when pfUI delegates between methods.
  local outer=not U.busy; if outer then U.busy=true end
  local values=pack(pcall(original,unpack(arg)))
  if outer then U.busy=false end
  if not values[1] then error(values[2]) end
  if outer and (G.Storage:GetSetting("tooltipPrices") or (name=="SetBagItem" and G.Storage:GetSetting("bagPriceTooltips"))) then
   local ok,item,quantity,bagged=pcall(link,unpack(arg))
   if ok and item then
    local done=pcall(U.Decorate,U,tip,item,quantity,bagged)
    if not done then
     U.disabled=true
     if bagged then G.Storage:SetSetting("bagPriceTooltips",false) end
     if G.Storage:GetSetting("tooltipPrices") then G.Storage:SetSetting("tooltipPrices",false) end
     F:Notify("Price tooltip decoration disabled after a compatibility error; native tooltip retained")
    end
   end
  end
  for i=1,values.n-1 do values[i]=values[i+1] end
  values[values.n]=nil; values.n=values.n-1
  return unpack(values)
 end
end
function U:Initialize()
 if self.initialized then return end; self.initialized=true
 local tip=G.globals.GameTooltip
 if not tip then return end
 self:Wrap(tip,"SetHyperlink",function(owner,link) return G.Compat:TooltipItemString(link) end)
 self:Wrap(tip,"SetBagItem",function(owner,bag,slot)
  local link=G.Compat:SafeCall("GetContainerItemLink",bag,slot)
  local texture,count=G.Compat:SafeCall("GetContainerItemInfo",bag,slot)
  if link~=G.Compat:SafeCall("GetContainerItemLink",bag,slot) then return nil end
  if not G.Auction:Integer(count,100000) or count<1 then count=nil end
  return G.Compat:TooltipItemString(link),count,true
 end)
end
