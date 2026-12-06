-- Shared finance presentation, usable without an auctioneer or another addon.
local G=Goblinomics
local F=G.Finance
local U={instances={},view="overview",period="all",scope="character",serial=0}
G.FinanceUI=U
local function text(parent,value,x,y,width,large)
 local t=parent:CreateFontString(nil,"ARTWORK",large and "GameFontNormalLarge" or "GameFontHighlightSmall")
 t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); t:SetWidth(width); t:SetJustifyH("LEFT"); t:SetText(value); return t
end
local function button(parent,value,x,y,width,fn)
 U.serial=U.serial+1; local b=CreateFrame("Button","GoblinomicsFinanceControl"..U.serial,parent,"UIPanelButtonTemplate2")
 b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetWidth(width); b:SetHeight(22); b:SetText(value); b:SetScript("OnClick",fn); G.Theme:Register(b,"button"); return b
end
local function input(parent,x,y,width,max)
 U.serial=U.serial+1; local b=CreateFrame("EditBox","GoblinomicsFinanceInput"..U.serial,parent,"InputBoxTemplate")
 b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetWidth(width); b:SetHeight(22); b:SetAutoFocus(false); b:SetMaxLetters(max or 128); b:SetText("")
 b:SetScript("OnEscapePressed",function() b:ClearFocus() end); b:SetScript("OnEnterPressed",function() b:ClearFocus(); U:Refresh() end); G.Theme:Register(b,"edit"); return b
end
local function money(parent,x,y)
 local result={fields={input(parent,x,y,70,12),input(parent,x+86,y,36,2),input(parent,x+137,y,36,2)}}
 result.labels={text(parent,"g",x+73,y-5,10),text(parent,"s",x+124,y-5,10),text(parent,"c",x+176,y-5,10)}
 function result:Get()
  local g,s,c=self.fields[1]:GetText(),self.fields[2]:GetText(),self.fields[3]:GetText()
  if g=="" and s=="" and c=="" then return nil end
  g=tonumber(g=="" and "0" or g); s=tonumber(s=="" and "0" or s); c=tonumber(c=="" and "0" or c)
  if not F:Int(g) or not F:Int(s,99) or not F:Int(c,99) then return nil end
  local value=g*10000+s*100+c; return F:Int(value) and value or nil
 end
 return result
end
function U:Money(n)
 if not F:Signed(n) then return G:Text("UNKNOWN") end
 local value=math.abs(n); return (n<0 and "-" or "")..string.format("%.0fg %02ds %02dc",math.floor(value/10000),math.floor(math.mod(value,10000)/100),math.mod(value,100))
end
function U:Notice(ok,why) self.notice=ok and (type(ok)=="string" and ok or G:Text("FIN_SAVED")) or why or G:Text("FIN_NO_CHANGE"); self:Refresh() end
function U:Menu(parent,values,callback)
 if self.menu then self.menu:Hide() end
 if not self.menu then
  self.menu=CreateFrame("Frame","GoblinomicsFinanceMenu",UIParent); self.menu:SetFrameStrata("DIALOG"); self.menu:SetWidth(430); self.menu.buttons={}; G.Theme:Register(self.menu,"window")
  for i=1,20 do
   local row=i; self.menu.buttons[i]=button(self.menu,"",16+math.mod(i-1,2)*205,-16-math.floor((i-1)/2)*27,198,function() local selected=U.menu.values[row]; U.menu:Hide(); U.menu.callback(selected) end)
  end
 end
 self.menu:ClearAllPoints(); self.menu:SetPoint("CENTER",UIParent,"CENTER",0,0); self.menu.values=values; self.menu.callback=callback; self.menu:SetHeight(42+math.ceil(table.getn(values)/2)*27)
 for i,b in ipairs(self.menu.buttons) do if values[i] then local label=type(values[i])=="table" and values[i].label or G.L["CATEGORY_"..string.upper(values[i])] or values[i]; b:SetText(label); b:Show() else b:Hide() end end
 self.menu:Show(); G.Theme:Apply()
end
function U:Confirm(message,fn)
 self:Menu(UIParent,{{label=G:Text("FIN_CONFIRM"),confirm=true},{label=G:Text("CANCEL")}},function(v) if v.confirm then fn() end end)
 self.notice=message; self:Refresh()
end
function U:Form(title,spec,callback)
 if not self.form then
  local f=CreateFrame("Frame","GoblinomicsFinanceForm",UIParent); self.form=f; f:SetPoint("CENTER",UIParent,"CENTER",0,0); f:SetWidth(600); f:SetFrameStrata("DIALOG"); G.Theme:Register(f,"window")
  f.title=text(f,"",20,-18,555,true); f.error=text(f,"",22,-400,550); f.controls={}
  for i=1,6 do
   local row={label=text(f,"",22,-58-(i-1)*60,550),input=input(f,26,-80-(i-1)*60,510,128),money=money(f,26,-80-(i-1)*60)}; f.controls[i]=row
  end
  f.save=button(f,G:Text("FIN_CONFIRM"),22,-400,180,function()
   local values={}
   for i,field in ipairs(U.form.spec) do
    local row=U.form.controls[i]; local value
    if field.type=="money" then value=row.money:Get() else value=row.input:GetText() end
    if field.type=="quantity" then value=tonumber(value); if not F:Int(value,1000000) or value<1 then U.form.error:SetText(G:Text("FIN_BAD_QUANTITY")); U:Notice(nil,G:Text("FIN_BAD_QUANTITY")); return end end
    if field.type=="money" and value==nil and not field.optional then U.form.error:SetText(G:Text("FIN_ENTER_COST")); U:Notice(nil,G:Text("FIN_ENTER_COST")); return end
    values[field.key]=value
   end
   local ok,why=U.form.callback(values); if ok then U.form:Hide() else U.form.error:SetText(why or G:Text("FIN_NO_CHANGE")) end; U:Notice(ok,why)
  end)
  f.cancel=button(f,G:Text("CANCEL"),214,-400,150,function() f:Hide() end)
  if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsFinanceForm") end
 end
 local f=self.form; f.spec=spec; f.callback=callback; f.error:SetText(""); f.title:SetText(title); f:SetHeight(100+table.getn(spec)*60)
 for i,row in ipairs(f.controls) do
  local field=spec[i]; row.label:Hide(); row.input:Hide(); for _,b in ipairs(row.money.fields) do b:Hide() end; for _,b in ipairs(row.money.labels) do b:Hide() end
  if field then
   row.label:SetText(field.label); row.label:Show()
   if field.type=="money" then
    local value=field.value
    for n,b in ipairs(row.money.fields) do b:SetText(value~=nil and tostring(n==1 and math.floor(value/10000) or n==2 and math.floor(math.mod(value,10000)/100) or math.mod(value,100)) or ""); b:Show() end
    for _,b in ipairs(row.money.labels) do b:Show() end
   else row.input:SetText(tostring(field.value or "")); row.input:Show() end
  end
 end
 f.error:ClearAllPoints(); f.error:SetPoint("TOPLEFT",f,"TOPLEFT",22,-(f:GetHeight()-58))
 local y=-(f:GetHeight()-36); f.save:ClearAllPoints(); f.save:SetPoint("TOPLEFT",f,"TOPLEFT",22,y); f.cancel:ClearAllPoints(); f.cancel:SetPoint("TOPLEFT",f,"TOPLEFT",214,y)
 local w,h=G.MarketUI:Viewport(); local scale=G.Storage:GetSetting("scale") or 1; if w and h then scale=math.min(scale,(w-32)/600,(h-32)/f:GetHeight()) end; f:SetScale(math.max(0.1,scale)); f:Show(); G.Theme:Apply()
end
function U:Dates()
 self:Form(G:Text("FIN_CUSTOM"),{{key="from",label="From (YYYY-MM-DD)",value=self.from or ""},{key="to",label="To (YYYY-MM-DD)",value=self.to or ""}},function(values)
  if not F:Date(values.from) or not F:Date(values.to) or values.from>values.to then return nil,"Use a valid YYYY-MM-DD date range" end
  U.from=values.from; U.to=values.to; U.period="custom"; U:ResetPages(); return true
 end)
end
function U:OpeningDialog(v)
 local selected=self.selected; if not selected or not selected.key then return end
 local key=selected.key; local snapshot,why=G.Inventory:Observe("bags"); if not snapshot then self:Notice(nil,why); return end
 local quantity=snapshot.totals[key]; if not quantity then self:Notice(nil,G:Text("FIN_SELECT")); return end
 self:Form(G:Text("FIN_OPENING_REVIEW").." ("..quantity..")",{{key="cost",label=G:Text("FIN_OPENING_UNKNOWN"),type="money",optional=true,value=v.amount:Get()}},function(values) return G.Inventory:SetOpening(key,values.cost,true,quantity) end)
end
function U:SaleDialog(v)
 local selected=self.selected; if not selected or not selected.key then return end
 local key=selected.key; local cashID=self.cashID; local cash,why=G.Ledger:Find(cashID); if not cash then self:Notice(nil,why); return end
 self:Form(G:Text("FIN_SALE_REVIEW").." ("..self:Money(cash.delta)..")",{
  {key="quantity",label=G:Text("FIN_SOLD_UNITS"),type="quantity",value=v.quantity:GetText()},
  {key="net",label=G:Text("FIN_SALE_NET"),type="money",value=v.amount:Get()},
  {key="gross",label=G:Text("FIN_GROSS_OPTIONAL"),type="money",optional=true},
  {key="deposit",label=G:Text("FIN_RETURNED_OPTIONAL"),type="money",optional=true}
 },function(values) return G.Inventory:Sale(key,values.quantity,values.net,cashID,true,values.gross,values.deposit) end)
end
function U:TransferDialog(selected)
 local identity=G.Storage.identity; local values={}
 for key,c in pairs(G.Storage.db.characters) do if key~=identity.key and type(c)=="table" and c.realm==identity.realm and c.faction==identity.faction and table.getn(values)<18 then table.insert(values,{label=c.name,id=key}) end end
 if table.getn(values)==0 then self:Notice(nil,G:Text("FIN_NO_ALT")); return end
 self:Menu(UIParent,values,function(target)
  U:Form(G:Text("FIN_TRANSFER_CONFIRM").." "..target.label,{{key="quantity",label=G:Text("FIN_TRANSFER_UNITS"),type="quantity",value=1}},function(v)
   local reference,why=F:ID("manual-transfer:"); if not reference then return nil,why end
   return G.Inventory:Transfer(selected.key,v.quantity,target.id,reference,true)
  end)
 end)
end
function U:CraftDialog(selected)
 local inputs={}; local output=selected.key; local outputName=selected.name
 local function add()
  local store,why=G.Inventory:Store(false); if why then U:Notice(nil,why); return end
  local snapshot=G.Inventory:Snapshot("bags"); local values={}
  local pools=store and store.characters[G.Storage.identity.key] or {}
  for key,pool in pairs(pools) do if pool.quantity>0 and table.getn(values)<17 then local meta=snapshot and snapshot.items[key]; table.insert(values,{label=(meta and meta.name or key).." x"..pool.quantity,key=key}) end end
  table.insert(values,{label=G:Text("FIN_CRAFT_FINISH"),finish=true})
  U:Menu(UIParent,values,function(choice)
   if choice.finish then
    U:Form(G:Text("FIN_CRAFT_CONFIRM").." "..outputName,{{key="quantity",label=G:Text("FIN_CRAFT_OUTPUT"),type="quantity",value=1}},function(v) local ref,reason=F:ID("manual-craft:"); if not ref then return nil,reason end; return G.Inventory:Craft(inputs,output,v.quantity,ref,true) end)
   elseif table.getn(inputs)>=10 then U:Notice(nil,"Up to 10 ingredients per manual recipe")
   else U:Form(choice.label,{{key="quantity",label=G:Text("FIN_CRAFT_INPUT"),type="quantity",value=1}},function(v) table.insert(inputs,{key=choice.key,quantity=v.quantity}); add(); return true end) end
  end)
 end
 add()
end
function U:Options() return {period=self.period,scope=self.scope,from=self.from,to=self.to,category=self.view=="cash" and self.cashCategory or nil} end
function U:SelectCash()
 local rows,why=G.Ledger:Rows({limit=18}); if not rows then self:Notice(nil,why); return end
 local values={}; for _,row in ipairs(rows) do if (row.category=="uncategorized" or row.category=="auction_sale" or row.category=="auction_purchase") and table.getn(values)<18 then table.insert(values,{label=string.sub(row.id.." "..self:Money(row.delta),1,64),id=row.id}) end end
 if table.getn(values)==0 then self:Notice(nil,G:Text("FIN_NO_CASH")); return end
 self:Menu(UIParent,values,function(v) U.cashID=v.id; U:Refresh() end)
end
function U:Create(parent,standalone)
 local f=CreateFrame("Frame",standalone and "GoblinomicsLedgerFrame" or nil,parent); local v={frame=f,page=1,rows={},standalone=standalone}; table.insert(self.instances,v)
 if standalone then
  self.frame=f; if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsLedgerFrame") end; f:SetWidth(1040); f:SetHeight(690); f:SetPoint("CENTER",UIParent,"CENTER",0,0); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart",function() f:StartMoving() end); f:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
  G.Theme:Register(f,"window"); text(f,"Goblinomics — "..G:Text("FINANCE"),22,-20,700,true)
  button(f,G:Text("CLOSE"),918,-16,100,function() f:Hide() end)
 else f:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0) end
 v.body=CreateFrame("Frame",nil,f); v.body:SetPoint("TOPLEFT",f,"TOPLEFT",standalone and 20 or 0,standalone and -58 or 0)
 v.tabs={}; for i,name in ipairs({"overview","cash","stock","results","mail","imports"}) do local view=name; v.tabs[name]=button(v.body,G:Text("FIN_"..string.upper(name)),(i-1)*106,0,100,function() U:ChooseView(view) end) end
 v.scope=button(v.body,"",646,0,150,function() U.scope=U.scope=="realm" and "character" or "realm"; U:ResetPages(); U:Refresh() end)
 v.refresh=button(v.body,G:Text("REFRESH"),806,0,110,function() if U.view=="overview" or U.view=="cash" or U.view=="results" then U.notice=nil; U:Refresh() else local ok,why=G.Inventory:Observe("bags"); U:Notice(ok,why) end end)
 v.periods={}; for i,name in ipairs({"today","week","month","all","custom"}) do local period=name; v.periods[name]=button(v.body,G:Text("FIN_"..string.upper(name)),(i-1)*96,-32,90,function() if period=="custom" then U:Dates() else U.period=period; U:ResetPages(); U:Refresh() end end) end
 v.clearCategory=button(v.body,G:Text("FIN_ALL_CATEGORIES"),490,-32,160,function() U:ChooseView("cash") end)
 v.source=button(v.body,G:Text("FIN_SOURCE"),0,-32,180,function() U:Menu(v.body,G.Imports.sources,function(source) U.source=source; U:Refresh() end) end)
 v.preview=button(v.body,G:Text("FIN_PREVIEW"),188,-32,120,function() local ok,why=G.Imports:Preview(U.source or "Auctionator"); U:Notice(ok,why) end)
 v.apply=button(v.body,G:Text("FIN_APPLY"),316,-32,120,function() local ok,why=G.Imports:Apply(true); U:Notice(ok,why) end)
 v.rollback=button(v.body,G:Text("FIN_ROLLBACK"),444,-32,160,function() local h=G.Storage.db and G.Storage.db.importRuns.history; local values={}; for i=table.getn(h or {}),1,-1 do if not h[i].rolledBack and table.getn(values)<18 then table.insert(values,{label=h[i].id.." "..h[i].source,id=h[i].id}) end end; for _,run in ipairs(G.Storage.db.importRuns.settings or {}) do if not run.rolledBack and table.getn(values)<18 then table.insert(values,{label=run.id.." "..run.source,id=run.id,settings=true}) end end; U:Menu(v.body,values,function(value) if value.settings then U:Notice(G.Imports:RollbackSettings(value.id,true)) else U:Notice(G.Imports:Rollback(value.id,true)) end end) end)
 v.useSettings=button(v.body,G:Text("FIN_USE_SETTINGS"),612,-32,185,function()
  local preview,why=G.Imports:SettingsPreview(); if not preview then U:Notice(nil,why); return end
  U:Form(G:Text("FIN_USE_SETTINGS"),{{key="name",label=preview.description,value="Imported "..preview.source}},function(values) return G.Imports:ApplySettings(values.name,true) end)
 end)
 v.location=button(v.body,G:Text("FIN_LOCATION"),240,-32,150,function() U:Menu(v.body,{{label=G:Text("FIN_BAGS"),id="bags"},{label=G:Text("FIN_BANK"),id="bank"},{label=G:Text("FIN_MAIL"),id="mail"},{label=G:Text("TAB_AUCTIONS"),id="auction"}},function(choice) U.location=choice.id; U.selected=nil; U:Refresh() end) end)
 v.character=button(v.body,G:Text("FIN_CHARACTER"),398,-32,180,function()
  local identity=G.Storage.identity; local values={}
  for key,c in pairs(G.Storage.db and G.Storage.db.characters or {}) do if type(c)=="table" and identity and c.realm==identity.realm and c.faction==identity.faction and table.getn(values)<18 then table.insert(values,{label=c.name,id=key}) end end
  U:Menu(v.body,values,function(choice) U.stockCharacter=choice.id; U.selected=nil; U:Refresh() end)
 end)
 v.moreStock=button(v.body,G:Text("FIN_STOCK_ACTIONS"),586,-32,185,function()
  local selected=U.selected; if not selected or not selected.key then return end
  U:Menu(v.body,{{label=G:Text("FIN_TRANSFER"),id="transfer"},{label=G:Text("FIN_CRAFT"),id="craft"},{label=G:Text("FIN_VENDOR_MANUAL"),id="vendor"},{label=G:Text("FIN_CLASSIC_VENDOR"),id="classic"},{label=G:Text("FIN_CLASSIC_DISABLE"),id="disableClassic"}},function(choice) if choice.id=="transfer" then U:TransferDialog(selected) elseif choice.id=="craft" then U:CraftDialog(selected) elseif choice.id=="disableClassic" then U:Notice(G.Vendor:DisableClassic(true)) elseif choice.id=="classic" then
   U:Form(G:Text("FIN_CLASSIC_VENDOR"),{{key="positive",label=G:Text("FIN_CLASSIC_POSITIVE")},{key="zero",label=G:Text("FIN_CLASSIC_ZERO")}},function(v) return G.Vendor:VerifyClassic(tonumber(v.positive),tonumber(v.zero),true) end)
  else
   local _,_,id=string.find(selected.key,"^item:(%d+)"); id=tonumber(id)
   U:Form(G:Text("FIN_VENDOR_MANUAL"),{{key="value",label=G:Text("FIN_VENDOR_UNIT"),type="money",value=G.Vendor:Known(id)}},function(values) return G.Vendor:SetManual(id,values.value,true) end)
  end end)
 end)
 v.receiptRules=button(v.body,G:Text("FIN_RECEIPT_RULES"),0,-32,230,function()
  local mail,why=G.Mail:Store(false); local snap=mail and mail.characters[G.Storage.identity.key]; local values={}
  for fingerprint,group in pairs(snap and snap.groups or {}) do if group.sourceKey and table.getn(values)<17 then table.insert(values,{label=group.sender..": "..group.subject,fingerprint=fingerprint}) end end
  table.insert(values,{label=G:Text("FIN_CLEAR_RECEIPT_RULES"),clear=true})
  U:Menu(v.body,values,function(choice)
   if choice.clear then U:Notice(G.Reconcile:ClearSources(true)) else U:Confirm(G:Text("FIN_RECEIPT_APPROVE").." "..choice.label,function() U:Notice(G.Reconcile:ApproveSource(choice.fingerprint,true)) end) end
  end)
 end)
 v.summary=text(v.body,"",0,-67,950); v.head=text(v.body,"",0,-102,950)
 v.list=CreateFrame("Frame",nil,v.body); v.list:SetPoint("TOPLEFT",v.body,"TOPLEFT",0,-126); G.Theme:Register(v.list,"panel")
 for i=1,32 do
  local row=i; local b=CreateFrame("Button",nil,v.list); b:SetPoint("TOPLEFT",v.list,"TOPLEFT",6,-5-(i-1)*25); b:SetHeight(24)
  b.label=text(b,"",6,-5,480); b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  b:SetScript("OnClick",function()
   local selected=v.data and v.data[(U.view=="cash" and 0 or (v.page-1)*v.pageSize)+row]
   if selected~=U.selected then for _,instance in ipairs(U.instances) do for _,field in ipairs(instance.amount.fields) do field:SetText("") end; instance.quantity:SetText(tostring(selected and (selected.quantity and selected.quantity>0 and selected.quantity or selected.accountedQuantity) or 1)) end end
   U.selected=selected; if selected and selected.delta then U.cashID=selected.id end; U.notice=nil; U:Refresh()
  end)
  v.rows[i]=b
 end
 v.detail=CreateFrame("Frame",nil,v.body); G.Theme:Register(v.detail,"panel")
 v.title=text(v.detail,"",12,-12,345,true); v.info=text(v.detail,"",12,-44,345)
 v.action=button(v.detail,G:Text("FIN_CATEGORY"),12,-118,180,function() if not U.selected or not U.selected.id then return end; U:Menu(v.detail,G.Ledger.categories,function(category) U:Notice(G.Ledger:Categorize(U.selected.id,category)) end) end)
 v.cash=button(v.detail,G:Text("FIN_CHOOSE_CASH"),12,-150,230,function() U:SelectCash() end)
 v.amountLabel=text(v.detail,G:Text("FIN_AMOUNT_LABEL"),12,-166,315)
 v.amount=money(v.detail,12,-184); v.quantity=input(v.detail,212,-184,72,6); v.quantity:SetText("1")
 v.receive=button(v.body,G:Text("FIN_RECEIVED"),0,-32,230,function() local selected=U.selected; if not selected or not selected.key then return end; U:Confirm(G:Text("FIN_RECEIVED_CONFIRM"),function() U:Notice(G.Inventory:Receive(selected.key,tonumber(v.quantity:GetText()),U.cashID,true)) end) end)
 v.basis=button(v.detail,G:Text("FIN_OPENING"),12,-216,315,function() U:OpeningDialog(v) end)
 v.sale=button(v.detail,G:Text("FIN_SALE"),12,-246,315,function() U:SaleDialog(v) end)
 v.match=button(v.detail,G:Text("FIN_MATCH_MAIL"),12,-118,315,function() local selected=U.selected; if not selected or not selected.id then return end; local values={"mail","auction_sale","refund","transfer","auction_purchase"}; U:Menu(v.detail,values,function(category) U:Confirm(G:Text("FIN_MAIL_CONFIRM"),function() U:Notice(G.Mail:Match(selected.id,U.cashID,category,true)) end) end) end)
 v.previous=button(v.body,G:Text("PREVIOUS"),0,-410,105,function() v.page=math.max(1,v.page-1); U:Refresh() end)
 v.next=button(v.body,G:Text("NEXT"),115,-410,105,function() v.page=v.page+1; U:Refresh() end)
 v.pageText=text(v.body,"",230,-415,180)
 v.export=button(v.body,G:Text("FIN_EXPORT"),420,-410,160,function() U:Export() end)
 v.status=text(v.body,"",0,-448,950)
 self:CreateOverview(v)
 f:SetScript("OnShow",function() U:Refresh() end); f:Hide(); return v
end
function U:Data(instance)
 if self.view=="cash" then local options=self:Options(); if instance then options.limit=instance.pageSize; options.offset=(instance.page-1)*instance.pageSize end; return G.Ledger:Rows(options)
 elseif self.view=="stock" then
  local snapshot=G.Inventory:Snapshot(self.location or "bags",self.stockCharacter); local rows={}; local seen={}
  local store,why=G.Inventory:Store(false); if why then return nil,why end
  local pools=store and store.characters[self.stockCharacter or G.Storage.identity.key] or {}
  for key,q in pairs(snapshot and snapshot.totals or {}) do local item=snapshot.items[key] or {}; table.insert(rows,{key=key,quantity=q,accountedQuantity=pools[key] and pools[key].quantity,name=item.name or key}); seen[key]=true end
  if self.location==nil or self.location=="bags" then for key,pool in pairs(pools or {}) do if not seen[key] and pool.quantity>0 then table.insert(rows,{key=key,quantity=0,accountedQuantity=pool.quantity,name=pool.name or key}) end end end
  table.sort(rows,function(a,b) return a.name<b.name end); return rows
 elseif self.view=="results" then return G.Inventory:Results(self:Options())
 elseif self.view=="mail" then return G.Mail:Events()
 else return G.Imports.preview and G.Imports.preview.rows or {} end
end
function U:Visible(v)
 if not v.frame:IsShown() then return false end
 if v.standalone then return true end
 return G.MarketUI.frame and G.MarketUI.frame:IsShown() and G.MarketUI.view=="finance"
end
function U:RefreshOne(v)
 if not self:Visible(v) then return end
 local width,height
 if v.standalone then width=v.frame:GetWidth()-40; height=v.frame:GetHeight()-80
 else width=G.MarketUI.frame:GetWidth()-48; height=G.MarketUI.frame:GetHeight()-228; v.frame:SetWidth(width); v.frame:SetHeight(height) end
 v.body:SetWidth(width); v.body:SetHeight(height)
 if self.view=="overview" then self:RefreshOverview(v,width,height); return end
 v.overview.frame:Hide(); v.overview.caption:Hide()
 for _,widget in ipairs({v.summary,v.head,v.list,v.detail,v.previous,v.next,v.pageText}) do widget:Show() end
 if self.view=="cash" and self.cashCategory then v.clearCategory:Show() else v.clearCategory:Hide() end
 local right=math.min(365,math.floor(width*0.44)); local left=width-right-16
 local listH=math.max(145,height-190); v.pageSize=math.max(4,math.min(32,math.floor((listH-10)/25)))
 v.head:SetWidth(left); v.summary:SetWidth(width); v.list:SetWidth(left); v.list:SetHeight(listH); v.detail:ClearAllPoints(); v.detail:SetPoint("TOPLEFT",v.body,"TOPLEFT",left+12,-96); v.detail:SetWidth(right); v.detail:SetHeight(math.max(270,height-126))
 for _,t in ipairs({v.title,v.info}) do t:SetWidth(right-24) end
 local stock=self.view=="stock"; local mail=self.view=="mail"; local cash=self.view=="cash"; local results=self.view=="results"; local imports=self.view=="imports"
 for name,b in pairs(v.tabs) do if name==self.view then b:Disable() else b:Enable() end end
 v.scope:SetText(G:Text(self.scope=="realm" and "FIN_REALM" or "FIN_CHARACTER")); if cash or results then v.scope:Show() else v.scope:Hide() end
 for name,b in pairs(v.periods) do if cash or results then b:Show() else b:Hide() end; if name==self.period then b:Disable() else b:Enable() end end

 for _,b in ipairs({v.source,v.preview,v.apply,v.rollback}) do if imports then b:Show() else b:Hide() end end
 if stock then v.location:Show(); v.character:Show() else v.location:Hide(); v.character:Hide() end
 v.moreStock:Hide()
 v.location:SetText(G:Text("FIN_"..string.upper(self.location or "bags")))
 local current=G.Storage.db and G.Storage.db.characters[self.stockCharacter or G.Storage.identity and G.Storage.identity.key]
 v.character:SetText(current and current.name or G:Text("FIN_CHARACTER"))
 v.source:SetText(self.source or "Auctionator")
 local rows,why,total=self:Data(v); rows=rows or {}; v.data=rows
 local totalRows=(cash and total) or table.getn(rows); local pages=math.max(1,math.ceil(totalRows/v.pageSize)); if v.page>pages then v.page=pages; rows,why,total=self:Data(v); rows=rows or {}; v.data=rows end
 for i,b in ipairs(v.rows) do
  local row=rows[(cash and 0 or (v.page-1)*v.pageSize)+i]
  if i<=v.pageSize and row then
   local line
   if cash then local character=G.Storage.db.characters[row.character]; local name=type(character)=="table" and F:Text(character.name,64) and character.name or "?"; line=name.." "..(row.day or "?").."  "..self:Money(row.delta).."  "..(G.L["CATEGORY_"..string.upper(row.category)] or row.category)
   elseif stock then line=row.name.."  x"..row.quantity
   elseif results then line=(row.name or row.key).." x"..row.quantity.."  "..G:Text("FIN_PROFIT")..": "..self:Money(row.profit)
   elseif mail then line=row.id.."  "..self:Money(row.money).."  "..row.status
   else line=row.key.."  "..(row.total and self:Money(row.total).." / "..tostring(row.quantity or 1) or row.text or self:Money(row.input)) end
   if self.selected and ((stock and row.key==self.selected.key) or (not stock and row.id and row.id==self.selected.id)) then self.selected=row end
   b:SetWidth(left-12); G.Theme:SelectRow(b,row==self.selected)
   b.label:SetWidth(left-24); b.label:SetText(string.sub(line,1,100)); b:Show()
  else b:Hide() end
 end
 local totals= cash and G.Ledger:Totals(self:Options())
 if cash and not totals then v.summary:SetText(why or G:Text("IDENTITY_PENDING")); v.head:SetText(G:Text("FIN_CASH_NOTICE"))
 elseif totals then v.summary:SetText(G:Text("BALANCE")..": "..self:Money(G.Compat:Money()).." | "..G:Text("FIN_IN")..": "..self:Money(totals.received).." | "..G:Text("FIN_OUT")..": "..self:Money(totals.spent).." | "..G:Text("FIN_NET")..": "..self:Money(totals.net)); v.head:SetText(G:Text("FIN_CASH_NOTICE"))
 elseif stock then local value=G.Inventory:Valuation(self.location or "bags",self.stockCharacter); v.summary:SetText(value and G:Text("FIN_VENDOR_VALUE")..": "..self:Money(value.vendor).." ("..value.vendorUnknown.." "..G:Text("FIN_UNKNOWN_UNITS")..")" or G:Text("FIN_STOCK_NOTICE")); if value then local capital,unknown=G.Inventory:Capital(self.stockCharacter); v.summary:SetHeight(34); v.summary:SetText(v.summary:GetText().." | "..G:Text("FIN_AH_ESTIMATE")..": "..self:Money(value.market).."\n"..G:Text("FIN_UNREALIZED_GROSS")..": "..self:Money(value.unrealizedGross).." ("..value.unrealizedUnknown.." "..G:Text("FIN_UNKNOWN_UNITS")..") | "..G:Text("FIN_CAPITAL")..": "..self:Money(capital).." ("..tostring(unknown or "?").." "..G:Text("FIN_UNKNOWN_POOLS")..")") end; v.head:SetText(G:Text("FIN_STOCK_COLUMNS").." | "..G:Text("FIN_OBSERVED_AT")..": "..tostring(value and G.Compat:SafeCall("date","%Y-%m-%d %H:%M",value.at) or "?"))
 elseif results then local _,total,unknown=G.Inventory:Results(self:Options()); v.summary:SetText(G:Text("FIN_KNOWN_PROFIT")..": "..self:Money(total).." | "..G:Text("FIN_UNRESOLVED_SALES")..": "..tostring(unknown or "?")); v.head:SetText(G:Text("FIN_RESULT_COLUMNS"))
 elseif mail then local amount=G.Mail:Receivable(); v.summary:SetText(G:Text("FIN_RECEIVABLE")..": "..self:Money(amount)); v.head:SetText(G:Text("FIN_MAIL_COLUMNS"))
 else v.summary:SetText(G.Imports.status or G:Text("FIN_IMPORT_NOTICE")); v.head:SetText(G:Text("FIN_IMPORT_COLUMNS")) end
 if cash and self.cashCategory then v.head:SetText(self:CategoryLabel(self.cashCategory).." | "..G:Text("FIN_CATEGORY_MOVEMENTS")) end
 local selected=self.selected
 if cash and selected and self.cashCategory and not G.Ledger:CategoryMatches(selected,G.Ledger:CategorySet(self.cashCategory)) then self.selected=nil; selected=nil end
 if selected and ((results and selected.net==nil) or (cash and not selected.delta) or (stock and not selected.key) or (mail and not selected.money) or (imports and not selected.source)) then selected=nil end
 v.title:SetText(selected and (selected.name or selected.id or selected.key) or G:Text("FIN_SELECT"))
 v.info:SetHeight(stock and 84 or math.max(90,v.detail:GetHeight()-120))
 local info=G:Text("FIN_SELECT_NOTICE")
 if selected then
  if cash then info=self:Money(selected.delta).."\n"..selected.category.."\n"..(selected.evidence or G:Text("FIN_UNEXPLAINED")).."\n"..G:Text("FIN_HINT")..": "..(selected.hint or "").."\n"..G:Text("FIN_REFERENCE")..": "..(selected.reference or "-"); for _,part in ipairs(selected.parts or {}) do info=info.."\n"..part.category..": "..self:Money(part.amount) end
  elseif stock then local cost,reason=G.Inventory:Cost(selected.key,selected.accountedQuantity or selected.quantity); if self.stockCharacter and G.Storage.identity and self.stockCharacter~=G.Storage.identity.key then local pool=G.Inventory:Pool(selected.key,self.stockCharacter); cost=pool and pool.unknownN==0 and pool.quantity>=selected.quantity and G.Finance:Allocate(pool.cost,selected.quantity,pool.quantity) or nil; reason="Last observed alt inventory; read-only" end; info=selected.quantity.." "..G:Text("FIN_OBSERVED_UNITS").." | "..tostring(selected.accountedQuantity or "?").." "..G:Text("FIN_ACCOUNTED_UNITS").."\n"..G:Text("FIN_BASIS")..": "..self:Money(cost).."\n"..(reason or "Weighted average").."\n"..G:Text("FIN_COST_NOTE")
  elseif results then info=G:Text("FIN_SALE_NET")..": "..self:Money(selected.net).."\n"..G:Text(selected.unknownN>0 and "FIN_PARTIAL_COST" or "FIN_BASIS")..": "..self:Money(selected.cost).."\n"..G:Text("FIN_PROFIT")..": "..self:Money(selected.profit).."\n"..G:Text("FIN_CASH_ID")..": "..selected.cashID.."\n"..G:Text("FIN_RESULT_NOTICE")
  elseif mail then info=(selected.subject or "").."\n"..G:Text("FIN_MULTIPLICITY")..": "..selected.beforeCount.." -> "..selected.afterCount.."\n"..selected.meaning
  else info=selected.source.." / "..selected.scope.."\n"..selected.kind.."\n"..tostring(selected.formatVersion or "format version unverified").."\n"..selected.caveat
   if selected.total~=nil then info=info.."\n"..self:Money(selected.total).." / "..tostring(selected.quantity or 1) end
   if selected.input~=nil then info=info.."\n"..G:Text("FIN_IN")..": "..self:Money(selected.input).." | "..G:Text("FIN_OUT")..": "..self:Money(selected.output) end end
 end
 if cash and self.period=="custom" then info=tostring(self.from).." to "..tostring(self.to).."\n"..info end
 v.info:SetText(info)
 v.cash:ClearAllPoints(); v.cash:SetPoint("TOPLEFT",v.detail,"TOPLEFT",12,stock and -138 or -(v.detail:GetHeight()-64))
 v.action:ClearAllPoints(); v.action:SetPoint("TOPLEFT",v.detail,"TOPLEFT",12,-(v.detail:GetHeight()-34))
 v.match:ClearAllPoints(); v.match:SetPoint("TOPLEFT",v.detail,"TOPLEFT",12,-(v.detail:GetHeight()-34))
 for _,widget in ipairs({v.action,v.cash,v.basis,v.sale,v.match,v.quantity,v.receive,v.amountLabel}) do widget:Hide() end
 for _,widget in ipairs(v.amount.fields) do widget:Hide() end; for _,widget in ipairs(v.amount.labels) do widget:Hide() end
 if cash and selected then v.action:Show() end
 if stock and selected and (self.location==nil or self.location=="bags") and (self.stockCharacter==nil or self.stockCharacter==G.Storage.identity.key) then
  v.cash:Show(); v.basis:Show(); v.moreStock:Show(); v.sale:Show(); v.receive:Show(); v.amountLabel:Show(); v.quantity:Show(); for _,widget in ipairs(v.amount.fields) do widget:Show() end; for _,widget in ipairs(v.amount.labels) do widget:Show() end
 end
 if imports then v.useSettings:Show() else v.useSettings:Hide() end
 if mail then v.receiptRules:Show() else v.receiptRules:Hide() end
 if mail and selected then v.cash:Show(); v.match:Show() end
 if self.cashID then v.cash:SetText(self.cashID) else v.cash:SetText(G:Text("FIN_CHOOSE_CASH")) end
 local y=-(height-55)
 for _,b in ipairs({v.previous,v.next,v.export}) do local _,_,_,x=b:GetPoint(1); b:ClearAllPoints(); b:SetPoint("TOPLEFT",v.body,"TOPLEFT",x or 0,y) end
 v.pageText:ClearAllPoints(); v.pageText:SetPoint("TOPLEFT",v.body,"TOPLEFT",230,y-5); v.pageText:SetText(v.page.." / "..pages.." ("..totalRows..")")
 if cash then v.export:Show() else v.export:Hide() end
 v.status:ClearAllPoints(); v.status:SetPoint("TOPLEFT",v.body,"TOPLEFT",0,-(height-20)); v.status:SetWidth(width)
 v.status:SetText(self.notice or why or (imports and G.Imports.status) or (mail and G.Mail.status) or (stock and G.Inventory.status) or G.Ledger.status or G:Text("FIN_SAVE_NOTICE"))
 G.Theme:RefreshButtons()
end
function U:Refresh() for _,v in ipairs(self.instances) do self:RefreshOne(v) end end
function U:Schedule()
 local shown=false; for _,v in ipairs(self.instances) do if self:Visible(v) then shown=true end end
 if not shown or self.task then return end
 self.task=G.Work:After(0.1,function() U.task=nil; U:Refresh() end)
end
function U:Integrated(parent)
 if not self.integrated then
  for _,widget in ipairs({G.MarketUI.financeCash}) do widget:Hide() end
  self.integrated=self:Create(parent,false)
 end
 self.integrated.frame:Show(); self:Refresh()
end
function U:ShowStandalone()
 if not G.BetaAccess:Require() then return end
 if not self.standalone then self.standalone=self:Create(UIParent,true) end
 local v=self.standalone; local w,h=G.MarketUI:Viewport()
 local scale=G.Storage:GetSetting("scale") or 1
 if w and h then scale=math.min(scale,(w-32)/1040,(h-32)/690) end
 v.frame:SetWidth(1040); v.frame:SetHeight(690); v.frame:SetScale(math.max(0.1,scale)); v.frame:Show(); self:Refresh(); G.Theme:Apply()
end
function U:Export()
 local value,why=G.Ledger:Export(self:Options()); if not value then self:Notice(nil,why); return end
 if not self.exportFrame then
  local f=CreateFrame("Frame","GoblinomicsCashExport",UIParent); self.exportFrame=f; f:SetPoint("CENTER",UIParent,"CENTER",0,0); f:SetWidth(780); f:SetHeight(470); f:SetFrameStrata("DIALOG"); G.Theme:Register(f,"window")
  text(f,G:Text("FIN_EXPORT_NOTICE"),20,-20,730)
  self.exportScroll=CreateFrame("ScrollFrame","GoblinomicsCashExportScroll",f,"UIPanelScrollFrameTemplate"); self.exportScroll:SetPoint("TOPLEFT",f,"TOPLEFT",22,-58); self.exportScroll:SetWidth(712); self.exportScroll:SetHeight(340)
  if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsCashExport") end
  self.exportBox=input(self.exportScroll,4,0,700,1000000); self.exportBox:SetMultiLine(true); self.exportBox:SetHeight(340); self.exportScroll:SetScrollChild(self.exportBox)
  self.exportPrevious=button(f,G:Text("PREVIOUS"),22,-427,120,function() U.exportPage=math.max(1,U.exportPage-1); U:ExportPage() end)
  self.exportNext=button(f,G:Text("NEXT"),152,-427,120,function() U.exportPage=math.min(table.getn(U.exportPages),U.exportPage+1); U:ExportPage() end)
  self.exportPageText=text(f,"",292,-433,240)
  button(f,G:Text("CLOSE"),630,-427,120,function() f:Hide() end)
 end
 self.exportPages={}; local current={}; local bytes=0
 for line in string.gfind(value.."\n","(.-)\n") do
  if bytes+string.len(line)+1>200000 and table.getn(current)>0 then table.insert(self.exportPages,table.concat(current,"\n")); current={}; bytes=0 end
  table.insert(current,line); bytes=bytes+string.len(line)+1
 end
 if table.getn(current)>0 then table.insert(self.exportPages,table.concat(current,"\n")) end
 self.exportPage=1; self:ExportPage(); local w,h=G.MarketUI:Viewport(); local scale=G.Storage:GetSetting("scale") or 1; if w and h then scale=math.min(scale,(w-32)/780,(h-32)/470) end; self.exportFrame:SetScale(math.max(0.1,scale)); self.exportFrame:Show(); G.Theme:Apply()
end

function U:ExportPage()
 local value=self.exportPages[self.exportPage] or ""; local _,lines=string.gsub(value,"\n","")
 self.exportBox:SetHeight(math.max(340,(lines+1)*16)); self.exportBox:SetText(value)
 self.exportPageText:SetText(self.exportPage.." / "..table.getn(self.exportPages)); if self.exportScroll.SetVerticalScroll then self.exportScroll:SetVerticalScroll(0) end
end
