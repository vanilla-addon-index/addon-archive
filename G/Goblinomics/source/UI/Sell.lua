-- A dedicated bag/editor/queue workspace; no other auction addon's frames.
local G=Goblinomics
local U={inventoryPage=1,queuePage=1,inventoryRows={},queueRows={},duration=1,strategy=1,serial=0}
G.SellUI=U
local function text(parent,value,x,y,width,large)
 local f=parent:CreateFontString(nil,"ARTWORK",large and "GameFontNormalLarge" or "GameFontHighlightSmall")
 f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(width); f:SetJustifyH("LEFT"); f:SetText(value); return f
end
local function button(parent,key,x,y,width,callback)
 U.serial=U.serial+1; local b=CreateFrame("Button","GoblinomicsSellButton"..U.serial,parent,"UIPanelButtonTemplate2"); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetWidth(width); b:SetHeight(24)
 b:SetText(G:Text(key)); b:SetScript("OnClick",callback); G.Theme:Register(b,"button"); return b
end
local function edit(parent,x,y,w)
 U.serial=U.serial+1; local f=CreateFrame("EditBox","GoblinomicsSellEdit"..U.serial,parent,"InputBoxTemplate"); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(w); f:SetHeight(24); f:SetMaxLetters(10); f:SetAutoFocus(false)
 f:SetScript("OnEscapePressed",function() f:ClearFocus() end); f:SetScript("OnTextChanged",function() G.Posting.preview=nil; if U.confirm then U.confirm:Disable() end end); G.Theme:Register(f,"edit"); return f
end
local function money(parent,x,y)
 local value={labels={}}; value.g=edit(parent,x,y,60); value.s=edit(parent,x+78,y,30); value.c=edit(parent,x+126,y,30)
 value.labels[1]=text(parent,"g",x+62,y-5,14); value.labels[2]=text(parent,"s",x+110,y-5,14); value.labels[3]=text(parent,"c",x+158,y-5,14)
 function value:Get()
  local g,s,c=tonumber(self.g:GetText() or ""),tonumber(self.s:GetText() or ""),tonumber(self.c:GetText() or "")
  if not G.Auction:Integer(g) or not G.Auction:Integer(s,99) or not G.Auction:Integer(c,99) then return nil end
  local n=g*10000+s*100+c; if G.Auction:Integer(n,2147483647) then return n end
 end
 function value:Set(n) self.g:SetText(math.floor(n/10000)); self.s:SetText(math.floor(math.mod(n,10000)/100)); self.c:SetText(math.mod(n,100)) end
 value:Set(0); return value
end
function U:Message(value) self.notice=value; self.actionFailure=true; self:Refresh() end
function U:Run(method,...)
 local ok,value,why=pcall(method,G.Posting,unpack(arg))
 if not ok then G:ReportError("sell control",value); self:Message("Sell control failed; inspect your current item")
 elseif not value then self:Message(why) else self.notice=nil; self.actionFailure=nil; self:Refresh() end
end
function U:ReadBags()
 local rows,why=G.Posting:Inventory()
 if not rows then self.inventory={}; self:Message(why); return end
 local grouped,byKey={},{}
 for _,row in ipairs(rows) do
  local group=byKey[row.itemKey]
  if not group then group=G.Schema:CopyShallow(row); group.totalQuantity=0; group.availableQuantity=0; byKey[row.itemKey]=group; table.insert(grouped,group) end
  group.totalQuantity=group.totalQuantity+row.quantity
  if not row.locked then group.availableQuantity=group.availableQuantity+row.quantity end
 end
 self.inventory=grouped; self.notice=nil; self:UpdateStock(); self:Refresh()
end
function U:Select(source)
 if not G.Market:Scope() then self:Message("Waiting for character identity"); return end
 self.actionFailure=nil; self.selected=source; self.title:SetText(source.name)
 local prefs=G.Storage.db.pricePreferences.posting
 local itemKey=G.Pricing:MemoryKey(G.Market:Scope(),source.itemKey,1)
 local pref=type(prefs)=="table" and type(prefs.items)=="table" and prefs.items[itemKey]
 local stock=G.Posting:Stock(source.itemKey)
 self.stackEdited=type(pref)=="table" and pref.stackExplicit==true
 local size=self.stackEdited and tonumber(pref.stack) or G.Posting:SuggestedStack(source,stock)
 if not G.Auction:Integer(size,100000) or size<1 then size=source.quantity end
 size=math.min(size,stock and stock.available or source.quantity); size=math.max(1,size)
 self.autoCount=true; self.settingCount=true; self.size:SetText(size); self.number:SetText("1"); self.settingCount=false
 local defaults=G.Storage.db.pricePreferences.importedDefaults
 if type(pref)=="table" and G.Posting.durations[pref.duration] then self.duration=pref.duration
 elseif type(defaults)=="table" and defaults.version==1 and G.Posting.durations[defaults.duration] then self.duration=defaults.duration end
 if type(pref)=="table" then for i,strategy in ipairs(G.Pricing.strategies) do if strategy==pref.strategy then self.strategy=i; self.strategyButton:SetText(strategy) end end end
 local key=G.Pricing:MemoryKey(G.Market:Scope(),source.itemKey,size)
 local memory=G.Storage.db.personalPriceHistory[key]
 local total=type(memory)=="table" and type(memory.manual)=="table" and memory.manual.total
 self.settingPrice=true; self.priceEdited=false
 self.bid:Set(0); self.buyout:Set(0)
 self:UpdateStock()
 do
  local saved=G.Storage.db.pricePreferences[key] or G.Storage.db.pricePreferences.defaults
  local options=G.Pricing:Options(saved)
  if options then options.strategy=G.Pricing.strategies[self.strategy] end
  local quote=options and G.Posting:Quote(source,size,options) or {}
  if options and options.strategy=="Fixed Price" then quote.total=total end
  if quote.total then self.bid:Set(quote.total); self.buyout:Set(quote.total) end
 end
 self.settingPrice=false
 if not self.advanced and not G.Posting.active and not G.Posting.stage and not G.Posting:Unresolved() then self.notice=G:Text("SELL_SIMPLE_HINT") else self.notice=nil end
 G.Posting.preview=nil; self:Refresh()
end
function U:Suggest()
 if not self.selected then self:Message(G:Text("SELL_SELECT")); return end
 local size=tonumber(self.size:GetText())
 local scope=G.Market:Scope()
 local key=scope and size and G.Pricing:MemoryKey(scope,self.selected.itemKey,size)
 local saved=key and G.Storage.db.pricePreferences[key] or G.Storage.db.pricePreferences.defaults
 local options,why=G.Pricing:Options(saved)
 if not options then self:Message(why); return end
 options.strategy=G.Pricing.strategies[self.strategy]
 local quote=G.Posting:Quote(self.selected,tonumber(self.size:GetText()),options)
 if quote.total then self.settingPrice=true; self.bid:Set(quote.total); self.buyout:Set(quote.total); self.settingPrice=false; self.priceEdited=false end
 self.notice=quote.reason; self.actionFailure=not quote.total; self:Refresh()
end
function U:Add()
 self:Run(G.Posting.AddStock,self.selected,tonumber(self.size:GetText()),tonumber(self.number:GetText()),self.bid:Get(),self.buyout:Get(),self.duration,G.Pricing.strategies[self.strategy],self.stackEdited)
end
function U:Create(parent)
 local f=CreateFrame("Frame","GoblinomicsSellWorkspace",parent); self.frame=f; f:SetPoint("TOPLEFT",parent,"TOPLEFT",24,-174)
 G.Theme:Register(f,"window")
 self.bagPanel=CreateFrame("Frame",nil,f); self.bagPanel:SetPoint("TOPLEFT",f,"TOPLEFT",0,0)
 self.editor=CreateFrame("Frame",nil,f); self.editor:SetPoint("TOPLEFT",f,"TOPLEFT",318,0); self.editor:SetWidth(312)
 self.queuePanel=CreateFrame("Frame",nil,f); self.queuePanel:SetPoint("TOPLEFT",f,"TOPLEFT",650,0)
 for _,panel in ipairs({self.bagPanel,self.editor,self.queuePanel}) do
  if panel.SetBackdrop then panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); panel:SetBackdropColor(0.035,0.035,0.035,0.96) end
 end
 text(self.bagPanel,G:Text("SELL_BAGS"),10,-10,280,true)
 self.refreshBags=button(self.bagPanel,"REFRESH",10,-38,112,function() U:ReadBags() end)
 for i=1,24 do
  local index=i; local b=CreateFrame("Button",nil,self.bagPanel); b:SetWidth(288); b:SetHeight(30)
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  local icon=b:CreateTexture(nil,"ARTWORK"); icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2); icon:SetWidth(24); icon:SetHeight(24)
  local row={button=b,icon=icon,label=text(b,"",32,-5,250)}; self.inventoryRows[i]=row
  b:SetScript("OnClick",function() if U.inventoryRows[index].entry then U:Select(U.inventoryRows[index].entry) end end)
  b:SetScript("OnEnter",function() local e=U.inventoryRows[index].entry; if e then G.Compat:ItemTooltip(b,e.itemKey,e.name) end end)
  b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
 end
 self.invPrevious=button(self.bagPanel,"PREVIOUS",10,-400,92,function() U.inventoryPage=math.max(1,U.inventoryPage-1); U:Refresh() end)
 self.invNext=button(self.bagPanel,"NEXT",202,-400,92,function() U.inventoryPage=U.inventoryPage+1; U:Refresh() end)
 self.invPage=text(self.bagPanel,"",109,-406,90)
 self.title=text(self.editor,G:Text("SELL_SELECT"),10,-10,288,true)
 self.sizeLabel=text(self.editor,G:Text("SELL_STACK"),10,-50,136); self.numberLabel=text(self.editor,G:Text("SELL_NUMBER"),160,-50,140)
 self.size=edit(self.editor,16,-70,116); self.number=edit(self.editor,166,-70,116)
 self.bidLabel=text(self.editor,G:Text("SELL_BID_STACK"),10,-108,280); self.bid=money(self.editor,16,-128)
 self.buyoutLabel=text(self.editor,G:Text("SELL_BUYOUT_STACK"),10,-165,280); self.buyout=money(self.editor,16,-185)
 self.durationLabel=text(self.editor,G:Text("SELL_DURATION"),10,-222,280)
 self.durations={}
 for i,key in ipairs({"SELL_SHORT","SELL_MEDIUM","SELL_LONG"}) do local index=i; self.durations[i]=button(self.editor,key,10+(i-1)*96,-244,90,function() U.duration=index; G.Posting.preview=nil; U:Refresh() end) end
 self.strategyButton=button(self.editor,G.Pricing.strategies[1],10,-284,288,function() U.strategy=math.mod(U.strategy,table.getn(G.Pricing.strategies))+1; U.strategyButton:SetText(G.Pricing.strategies[U.strategy]); G.Posting.preview=nil end)
 self.stockText=text(self.editor,"",10,-39,640)
 self.basicSummary=text(self.editor,"",10,-385,640)
 self.actionNotice=text(self.editor,"",420,-140,250,true); self.actionNotice:SetHeight(168)
 self.createButton=button(self.editor,"SELL_CREATE",160,-270,230,function() U:PostNow() end)
 self.modeButton=button(f,"SELL_ADVANCED",704,-455,230,function() U.advanced=not U.advanced; U:Layout(G.MarketUI.frame:GetWidth(),G.MarketUI.frame:GetHeight()); U:Refresh() end)
 self.suggest=button(self.editor,"SELL_SUGGEST",10,-318,138,function() U:Suggest() end)
 self.add=button(self.editor,"SELL_ADD_QUEUE",160,-318,138,function() U:Add() end)
 self.durationNote=text(self.editor,G:Text("SELL_DURATION_NOTE"),10,-354,288)
 text(self.queuePanel,G:Text("SELL_QUEUE"),10,-10,280,true)
 self.queueSummary=text(self.queuePanel,"",10,-38,280)
 for i=1,12 do
  local b=CreateFrame("Button",nil,self.queuePanel); b:SetHeight(23)
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  local row={button=b,label=text(b,"",3,-3,280)}; self.queueRows[i]=row
  b:SetScript("OnClick",function() end)
 end
 self.qPrevious=button(self.queuePanel,"PREVIOUS",10,-303,82,function() U.queuePage=math.max(1,U.queuePage-1); U:Refresh() end)
 self.qNext=button(self.queuePanel,"NEXT",108,-303,82,function() U.queuePage=U.queuePage+1; U:Refresh() end)
 self.clear=button(self.queuePanel,"SELL_CLEAR",206,-303,82,function() U:Run(G.Posting.Clear) end)
 self.budgetLabel=text(self.queuePanel,G:Text("SELL_BUDGET"),10,-342,280); self.budget=money(self.queuePanel,16,-363); self.budget:Set(10000)
 self.review=button(self.queuePanel,"SELL_REVIEW",10,-400,136,function() U:Run(G.Posting.Preview,U.budget:Get()); if G.Posting.preview then U:ShowPreview() end end)
 self.confirm=button(self.queuePanel,"SELL_CONFIRM",156,-400,136,function() U:ShowPreview() end)
 self.pause=button(f,"SCAN_PAUSE",0,-455,112,function() U:Run(G.Posting.Pause) end)
 self.resume=button(f,"SCAN_RESUME",124,-455,112,function() U:Run(G.Posting.Resume) end)
 self.cancel=button(f,"SCAN_CANCEL",248,-455,112,function() U:Run(G.Posting.Cancel) end)
 self.returnItem=button(f,"SELL_RETURN",372,-455,136,function() U:Run(G.Posting.ReturnItem); U:ReadBags() end)
 self.reviewUnknown=button(f,"SELL_UNKNOWN",520,-455,170,function()
  local record=G.Posting:Unresolved()
  if type(record)~="table" then U:Message("No unresolved posting on this character"); return end
  if U.reviewID~=record.id then U.reviewID=record.id; U:Message("Inspect My auctions and your bags. Click Acknowledge unknown again; this records no success or sale.")
  else U:Run(G.Posting.Review,record.id); U.reviewID=nil end
 end)
 self.status=text(f,"",2,-493,990)
 self.details=text(f,G:Text("SELL_EVIDENCE_NOTE"),2,-525,990)
 self.size:SetScript("OnTextChanged",function() G.Posting.preview=nil; if U.confirm then U.confirm:Disable() end; if not U.settingCount then U.stackEdited=true; U.autoCount=true; U:UpdateStock(); if not U.priceEdited then U:Suggest() end end end)
 for _,amount in ipairs({self.bid,self.buyout}) do for _,field in ipairs({amount.g,amount.s,amount.c}) do
  field:SetScript("OnTextChanged",function() G.Posting.preview=nil; if U.confirm then U.confirm:Disable() end; if not U.settingPrice then U.priceEdited=true end end)
 end end
 self.number:SetScript("OnTextChanged",function() G.Posting.preview=nil; if not U.settingCount then U.autoCount=false end end)
 f:Hide()
end
function U:Layout(width,height)
 if not self.frame then return end
 width=width-48; local body=height-292
 self.frame:SetWidth(width); self.frame:SetHeight(height-242)
 self.bagPanel:SetWidth(304); self.bagPanel:SetHeight(body-8); self.editor:SetHeight(body-8)
 self.queuePanel:SetWidth(math.max(304,width-650)); self.queuePanel:SetHeight(body-8)
 self.visibleInventory=math.max(8,math.min(24,math.floor((body-130)/30)))
 for i,row in ipairs(self.inventoryRows) do row.button:SetPoint("TOPLEFT",self.bagPanel,"TOPLEFT",8,-72-(i-1)*30) end
 local bottom=-(body-40)
 for _,f in ipairs({self.invPrevious,self.invNext}) do local _,_,_,x=f:GetPoint(1); f:ClearAllPoints(); f:SetPoint("TOPLEFT",self.bagPanel,"TOPLEFT",x,bottom) end
 self.invPage:ClearAllPoints(); self.invPage:SetPoint("TOPLEFT",self.bagPanel,"TOPLEFT",109,bottom-6)
 local dock=-(body+2)
 for _,b in ipairs({self.pause,self.resume,self.cancel,self.returnItem,self.reviewUnknown}) do local _,_,_,x=b:GetPoint(1); b:ClearAllPoints(); b:SetPoint("TOPLEFT",self.frame,"TOPLEFT",x,dock) end
 self.status:ClearAllPoints(); self.status:SetPoint("TOPLEFT",self.frame,"TOPLEFT",2,dock-34); self.status:SetWidth(width-8); self.status:SetHeight(26)
 self.details:ClearAllPoints(); self.details:SetPoint("TOPLEFT",self.frame,"TOPLEFT",2,dock-62); self.details:SetWidth(width-8); self.details:SetHeight(18)
 self.modeButton:ClearAllPoints(); self.modeButton:SetPoint("TOPLEFT",self.frame,"TOPLEFT",704,dock)
 for i,row in ipairs(self.queueRows) do row.button:SetPoint("TOPLEFT",self.queuePanel,"TOPLEFT",10,-65-(i-1)*19); row.button:SetWidth(width-670); row.label:SetWidth(width-680) end
 self:ApplyMode(width)
end
function U:Refresh()
 if not self.frame or not self.frame:IsShown() then return end
 local P=G.Posting; P:RefreshStageState(); local inventory=self.inventory or {}; local per=self.visibleInventory or 10
 local pages=math.max(1,math.ceil(table.getn(inventory)/per)); self.inventoryPage=math.min(self.inventoryPage,pages)
 for i,row in ipairs(self.inventoryRows) do
  row.entry=i<=per and inventory[(self.inventoryPage-1)*per+i] or nil
  if row.entry then G.Theme:SelectRow(row.button,self.selected and self.selected.itemKey==row.entry.itemKey); row.icon:SetTexture(row.entry.texture); row.label:SetText(G.TradeUI:QualityName(row.entry,row.entry.name).."  x"..(row.entry.totalQuantity or row.entry.quantity)); row.button:Show() else row.button:Hide() end
 end
 self.invPage:SetText(self.inventoryPage.." / "..pages)
 local list=table.getn(P.draft)>0 and P.draft or (P.queue or P.draft)
 list=list or {}; self.queuePage=math.min(self.queuePage,math.max(1,math.ceil(table.getn(list)/12)))
 for i,row in ipairs(self.queueRows) do
  local n=(self.queuePage-1)*12+i; local entry=list[n]
  if entry then G.Theme:SelectRow(row.button,P.active and n==P.index); row.label:SetText(n..". "..entry.source.name.." x"..entry.quantity.."  "..G.MarketUI:Money(entry.buyout>0 and entry.buyout or entry.bid)..(entry.result and (" / "..entry.result) or "")); row.button:Show() else row.button:Hide() end
 end
 local posted=0; for _,entry in ipairs(list) do if entry.result=="Posted" then posted=posted+1 end end
 self.queueSummary:SetText(table.getn(list).." auctions | "..(P.active and ("entry "..P.index) or (posted>0 and (posted.." posted") or "draft")))
 local blocker=G.Trading:PostingBlocker()
 local held=P.stage and not P.active
 local status=(held and (P.status.." | "..G:Text("SELL_RETURN_HINT"))) or self.notice or (P.status..(P.lastClientError and (" | "..P.lastClientError) or ""))
 self.status:SetText(status)
 self.actionNotice:SetText(blocker or status)
 if blocker or self.actionFailure or (not self.notice and P.intent and (P.intent.status=="Ambiguous" or P.intent.status=="StoppedBeforeSubmission")) then self.actionNotice:SetTextColor(1,0.3,0.2) else self.actionNotice:SetTextColor(1,0.82,0) end
 local preview=P.preview
 self.details:SetText(preview and ("Approved deposit ceiling: "..G.MarketUI:Money(preview.budget)..". "..(table.getn(preview.warnings)>0 and table.concat(preview.warnings,"; ") or G:Text("SELL_EVIDENCE_NOTE"))) or G:Text("SELL_EVIDENCE_NOTE"))
 if preview and not P.active then self.confirm:Enable() else self.confirm:Disable() end
 if P.active then self.review:Disable(); self.add:Disable(); self.clear:Disable() else self.review:Enable(); self.add:Enable(); self.clear:Enable() end
 for i,b in ipairs(self.durations) do if i==self.duration then b:Disable() else b:Enable() end end
 local n=tonumber(self.number:GetText()) or 0
 if blocker or P.active or P.stage or P.state=="Paused" or not self.selected or not self.stock or not G.Auction:Integer(n,P.maxQueue) or n<1 or n>self.stock.stacks then self.createButton:Disable() else self.createButton:Enable() end
 self.createButton:SetText(n>1 and string.format(G:Text("SELL_CREATE_MANY"),n) or G:Text("SELL_CREATE"))
 if not self.advanced then
  if P.active then self.pause:Show(); self.cancel:Show() else self.pause:Hide(); self.cancel:Hide() end
  if P.state=="Paused" then self.resume:Show() else self.resume:Hide() end
  if P.stage then self.returnItem:Show() else self.returnItem:Hide() end
  if P:Unresolved() then self.reviewUnknown:Show() else self.reviewUnknown:Hide() end
 end
 local price=self.buyout:Get(); local count=tonumber(self.number:GetText()); local size=tonumber(self.size:GetText())
 local progress=P:Progress()
 self.basicSummary:SetText(progress and (P:ProgressText().." | Deposits paid: "..G.MarketUI:Money(P.spent or 0)) or (price and count and size and (count.." auctions x"..size.." | "..G.MarketUI:Money(price).." per stack | Total buyout "..G.MarketUI:Money(price*count)) or ""))
end
function U:Show(parent)
 if not self.frame then self:Create(parent) end
 local wasShown=self.frame:IsShown()
 self:Layout(parent:GetWidth(),parent:GetHeight()); self.frame:Show()
 if not wasShown or not self.inventory then self:ReadBags() end
 self:Refresh()
end
function U:Hide()
 if self.frame and self.frame:IsShown() then
  if G.Posting.active then G.Posting:Pause() end
  if self.previewPanel then self.previewPanel:Hide() end
  self.frame:Hide()
 end
end

function U:ShowPreview()
 local preview=G.Posting.preview
 if not preview then self:Message("Review the queue first"); return end
 if not self.previewPanel then
  local overlay=CreateFrame("Frame","GoblinomicsPostingReviewOverlay",self.frame); self.previewOverlay=overlay
  overlay:SetPoint("TOPLEFT",self.frame,"TOPLEFT",0,0); overlay:SetFrameStrata("FULLSCREEN_DIALOG"); overlay:EnableMouse(true)
  if overlay.SetBackdrop then overlay:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); overlay:SetBackdropColor(0,0,0,0.65) end
  local f=CreateFrame("Frame","GoblinomicsPostingReview",overlay); self.previewPanel=f
  f:SetScript("OnHide",function() if overlay:IsShown() then overlay:Hide() end end)
  f:SetWidth(600); f:SetHeight(440); f:SetPoint("CENTER",self.frame,"CENTER",0,0); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true); G.Theme:Register(f,"window")
  text(f,G:Text("SELL_REVIEW"),20,-18,550,true)
  local scroll=CreateFrame("ScrollFrame","GoblinomicsPostingReviewScroll",f,"UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT",f,"TOPLEFT",20,-52); scroll:SetWidth(536); scroll:SetHeight(312)
  local body=CreateFrame("EditBox","GoblinomicsPostingReviewText",scroll)
  body:SetMultiLine(true); body:SetAutoFocus(false); body:SetFontObject(GameFontHighlightSmall); body:SetWidth(524); body:SetMaxLetters(50000)
  body:SetScript("OnEscapePressed",function() f:Hide() end); scroll:SetScrollChild(body); self.previewText=body; self.previewScroll=scroll
  self.approveButton=button(f,"SELL_CONFIRM",20,-391,170,function() U:Run(G.Posting.Approve); if G.Posting.active then f:Hide() end end)
  button(f,"CLOSE",410,-391,170,function() f:Hide() end)
 end
 local lines={table.getn(preview.entries).." auctions. Maximum total deposits: "..G.MarketUI:Money(preview.budget),"Deposits are calculated on the staged stack. Net profit remains unknown.",""}
 for i,entry in ipairs(preview.entries) do table.insert(lines,i..". "..string.sub(entry.source.name,1,120).." x"..entry.quantity.." | Bid "..G.MarketUI:Money(entry.bid).." | Buyout "..(entry.buyout>0 and G.MarketUI:Money(entry.buyout) or "none").." | "..G:Text(({"SELL_SHORT","SELL_MEDIUM","SELL_LONG"})[entry.duration])) end
 table.insert(lines,""); for _,warning in ipairs(preview.warnings) do table.insert(lines,"WARNING: "..warning) end
 local body=table.concat(lines,"\n"); self.previewText:SetHeight(math.max(312,(table.getn(lines)+3)*28)); self.previewText:SetText(body)
 if self.previewScroll.UpdateScrollChildRect then self.previewScroll:UpdateScrollChildRect() end
 self.previewOverlay:SetWidth(self.frame:GetWidth()); self.previewOverlay:SetHeight(self.frame:GetHeight()); self.previewOverlay:Show(); self.previewPanel:Show()
end

G.Events:Subscribe("BAG_UPDATE",function(event,bag)
 if not U.frame or not U.frame:IsShown() or U.bagTask then return end
 if bag~=nil and (not G.Auction:Integer(bag,4)) then return end
 U.bagTask=G.Work:After(0.1,function()
  U.bagTask=nil
  if U.frame and U.frame:IsShown() then U:ReadBags() end
 end)
end)

local function move(f,parent,x,y,w)
 f:SetParent(parent); f:ClearAllPoints(); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); if w then f:SetWidth(w) end
end
local function moveMoney(value,parent,x,y,shown)
 for i,field in ipairs({value.g,value.s,value.c}) do
  move(field,parent,x+({0,78,126})[i],y)
  move(value.labels[i],parent,x+({62,110,158})[i],y-5)
  if shown then field:Show(); value.labels[i]:Show() else field:Hide(); value.labels[i]:Hide() end
 end
end
function U:ApplyMode(width)
 if not self.createButton then return end
 local advanced=self.advanced==true
 self.modeButton:SetText(G:Text(advanced and "SELL_SIMPLE" or "SELL_ADVANCED"))
 if advanced then
  self.buyoutLabel:SetText(G:Text("SELL_BUYOUT_STACK"))
  self.actionNotice:Hide()
  self.queuePanel:Show(); self.editor:SetWidth(312); self.createButton:Hide(); self.stockText:Hide(); self.basicSummary:Hide()
  self.bidLabel:Show(); self.strategyButton:Show(); self.add:Show()
  move(self.sizeLabel,self.editor,10,-50); move(self.numberLabel,self.editor,160,-50)
  move(self.size,self.editor,16,-70); move(self.number,self.editor,166,-70)
  moveMoney(self.bid,self.editor,16,-128,true); move(self.buyoutLabel,self.editor,10,-165); moveMoney(self.buyout,self.editor,16,-185,true)
  move(self.durationLabel,self.editor,10,-222); for i,b in ipairs(self.durations) do move(b,self.editor,10+(i-1)*96,-244) end
  move(self.suggest,self.editor,10,-318); move(self.budgetLabel,self.queuePanel,10,-342); moveMoney(self.budget,self.queuePanel,16,-363,true)
  self.durationNote:Show()
  for _,b in ipairs({self.pause,self.resume,self.cancel,self.returnItem,self.reviewUnknown}) do b:Show() end
 else
  self.buyoutLabel:SetText(G:Text("SELL_SIMPLE_PRICE"))
  self.actionNotice:SetWidth(math.max(200,math.min(600,width-318-432))); self.actionNotice:Show()
  self.queuePanel:Hide(); self.editor:SetWidth(width-318); self.createButton:Show(); self.stockText:Show(); self.basicSummary:Show()
  self.bidLabel:Hide(); self.strategyButton:Hide(); self.add:Hide(); self.durationNote:Hide()
  move(self.sizeLabel,self.editor,10,-78); move(self.numberLabel,self.editor,160,-78)
  move(self.size,self.editor,16,-98); move(self.number,self.editor,166,-98)
  moveMoney(self.bid,self.editor,16,-128,false); move(self.buyoutLabel,self.editor,10,-142); moveMoney(self.buyout,self.editor,16,-164,true)
  move(self.durationLabel,self.editor,10,-207); for i,b in ipairs(self.durations) do move(b,self.editor,10+(i-1)*96,-229) end
  move(self.suggest,self.editor,10,-270); move(self.budgetLabel,self.editor,10,-318); moveMoney(self.budget,self.editor,16,-340,true)
 end
end
function U:UpdateStock()
 if not self.selected or not self.stockText then return end
 local size=tonumber(self.size:GetText()); local stock,why=G.Posting:Stock(self.selected.itemKey,size)
 if not stock then self.notice=why; return end
 self.stock=stock
 self.stockText:SetText(size and size>0 and string.format(G:Text("SELL_STOCK"),stock.total,stock.stacks,size) or (stock.total.." in bags"))
 if self.autoCount and not G.Posting.active then
  self.settingCount=true; self.number:SetText(math.max(1,math.min(G.Posting.maxQueue,stock.stacks))); self.settingCount=false
 end
end
function U:PostNow()
 if not self.selected then self:Message(G:Text("SELL_SELECT")); return end
 local price=self.buyout:Get()
 if not price or price<1 then self:Message(G:Text("SELL_ENTER_PRICE")); return end
 local P=G.Posting
 local ok,why=P:Clear(); if not ok then self:Message(why); return end
 ok,why=P:AddStock(self.selected,tonumber(self.size:GetText()),tonumber(self.number:GetText()),price,price,self.duration,G.Pricing.strategies[self.strategy],self.stackEdited)
 if not ok then self:Message(why); return end
 local preview; preview,why=P:Preview(self.budget:Get())
 if not preview then self:Message(why); return end
 if table.getn(preview.warnings)>0 then self:ShowPreview(); return end
 self:Run(P.Approve)
end
