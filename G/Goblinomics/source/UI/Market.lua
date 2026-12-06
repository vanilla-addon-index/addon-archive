-- Native Vanilla widgets; no pfUI, browser, or retail widget dependency.
local G=Goblinomics
local U={view="market",page=1,historyPage=1,rows={},serial=0,layoutRules={},scrollers={},pageSize=12}
G.MarketUI=U
local function text(parent,value,x,y,width,style)
    local f=parent:CreateFontString(nil,"ARTWORK",style or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(width); f:SetJustifyH("LEFT"); f:SetText(value)
    U:Track(f,parent,x,y,width,nil,"text")
    return f
end
local function button(parent,value,x,y,width,callback)
    U.serial=U.serial+1
    local b=CreateFrame("Button","GoblinomicsMarketButton"..U.serial,parent,"UIPanelButtonTemplate2")
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetWidth(width); b:SetHeight(24); b:SetText(value); b:SetScript("OnClick",callback)
    G.Theme:Register(b,"button")
    U:Track(b,parent,x,y,width,24,"button")
    return b
end
local function input(parent,name,x,y,width,maximum)
    local f=CreateFrame("EditBox",name,parent,"InputBoxTemplate")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(width); f:SetHeight(24); f:SetAutoFocus(false); f:SetMaxLetters(maximum or 20)
    f:SetScript("OnEscapePressed",function() f:ClearFocus() end)
    f:SetScript("OnEnterPressed",function() f:ClearFocus(); U:Refresh(true) end)
    G.Theme:Register(f,"edit")
    U:Track(f,parent,x,y,width,24,"input")
    return f
end
local function moneyInput(parent,name,x,y)
    local value={fields={}}
    value.fields[1]=input(parent,name.."Gold",x,y,66,12)
    value.fields[2]=input(parent,name.."Silver",x+82,y,32,2)
    value.fields[3]=input(parent,name.."Copper",x+130,y,34,2)
    text(parent,"|cffffd700g|r",x+70,y-5,12); text(parent,"|cffc7c7cfs|r",x+118,y-5,12); text(parent,"|cffcd7f32c|r",x+168,y-5,12)
    function value:GetText()
        local gold,silver,copper=self.fields[1]:GetText() or "",self.fields[2]:GetText() or "",self.fields[3]:GetText() or ""
        if gold=="" and silver=="" and copper=="" then return "" end
        gold=gold=="" and 0 or tonumber(gold); silver=silver=="" and 0 or tonumber(silver); copper=copper=="" and 0 or tonumber(copper)
        if not G.Auction:Integer(gold) or not G.Auction:Integer(silver,99) or not G.Auction:Integer(copper,99) then return nil end
        local total=gold*10000+silver*100+copper
        return G.Auction:Integer(total) and string.format("%.0f",total) or nil
    end
    function value:SetText(total)
        total=tonumber(total)
        if not G.Auction:Integer(total) then for _,field in ipairs(self.fields) do field:SetText("") end; return end
        self.fields[1]:SetText(string.format("%.0f",math.floor(total/10000))); self.fields[2]:SetText(tostring(math.floor(math.mod(total,10000)/100))); self.fields[3]:SetText(tostring(math.mod(total,100)))
    end
    function value:ClearFocus() for _,field in ipairs(self.fields) do field:ClearFocus() end end
    return value
end
local function scrollText(parent,name,x,y,width,height)
    local scroll=CreateFrame("ScrollFrame",name,parent,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); scroll:SetWidth(width-22); scroll:SetHeight(height)
    local edit=CreateFrame("EditBox",name.."Text",scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject(GameFontHighlightSmall); edit:SetMaxLetters(4000)
    edit:SetWidth(width-30); edit:SetHeight(height); scroll:SetScrollChild(edit)
    edit:SetScript("OnEscapePressed",function() edit:ClearFocus() end)
    U:Track(scroll,parent,x,y,width-22,height,"scroll")
    table.insert(U.scrollers,{scroll=scroll,edit=edit})
    return edit
end
function U:SetExplanation(box,value)
    local lines=0
    local columns=math.max(20,math.floor((box:GetWidth() or 360)/7))
    for line in string.gfind(value.."\n","(.-)\n") do lines=lines+math.max(1,math.ceil(string.len(line)/columns)) end
    box:SetHeight(math.max(box.goblinomicsViewportHeight or 60,lines*15)); box:SetText(value)
end
function U:Money(value,compact)
    if not G:IsFinite(value) or value<0 then return G:Text("UNKNOWN_VALUE") end
    local gold=math.floor(value/10000); local silver=math.floor(math.mod(value,10000)/100); local copper=math.mod(value,100)
    if math.floor(copper)==copper then copper=tostring(copper) else copper=string.format("%.2f",copper) end
    if compact then
        return (gold>0 and ("|cffffd700"..gold.."g|r ") or "")..(silver>0 and ("|cffc7c7cf"..silver.."s|r ") or "").."|cffcd7f32"..copper.."c|r"
    end
    return "|cffffd700"..gold.."g|r |cffc7c7cf"..silver.."s|r |cffcd7f32"..copper.."c|r"
end
function U:Price(point) return self:Money(G.Pricing:Value(point)) end
function U:Notify(message)
    self.notice=message; self:Refresh(true)
end
function U:Filter()
    if G.Market.building and not G.Market.indexReady then self:Refresh(true); return end
    self.filtered=G.Market:List(self.search:GetText(),self.sortKey,self.descending,self.view=="history")
    self.indexRef=G.Market.index; self.filterValue=self.search:GetText(); self.filterSort=tostring(self.sortKey)..tostring(self.descending)..self.view
    self.page=math.min(self.page,math.max(1,math.ceil(table.getn(self.filtered)/self.pageSize)))
    self:Refresh(true)
end
function U:Sort(key)
    if self.sortKey==key then self.descending=not self.descending else self.sortKey=key; self.descending=false end
    self.page=1; self:Filter()
end
function U:Select(entry)
    self.selected=entry; self.historyPage=1; self.confirm=nil; self.notice=nil; self.comparisonPreview=nil
    local key=G.Pricing:MemoryKey(G.Market.scope,entry.itemKey,entry.quantity)
    self.memoryKey=key
    local preference=G.Storage.db and G.Storage.db.pricePreferences[key]
    local options,reason=G.Pricing:Options(preference or (G.Storage.db and G.Storage.db.pricePreferences.defaults))
    self.options=options or G.Pricing:Options()
    if not options then self.notice=reason.."; showing session defaults for review" end
    local memory=G.Storage.db and G.Storage.db.personalPriceHistory[key]
    self.manual:SetText(type(memory)=="table" and type(memory.manual)=="table" and memory.manual.total or "")
    self.quantity:SetText(tostring(entry.quantity)); self.cost:SetText("")
    local vendor=G.Vendor:Lookup(entry.itemID); self.vendor:SetText(vendor~=nil and string.format("%.0f",vendor) or "")
    self:Refresh(true)
end
function U:Context()
    local entry=self.selected
    if not entry then return nil end
    local latest=type(entry.latest)=="table" and entry.latest or {}
    local quantity=tonumber(self.quantity:GetText())
    local key=quantity and G.Pricing:MemoryKey(G.Market.scope,entry.itemKey,quantity)
    local memory=key and G.Storage.db and G.Storage.db.personalPriceHistory[key]
    memory=type(memory)=="table" and memory or {}
    local vendor=G.Vendor:Lookup(entry.itemID)
    return {options=self.options,quantity=quantity,cohortQuantity=entry.quantity,
        sample=latest.sample,at=latest.at,now=G.Compat:Epoch(),days=entry.days,manual=memory.manual,listed=memory.listed,
        fixedTotal=tonumber(self.manual:GetText()),fee=G.Deals and G.Deals:PricingFees(),cost=tonumber(self.cost:GetText()) or (G.Inventory and G.Inventory:Cost(entry.itemKey,quantity)),invalidCost=self.cost:GetText()==nil,vendor=vendor,
        unknownSellers=latest.unknownSellers,concentrated=latest.concentrated,partial=latest.partial,chargeCaveat=true}
end
function U:CycleStrategy()
    if not self.options then return end
    local nextIndex=1
    for i,strategy in ipairs(G.Pricing.strategies) do if strategy==self.options.strategy then nextIndex=math.mod(i,table.getn(G.Pricing.strategies))+1 end end
    self.options.strategy=G.Pricing.strategies[nextIndex]; self.confirm=nil
    self:Refresh(true)
end
function U:SaveOptions(global)
    if not self.options or G.Storage.readOnly or not G.Storage.db then self:Notify(G:Text("NOT_SAVING")); return end
    local checked,reason=G.Pricing:Options(self.options)
    if not checked then self:Notify(reason); return end
    local key=global and "defaults" or self.memoryKey
    if not key then return end
    local existing=G.Storage.db.pricePreferences[key]
    if existing~=nil and (type(existing)~="table" or not G.Pricing:Options(existing)) then self:Notify("Unsupported preferences preserved"); return end
    G.Storage.db.pricePreferences[key]=checked; self:Notify(global and G:Text("GLOBAL_SAVED") or G:Text("ITEM_SAVED"))
end
function U:SaveManual()
    local context=self:Context()
    if not context then return end
    local total=tonumber(self.manual:GetText())
    -- Check warnings against the entered price, not just against the recommendation.
    local fixed=G.Schema:CopyShallow(context); fixed.options=G.Schema:CopyShallow(context.options); fixed.options.strategy="Fixed Price"; fixed.fixedTotal=total
    local check=G.Pricing:Recommend(fixed)
    if not check.total then self:Notify(check.reason); return end
    local signature=string.format("%.0f",total)..":"..context.quantity..":"..table.concat(check.warnings,";")
    local confirmed=self.confirm==signature
    local key=G.Pricing:MemoryKey(G.Market.scope,self.selected.itemKey,context.quantity)
    local ok,reason=G.Pricing:SaveManual(key,total,context.quantity,confirmed,check.warnings)
    if not ok and table.getn(check.warnings)>0 and not confirmed then
        self.confirm=signature; self:Notify(G:Text("CONFIRM_MANUAL").." "..table.concat(check.warnings,"; "))
    else self.confirm=nil; self:Notify(ok and G:Text("MANUAL_SAVED") or reason) end
end
function U:Create()
    local f=CreateFrame("Frame","GoblinomicsMarketFrame",UIParent); self.frame=f
    f:SetWidth(1060); f:SetHeight(700); f:SetPoint("CENTER",UIParent,"CENTER",0,0); f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    if f.SetBackdrop then f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,insets={left=8,right=8,top=8,bottom=8}}) end
    f:SetScript("OnDragStart",function() if not U.isMaximized then f:StartMoving() end end)
    f:SetScript("OnDragStop",function() f:StopMovingOrSizing(); if not U.isMaximized then U:RememberNormalPoint() end end)
    f:SetScript("OnHide",function()
        f:StopMovingOrSizing(); for _,field in ipairs({U.search,U.manual,U.quantity,U.cost,U.vendor}) do field:ClearFocus() end
        if G.TradeUI then G.TradeUI:Hide() end
        if G.SellUI then G.SellUI:Hide() end
        if G.PriceChart then G.PriceChart:Hide() end
        G.AHUI:MainHidden()
    end)
    G.Theme:Register(f,"window")
    self.wordmark=G.Branding:Wordmark(f,24,-12,252)
    if not self.wordmark then
        text(f,G:Text("TITLE"),24,-22,252,"GameFontNormalLarge"); text(f,G:Text("TAGLINE"),24,-46,252)
    end
    self.headerIdentity=text(f,"",300,-22,360,"GameFontNormal")
    self.headerCash=text(f,"",300,-47,360,"GameFontNormalLarge")
    self.headerAuction=text(f,"",300,-77,360)
    local menu=CreateFrame("Frame","GoblinomicsToolsMenu",f); self.toolsMenu=menu
    menu:SetWidth(236); menu:SetHeight(264); menu:SetPoint("TOPRIGHT",f,"TOPRIGHT",-24,-94); menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:EnableMouse(true)
    G.Theme:Register(menu,"window")
    button(f,G:Text("SETTINGS").." / ...",690,-38,140,function() if menu:IsShown() then menu:Hide() else menu:Show() end end)
    local function tool(label,y,callback) return button(menu,G:Text(label),16,y,204,function() menu:Hide(); callback() end) end
    tool("SETTINGS",-16,function() G.UI:Show("settings") end)
    tool("TAB_COMPARE",-49,function() U:Navigate("compare") end)
    tool("DIAGNOSTICS",-82,function() G.UI:Show("diagnostics") end)
    tool("TAB_ABOUT",-115,function() U:Navigate("about") end)
    tool("REBUILD_PRICES",-148,function() U.notice=nil; G.Market:Invalidate(); G.Market:Begin(); U:Refresh(true) end)
    self.nativeAuctionButton=tool("DEFAULT_AH",-181,function()
        local ok,why=G.AHUI:UseNative()
        if not ok then U:Notify(why) end
    end)
    tool("DEALS",-214,function() U:Navigate("deals") end)
    menu:Hide()
    local close=CreateFrame("Button","GoblinomicsMarketClose",f,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-6,-6); close:SetScript("OnClick",function() f:Hide() end)
    self.maximizeButton=CreateFrame("Button","GoblinomicsMaximize",f,"UIPanelButtonTemplate2")
    self.maximizeButton:SetWidth(104); self.maximizeButton:SetHeight(24); self.maximizeButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-38,-8)
    self.maximizeButton:SetScript("OnClick",function() U:ToggleMaximize() end); G.Theme:Register(self.maximizeButton,"button")
    self.tabs={}
    for i,name in ipairs({"buy","sell","auctions","market","scan","finance"}) do
        local view=name
        self.tabs[name]=button(f,G:Text("TAB_"..string.upper(name)),24+(i-1)*162,-108,154,function() U:Navigate(view) end)
        self.tabs[name].goblinomicsTabIndex=i
    end
    self.content=CreateFrame("Frame",nil,f); self.content:SetPoint("TOPLEFT",f,"TOPLEFT",0,-56); self.content:SetWidth(860); self.content:SetHeight(530)
    self.search=input(self.content,"GoblinomicsMarketSearch",30,-116,260,128)
    text(self.content,G:Text("SEARCH_OBSERVED"),24,-100,390)
    self.search:SetScript("OnTextChanged",function()
        G.Work:Cancel(U.searchTask); U.searchTask=G.Work:After(0.2,function() U.searchTask=nil; U.page=1; U:Filter() end)
    end)
    self.updateButton=button(self.content,G:Text("UPDATE_PRICES"),300,-116,116,function() U:Navigate("scan") end)
    self.columnButtons={
        name=button(self.content,G:Text("ITEM_COLUMN"),24,-147,226,function() U:Sort("name") end),
        quantity=button(self.content,G:Text("STACK"),254,-147,50,function() U:Sort("quantity") end),
        price=button(self.content,G:Text("UNIT_COLUMN"),308,-147,108,function() U:Sort("price") end)}
    for _,column in pairs(self.columnButtons) do column.goblinomicsSkin.kind="column" end
    for i=1,40 do
        local index=i
        local b=CreateFrame("Button","GoblinomicsMarketRow"..i,self.content)
        b:SetPoint("TOPLEFT",self.content,"TOPLEFT",24,-174-(i-1)*25); b:SetWidth(392); b:SetHeight(24)
        b.goblinomicsLayout="row"; self:Track(b,self.content,24,-174-(i-1)*25,392,24,"row")
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        if b.SetBackdrop then b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}) end
        if b.SetBackdropColor then local shade=math.mod(i,2)==0 and 0.10 or 0.06; b:SetBackdropColor(shade,shade,shade,0.8) end
        b:SetScript("OnClick",function() if U.rows[index].entry then U:Select(U.rows[index].entry) end end)
        b:SetScript("OnEnter",function() if U.rows[index].entry then U:ItemTooltip(U.rows[index].entry,b) end end)
        b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        self.rows[i]={button=b,name=text(b,"",7,-5,222),quantity=text(b,"",237,-5,42),price=text(b,"",286,-5,104)}
    end
    self.pageText=text(self.content,"",100,-492,230)
    button(self.content,G:Text("PREVIOUS"),24,-485,70,function() U.page=math.max(1,U.page-1); U:Refresh(true) end)
    button(self.content,G:Text("NEXT"),340,-485,76,function() U.page=math.min(math.max(1,math.ceil(table.getn(U.filtered or {})/U.pageSize)),U.page+1); U:Refresh(true) end)
    self.itemTitle=text(self.content,G:Text("SELECT_ITEM"),440,-118,390,"GameFontNormalLarge")
    self.itemMeta=text(self.content,"",440,-143,390)
    self.cards={}
    for i,key in ipairs({"LATEST_LOW","TODAY_MEDIAN","HISTORY_VALUE","VENDOR_UNIT"}) do
        local x=440+math.mod(i-1,2)*198; local y=-173-math.floor((i-1)/2)*51
        text(self.content,G:Text(key),x,y,190,"GameFontNormal")
        self.cards[i]=text(self.content,"",x,y-20,190)
    end
    self.views={}
    for _,view in ipairs({"market","history","pricing"}) do
        local panel=CreateFrame("Frame",nil,self.content); panel:SetPoint("TOPLEFT",self.content,"TOPLEFT",440,-280); panel:SetWidth(390); panel:SetHeight(235); self.views[view]=panel
        panel.goblinomicsLayout="detail"; self:Track(panel,self.content,440,-280,390,235,"detail")
    end
    self.facts=text(self.views.market,"",0,0,390)
    self.suggestion=text(self.views.market,"",0,-116,390,"GameFontNormalLarge")
    self.explanation=scrollText(self.views.market,"GoblinomicsMarketRationale",0,-149,390,61)
    self.marketHistoryButton=button(self.views.market,G:Text("PRICE_GRAPH"),0,-218,140,function() U:Navigate("chart") end)
    self.marketDealsButton=button(self.views.market,G:Text("DEALS"),330,-218,100,function() U:Navigate("deals") end)
    self.marketSearchButton=button(self.views.market,G:Text("SEARCH_AH"),150,-218,170,function()
        if not U.selected then return end
        if not G.Scan.opened then U.notice=G:Text("AH_CLOSED"); U:Refresh(true); return end
        local name=U.selected.name; U:Navigate("buy")
        G.TradeUI.name:SetText(name); G.TradeUI.category=nil; G.TradeUI.subcategory=nil; G.TradeUI:Run()
    end)
    self.historyLines={}
    text(self.views.history,G:Text("DAILY_HISTORY"),0,0,390,"GameFontNormal")
    text(self.views.history,"Date",0,-26,82,"GameFontNormal"); text(self.views.history,"Median",85,-26,80,"GameFontNormal")
    text(self.views.history,"Range",170,-26,166,"GameFontNormal"); text(self.views.history,"Rows",342,-26,48,"GameFontNormal")
    for i=1,7 do
        local y=-46-(i-1)*18
        self.historyLines[i]={date=text(self.views.history,"",0,y,82),median=text(self.views.history,"",85,y,80),range=text(self.views.history,"",170,y,166),count=text(self.views.history,"",342,y,48)}
        for _,line in pairs(self.historyLines[i]) do line:SetHeight(18) end
    end
    self.historyEmpty=text(self.views.history,G:Text("NO_HISTORY"),0,-77,390)
    button(self.views.history,"<",300,-3,40,function() U.historyPage=math.max(1,U.historyPage-1); U:Refresh(true) end)
    button(self.views.history,">",346,-3,40,function() U.historyPage=math.min(U.historyMax or 1,U.historyPage+1); U:Refresh(true) end)
    self.personal=text(self.views.history,"",0,-181,390)
    button(self.views.history,G:Text("TAB_MARKET"),0,-218,125,function() U:Navigate("market") end)
    button(self.views.history,G:Text("TAB_SELL"),135,-218,125,function() U:Navigate("sell") end)
    button(self.views.history,G:Text("PRICE_GRAPH"),270,-218,120,function() U:Navigate("chart") end)
    local p=self.views.pricing
    self.strategy=button(p,G:Text("SELECT_ITEM"),0,0,238,function() U:CycleStrategy() end)
    text(p,G:Text("STACK"),252,2,72); self.quantity=input(p,"GoblinomicsPriceQuantity",313,0,66,6)
    text(p,G:Text("MANUAL_COPPER"),0,-36,188); text(p,G:Text("COST_COPPER"),204,-36,186)
    self.manual=moneyInput(p,"GoblinomicsManualPrice",6,-53); self.cost=moneyInput(p,"GoblinomicsPreviewCost",210,-53)
    text(p,G:Text("VENDOR_STATIC"),0,-86,390); self.vendor=input(p,"GoblinomicsStaticVendor",6,-103,113)
    button(p,G:Text("SAVE_VENDOR"),132,-103,123,function()
        if not U.selected then return end
        local ok,reason=G.Vendor:Set(U.selected.itemID,tonumber(U.vendor:GetText())); U:Notify(ok and G:Text("VENDOR_SAVED") or reason)
    end)
    button(p,G:Text("USE_SUGGESTION"),262,-103,125,function() local context=U:Context(); if context then local result=G.Pricing:Recommend(context); if result.total then U.manual:SetText(result.total); U.confirm=nil else U.notice=result.reason end end; U:Refresh(true) end)
    self.saveManual=button(p,G:Text("SAVE_MANUAL"),0,-138,160,function() U:SaveManual() end)
    button(p,G:Text("STRATEGY_OPTIONS"),170,-138,218,function() U:ShowOptions() end)
    self.priceReason=scrollText(p,"GoblinomicsPricingRationale",0,-176,390,60)
    self.sellHint=text(self.content,G:Text("SELL_PREVIEW_NOTICE"),440,-512,390)
    self.financePanel=CreateFrame("Frame",nil,f); self.financePanel:SetPoint("TOPLEFT",f,"TOPLEFT",24,-174); self.financePanel:SetWidth(804); self.financePanel:SetHeight(390)
    G.Theme:Register(self.financePanel,"window")
    self.financeCash=text(self.financePanel,"",0,0,1); self.financeCash:Hide()
    self.auctionsPanel=CreateFrame("Frame",nil,f); self.auctionsPanel:SetPoint("TOPLEFT",f,"TOPLEFT",24,-174); self.auctionsPanel:SetWidth(804); self.auctionsPanel:SetHeight(390)
    text(self.auctionsPanel,G:Text("TAB_AUCTIONS"),0,0,790,"GameFontNormalLarge")
    text(self.auctionsPanel,G:Text("AUCTIONS_PENDING"),0,-45,790)
    button(self.auctionsPanel,G:Text("DEFAULT_AH"),0,-130,210,function() U.nativeAuctionButton:GetScript("OnClick")() end)
    self.scanPanel=CreateFrame("Frame",nil,f); self.scanPanel:SetPoint("TOPLEFT",f,"TOPLEFT",24,-174); self.scanPanel:SetWidth(804); self.scanPanel:SetHeight(390)
    self:CreateScanPanel()
    self.comparisonPanel=CreateFrame("Frame",nil,f); self.comparisonPanel:SetPoint("TOPLEFT",f,"TOPLEFT",24,-174); self.comparisonPanel:SetWidth(804); self.comparisonPanel:SetHeight(390)
    self:CreateComparisonPanel()
    self.aboutPanel=CreateFrame("Frame",nil,f); self.aboutPanel:SetPoint("TOPLEFT",f,"TOPLEFT",24,-174); self.aboutPanel:SetWidth(804); self.aboutPanel:SetHeight(390)
    local left,right=G.Branding:About(self.aboutPanel,82,0,640)
    self.aboutLeft=left; self.aboutRight=right
    if not left or not right then
        if left then left:Hide() end; if right then right:Hide() end
        local unavailable=text(self.aboutPanel,G:Text("ARTWORK_UNAVAILABLE"),82,-150,640,"GameFontNormalLarge"); unavailable:SetJustifyH("CENTER")
    end
    self.aboutVersion=text(self.aboutPanel,"",0,-330,804,"GameFontNormalLarge"); self.aboutVersion:SetJustifyH("CENTER")
    local about=text(self.aboutPanel,G:Text("ABOUT_BODY"),0,-357,804); about:SetJustifyH("CENTER")
    self.aboutBody=about
    self.aboutDeveloper=text(self.aboutPanel,G:Text("ABOUT_DEVELOPER"),0,0,352,"GameFontNormalLarge")
    self.aboutThanks=text(self.aboutPanel,G:Text("ABOUT_THANKS"),0,0,352)
    self.aboutGuild=G.Branding:Guild(self.aboutPanel,0,0,128)
    for _,panel in ipairs({self.financePanel,self.auctionsPanel,self.scanPanel,self.comparisonPanel,self.aboutPanel}) do
        panel.goblinomicsLayout="full"; self:Track(panel,f,24,-174,804,390,"full")
    end
    self:Track(self.scanBar,self.scanPanel,0,-249,790,16,"bar")
    self.footer=text(f,"",24,-588,806)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsMarketFrame") end
    self.ready=true; if G.Status then G.Status:Create(f) end; f:Hide()
end
function U:Navigate(view)
    self.view=view
    if self.toolsMenu then self.toolsMenu:Hide() end
    if G.Market.dirty and (view=="buy" or view=="market" or view=="history" or view=="pricing" or view=="chart") then G.Market:Begin() end
    self:Refresh(true)
end
function U:Primary()
    if self.view=="pricing" then return "sell" end
    if self.view=="history" or self.view=="compare" or self.view=="deals" or self.view=="chart" then return "market" end
    return self.view
end
function U:CreateComparisonPanel()
    local p=self.comparisonPanel
    self.comparisonTitle=text(p,G:Text("SELECT_ITEM"),0,0,804,"GameFontNormalLarge")
    text(p,G:Text("COMPARE_HINT"),0,-28,804)
    text(p,G:Text("COMPARE_SOURCE"),0,-52,110,"GameFontNormal")
    text(p,G:Text("COMPARE_UNIT_PRICE"),130,-52,152,"GameFontNormal")
    text(p,G:Text("COMPARE_TYPE"),290,-52,260,"GameFontNormal")
    text(p,G:Text("COMPARE_SCOPE"),560,-52,236,"GameFontNormal")
    self.comparisonRows={}
    for i=1,4 do
        local y=-75-(i-1)*72
        self.comparisonRows[i]={source=text(p,"",0,y,110,"GameFontNormal"),price=text(p,"",130,y,152),kind=text(p,"",290,y,260),scope=text(p,"",560,y,236),note=text(p,"",0,y-29,798)}
        self.comparisonRows[i].kind:SetHeight(28); self.comparisonRows[i].scope:SetHeight(28); self.comparisonRows[i].note:SetHeight(42)
    end
    button(p,G:Text("COMPARE_REFRESH"),0,-368,180,function() U.comparisonPreview=nil; U:Refresh(true) end)
    button(p,G:Text("COMPARE_SAVE"),195,-368,210,function()
        local ok,reason=G.Comparison:Save(U.comparisonPreview)
        U:Notify(reason)
    end)
    button(p,G:Text("TAB_MARKET"),420,-368,150,function() U.view="market"; U:Refresh(true) end)
end
function U:RefreshComparison()
    local entry=self.selected
    if not entry then
        self.comparisonTitle:SetText(G:Text("COMPARE_SELECT"))
        for _,row in ipairs(self.comparisonRows) do for _,field in pairs(row) do field:SetText("") end end
        return
    end
    self.comparisonTitle:SetText(entry.name.." - "..G:Text("STACK").." "..entry.quantity)
    if not self.comparisonPreview then
        local preview,reason=G.Comparison:Read(entry); self.comparisonPreview=preview
        if not preview then self.notice=reason; return end
    end
    local preview=self.comparisonPreview
    local own=type(entry.latest)=="table" and entry.latest or {}
    local identity=G.Storage.identity
    local records={{source="Goblinomics",point=own.low,statistic="Latest observed low; median "..self:Money(G.Pricing:Value(own.median),true),
        scope=identity.realm.." / "..identity.faction,age="Observed "..tostring(G:IsFinite(own.at) and G.Compat:SafeCall("date","%Y-%m-%d %H:%M",own.at) or "unknown"),
        match="Exact raw variant/stack; listings, not sales; AH pool unverified"}}
    for _,record in ipairs(preview.records) do table.insert(records,record) end
    for i,record in ipairs(records) do
        local row=self.comparisonRows[i]
        row.source:SetText(record.source); row.price:SetText(self:Money(G.Pricing:Value(record.point),true))
        row.kind:SetText(record.statistic); row.scope:SetText(record.scope or "")
        local note=record.match..". "..record.age
        if record.source=="aux" and record.daily then note="Stored daily low: "..self:Money(G.Pricing:Value(record.daily),true)..". "..note end
        if not record.point then note=record.status..". "..G:Text("COMPARE_NOT_LOADED") end
        if record.fromCache then note=G:Text("COMPARE_CACHED").." "..note.."; copied "..tostring(G:IsFinite(record.copiedAt) and G.Compat:SafeCall("date","%Y-%m-%d %H:%M",record.copiedAt) or "unknown") end
        if record.source=="aux" and record.point then note=note.."; "..record.status end
        row.note:SetText(note)
    end
end
function U:ItemTooltip(entry,owner)
    if not G.Compat:ItemTooltip(owner,entry.itemKey,entry.name) then return end
    local point=type(entry.latest)=="table" and entry.latest or {}
    if not G.Storage:GetSetting("tooltipPrices") then
        GameTooltip:AddLine("Observed low / unit: "..self:Price(point.low))
        GameTooltip:AddLine("Static NPC sell / item: "..self:Money(G.Vendor:Lookup(entry.itemID)))
    end
    GameTooltip:AddLine("Stack cohort: "..entry.quantity.."; observed rows: "..tostring(point.count or 0))
    GameTooltip:AddLine(G:Text("OBSERVATION_NOTICE"))
    GameTooltip:Show()
end
function U:CreateScanPanel()
    local p=self.scanPanel
    text(p,G:Text("SCAN_SIMPLE_TITLE"),0,0,790,"GameFontNormalLarge")
    text(p,G:Text("SCAN_SIMPLE_HINT"),0,-31,790)
    text(p,G:Text("SCAN_NAMES"),0,-49,500)
    self.scanInput=input(p,"GoblinomicsWorkbenchScanName",6,-65,500,4096)
    self.categoryButton=button(p,G:Text("LOAD_CATEGORIES"),526,-65,270,function()
        local categories=G.AHUI:Categories()
        if table.getn(categories)==0 then U:Notify(G:Text("NO_CATEGORIES")); return end
        U.categoryIndex=math.mod(U.categoryIndex or 0,table.getn(categories))+1
        U.categoryChoice=categories[U.categoryIndex]; U.categoryButton:SetText(U.categoryChoice.name.." >")
    end)
    local function action(mode)
        local ok,reason
        if mode=="pause" then ok,reason=G.Scan:Pause()
        elseif mode=="cancel" then ok,reason=G.Scan:Cancel()
        elseif mode=="resume" then ok,reason=G.Scan:Resume()
        elseif mode=="category" then
            if not U.categoryChoice then U:Notify(G:Text("CHOOSE_CATEGORY")); return end
            ok,reason=G.Scan:Start(mode,tostring(U.categoryChoice.id))
        else ok,reason=G.Scan:Start(mode,U.scanInput:GetText()) end
        U.notice=ok and nil or reason; U:Refresh(true)
    end
    for i,mode in ipairs({"full","item","shopping","category"}) do
        local verb=mode
        button(p,G:Text("SCAN_"..string.upper(mode)),(i-1)*162,-105,154,function() action(verb) end)
    end
    for i,mode in ipairs({"pause","resume","cancel"}) do local verb=mode; button(p,G:Text("SCAN_"..string.upper(mode)),(i-1)*162,-139,154,function() action(verb) end) end
    self.scanState=text(p,"",0,-186,790,"GameFontNormalLarge")
    self.scanProgress=text(p,"",0,-221,790)
    self.scanBar=CreateFrame("StatusBar","GoblinomicsScanProgressBar",p); self.scanBar:SetPoint("TOPLEFT",p,"TOPLEFT",0,-249); self.scanBar:SetWidth(790); self.scanBar:SetHeight(16)
    if self.scanBar.SetStatusBarTexture then self.scanBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); self.scanBar:SetStatusBarColor(0.85,0.66,0.15); self.scanBar:SetMinMaxValues(0,1) end
    self.scanQuality=text(p,"",0,-279,790)
    button(p,G:Text("VIEW_PRICES"),0,-332,180,function() U.view="market"; if G.Market.dirty then G.Market:Begin() end; U:Refresh(true) end)
    button(p,G:Text("TECHNICAL_REPORT"),195,-332,180,function() G.ScanUI:Show() end)
    text(p,G:Text("SCAN_RESTART_NOTICE"),0,-367,790)
end
function U:StartFullScan()
    if G.Auction.lease or G.Scan:Active() or G.Scan.preparing or G.Scan.state=="Paused" then
        self:Notify(G:Text("SCAN_FINISH_OPERATION")); return nil
    end
    self.notice=nil; self:Navigate("scan")
    if not G.Scan.opened then self:Notify(G:Text("AH_CLOSED")); return nil end
    local ok,reason=G.Scan:Start("full","")
    if not ok then self:Notify(reason) end
    return ok,reason
end
function U:RefreshHeader()
    if not self.ready then return end
    local identity=G.Storage.identity
    self.headerIdentity:SetText(identity and (identity.name.." - "..identity.realm.." / "..identity.faction) or G:Text("IDENTITY_PENDING"))
    self.headerCash:SetText(G:Text("BALANCE")..": "..self:Money(G.Compat:Money()))
    self.financeCash:SetText(self.headerCash:GetText())
    local history=self.view=="market" or self.view=="history" or self.view=="chart" or self.view=="compare" or (self.view=="buy" and not G.Scan.opened)
    self.headerAuction:SetText(G:Text(history and "SAVED_SCAN_SOURCE" or G.Scan.opened and "LIVE_AH_SOURCE" or "AH_CLOSED"))
    if G.Scan.opened and not G.Scan:Active() and G.Scan.state~="Paused" and not G.Auction.lease then self.nativeAuctionButton:Enable() else self.nativeAuctionButton:Disable() end
end
function U:RefreshScanProgress(force)
    if not self.ready or self.view~="scan" or not self.frame:IsShown() or not self.scanPanel:IsShown() then return end
    local now=G.Work.elapsed
    if not force and self.scanRefreshed and now-self.scanRefreshed<0.1 then return end
    self.scanRefreshed=now
    local r=G.Scan.record
    local state=G.L["SCAN_STATUS_"..G.Scan.state] or G.Scan.state
    self.scanState:SetText(G:Text("SCAN_STATE")..": "..state)
    self.scanProgress:SetText(G.Scan.preparing and G.Market.status or (r and G.Status:PageText() or G:Text("NO_ACTIVE_SCAN")))
    self.scanQuality:SetText(G.Scan.prepareError or (G.Scan.preparing and "Old raw results are being summarized and cleared; scanning starts automatically." or (r and (r.reason or (tostring(r.incompletePages).." pages with missing fields/gaps. "..G:Text("OBSERVATION_NOTICE"))) or "")))
    if self.scanBar.SetValue then
        local progress=0
        if r and G:IsFinite(r.reportedTotal) and r.reportedTotal>0 and r.mode~="shopping" then progress=math.min(1,r.passPages/math.max(1,math.ceil(r.reportedTotal/G.Auction.pageSize))) end
        if r and r.state=="Complete" then progress=1 end
        self.scanBar:SetValue(progress)
    end
    if G.Scan:Active() and G.Status.summary then G.Status.summary:SetText(G.Status:PageText()) end
end
function U:Refresh(force)
    if not self.ready or not self.frame:IsShown() then return end
    if self.view~="chart" then G.PriceChart:Hide() end
    self:RefreshScanProgress(force)
    local now=G.Work.elapsed
    if not force and self.refreshed and now-self.refreshed<0.5 then return end
    self.refreshed=now
    self:RefreshHeader()
    if G.Status then G.Status:Refresh() end
    for name,b in pairs(self.tabs) do if name==self:Primary() then b:Disable() else b:Enable() end end
    G.Theme:RefreshButtons()
    local footer=(self.view=="buy" and G:Text("BUY_PREVIEW_NOTICE")) or (self.view=="pricing" and G:Text("SELL_PREVIEW_NOTICE")) or ((self.view=="about" or self.view=="finance" or self.view=="auctions") and G:Text("SAVE_NOTE")) or G.Market:ProgressText()
    self.footer:SetText(string.sub(self.notice or footer,1,210))
    self.footer:Show()
    self.sellHint:Hide(); self.financePanel:Hide(); self.auctionsPanel:Hide()
    if self.view=="chart" then
        G.TradeUI:Hide(); G.SellUI:Hide(); if G.DealsUI then G.DealsUI:Hide() end
        self.content:Hide(); self.scanPanel:Hide(); self.comparisonPanel:Hide(); self.aboutPanel:Hide(); self.footer:Hide()
        G.PriceChart:Show(self.frame,self.selected); return
    end
    if self.view=="deals" then
        G.TradeUI:Hide(); G.SellUI:Hide(); self.content:Hide(); self.scanPanel:Hide(); self.comparisonPanel:Hide(); self.aboutPanel:Hide(); self.footer:Hide()
        G.DealsUI:Show(self.frame); return
    end
    if G.DealsUI then G.DealsUI:Hide() end
    if self.view=="sell" then
        G.TradeUI:Hide(); self.content:Hide(); self.scanPanel:Hide(); self.comparisonPanel:Hide(); self.aboutPanel:Hide(); self.footer:Hide()
        G.SellUI:Show(self.frame); return
    end
    G.SellUI:Hide()
    if (self.view=="buy" and G.Scan.opened) or self.view=="auctions" then
        self.content:Hide(); self.scanPanel:Hide(); self.comparisonPanel:Hide(); self.aboutPanel:Hide()
        G.TradeUI:Show(self.frame,self.view); self.footer:Hide(); return
    end
    G.TradeUI:Hide()
    if self.view=="finance" or self.view=="auctions" then
        self.content:Hide(); self.scanPanel:Hide(); self.comparisonPanel:Hide(); self.aboutPanel:Hide()
        if self.view=="finance" then self.financePanel:Show(); G.FinanceUI:Integrated(self.financePanel) else self.auctionsPanel:Show() end
        return
    end
    if self.view=="about" then
        self.content:Hide(); self.scanPanel:Hide(); self.comparisonPanel:Hide(); self.aboutPanel:Show()
        self.aboutVersion:SetText("Goblinomics "..G.version.." / Milestone "..G.milestone); return
    end
    self.aboutPanel:Hide()
    if self.view=="compare" then
        self.content:Hide(); self.scanPanel:Hide(); self.comparisonPanel:Show(); self:RefreshComparison(); return
    end
    self.comparisonPanel:Hide()
    if self.view=="scan" then
        self.content:Hide(); self.scanPanel:Show()
        self:RefreshScanProgress(force)
        return
    end
    self.scanPanel:Hide(); self.content:Show()
    for name,p in pairs(self.views) do if name==self.view or (self.view=="buy" and name=="market") then p:Show() else p:Hide() end end
    local loading=G.Market.building and not G.Market.indexReady
    if not loading and (self.indexRef~=G.Market.index or self.filterValue~=self.search:GetText() or self.filterSort~=tostring(self.sortKey)..tostring(self.descending)..self.view) then
        self.filtered=G.Market:List(self.search:GetText(),self.sortKey,self.descending,self.view=="history")
        self.indexRef=G.Market.index; self.filterValue=self.search:GetText(); self.filterSort=tostring(self.sortKey)..tostring(self.descending)..self.view
    end
    local list=not loading and self.filtered or {}
    self.page=math.min(self.page,math.max(1,math.ceil(table.getn(list)/self.pageSize)))
    for i,row in ipairs(self.rows) do
        row.entry=i<=self.pageSize and list[(self.page-1)*self.pageSize+i] or nil
        if row.entry then
            local entry=row.entry; local latest=type(entry.latest)=="table" and entry.latest or {}
            row.name:SetText(G.TradeUI:QualityName(entry,string.sub(entry.name,1,math.max(30,math.floor(row.name:GetWidth()/6)))))
            G.Theme:SelectRow(row.button,entry==self.selected)
            G.TradeUI:ColorRow(row,entry)
            row.quantity:SetText(tostring(entry.quantity)); row.price:SetText(self:Money(G.Pricing:Value(latest.low),true)); row.button:Show()
        else row.button:Hide() end
    end
    self.pageText:SetText(loading and "Loading prices..." or self.page.." / "..math.max(1,math.ceil(table.getn(list)/self.pageSize)).."   ("..table.getn(list).." entries)")
    local entry=not loading and self.selected
    if entry then
        self.itemTitle:SetText(entry.name); self.itemMeta:SetText("Stack: "..entry.quantity.." | Item ID: "..entry.itemID)
        local latest=type(entry.latest)=="table" and entry.latest or {}
        local today=G.Market:Day(G.Compat:Epoch()); local day=today and entry.days[today]
        local history=G.Pricing:Historical(entry.days,G.Compat:Epoch(),self.options.halfLife)
        self.cards[1]:SetText(self:Price(latest.low)); self.cards[2]:SetText(self:Price(day and day.median)); self.cards[3]:SetText(self:Price(history)); self.cards[4]:SetText(self:Money(G.Vendor:Lookup(entry.itemID)))
        local observed=G:IsFinite(latest.at) and G.Compat:SafeCall("date","%Y-%m-%d %H:%M",latest.at) or "unknown"
        self.facts:SetText("Observed range / unit: "..self:Price(latest.low).." - "..self:Price(latest.high).."\nBuyout rows: "..tostring(latest.count or 0).."; bid-only: "..tostring(latest.bidOnly or 0).."\nMissing sellers: "..tostring(latest.unknownSellers or 0).."; own rows excluded: "..tostring(latest.ownExcluded or 0).."\nSource: "..tostring(latest.source or "unknown").." / "..tostring(latest.mode or "unknown").."\nObserved: "..tostring(observed).." (client calendar)\n"..G:Text("OBSERVATION_NOTICE"))
        local context=self:Context(); local result=G.Pricing:Recommend(context)
        self.suggestion:SetText(G:Text("SUGGESTED_STACK")..": "..self:Money(result.total))
        local why=result.reason.."\n"..G:Text("CONFIDENCE")..": "..result.confidence
        if table.getn(result.warnings)>0 then why=why.."\n"..table.concat(result.warnings,"; ") end
        self:SetExplanation(self.explanation,why); self:SetExplanation(self.priceReason,why)
        self.strategy:SetText(self.options.strategy.." >"); self.saveManual:SetText(G:Text(self.confirm and "CONFIRM_SAVE" or "SAVE_MANUAL"))
        local days={}; for date in pairs(entry.days) do table.insert(days,date) end; table.sort(days,function(a,b) return a>b end)
        self.historyMax=math.max(1,math.ceil(table.getn(days)/7)); self.historyPage=math.min(self.historyPage,self.historyMax)
        if table.getn(days)==0 then self.historyEmpty:Show() else self.historyEmpty:Hide() end
        for i,line in ipairs(self.historyLines) do local date=days[(self.historyPage-1)*7+i]; local point=date and entry.days[date]
            line.date:SetText(date or ""); line.median:SetText(point and self:Money(G.Pricing:Value(point.median),true) or "")
            line.range:SetText(point and (self:Money(G.Pricing:Value(point.low),true).." - "..self:Money(G.Pricing:Value(point.high),true)) or "")
            line.count:SetText(point and tostring(point.count) or "")
        end
        local memory=G.Storage.db.personalPriceHistory[self.memoryKey]; memory=type(memory)=="table" and memory or {}
        self.personal:SetText("Manual stack: "..self:Money(type(memory.manual)=="table" and memory.manual.total).."\nLast listed stack: "..self:Money(type(memory.listed)=="table" and memory.listed.total).."\nConfirmed sale stack: "..self:Money(type(memory.sold)=="table" and memory.sold.total))
    else
        for _,panel in pairs(self.views) do panel:Hide() end
        self.itemTitle:SetText(G:Text("SELECT_ITEM")); self.itemMeta:SetText(G:Text("SEARCH_HINT"))
        for _,card in ipairs(self.cards) do card:SetText(G:Text("UNKNOWN_VALUE")) end
    end
end
function U:ShowOptions()
    if not self.selected then return end
    if not self.optionsFrame then
        local f=CreateFrame("Frame","GoblinomicsStrategyOptions",self.frame); self.optionsFrame=f
        f:SetWidth(440); f:SetHeight(394); f:SetPoint("CENTER",self.frame,"CENTER",0,0); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true)
        if f.SetBackdrop then f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,insets={left=8,right=8,top=8,bottom=8}}) end
        text(f,G:Text("STRATEGY_OPTIONS"),24,-24,390,"GameFontNormalLarge")
        self.optionFields={}
        for i,entry in ipairs({{"undercut","OPT_UNDERCUT",1},{"discountBP","OPT_DISCOUNT",100},{"premiumBP","OPT_PREMIUM",100},{"marginBP","OPT_MARGIN",100},{"halfLife","OPT_HALF_LIFE",1},{"staleSeconds","OPT_STALE",3600}}) do
            text(f,G:Text(entry[2]),24,-64-(i-1)*34,270)
            local field=input(f,"GoblinomicsPriceOption"..i,310,-58-(i-1)*34,96)
            self.optionFields[i]={field=field,key=entry[1],divisor=entry[3]}
        end
        local function save(global)
            local candidate=G.Schema:CopyShallow(U.options)
            candidate.lastSource=U.optionLastSource
            for _,entry in ipairs(U.optionFields) do
                local value=tonumber(entry.field:GetText())
                if not G:IsFinite(value) or value<0 then U.optionNotice:SetText(G:Text("INVALID_OPTION")); return end
                candidate[entry.key]=math.floor(value*entry.divisor+0.5)
            end
            local checked,reason=G.Pricing:Options(candidate)
            if not checked then U.optionNotice:SetText(reason); return end
            U.options=checked; U:SaveOptions(global); f:Hide()
        end
        self.lastSourceButton=button(f,"",24,-267,390,function()
            U.optionLastSource=U.optionLastSource=="manual" and "listed" or "manual"
            U.lastSourceButton:SetText("Last Price source: "..U.optionLastSource)
        end)
        self.optionNotice=text(f,"",24,-300,390)
        button(f,G:Text("SAVE_ITEM_OPTIONS"),24,-338,120,function() save(false) end)
        button(f,G:Text("SAVE_DEFAULTS"),152,-338,140,function() save(true) end)
        button(f,G:Text("CLOSE"),300,-338,116,function() f:Hide() end)
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsStrategyOptions") end
        G.Theme:Register(f,"window")
    end
    for _,entry in ipairs(self.optionFields) do entry.field:SetText(tostring(self.options[entry.key]/entry.divisor)) end
    self.optionLastSource=self.options.lastSource
    self.lastSourceButton:SetText("Last Price source: "..self.optionLastSource)
    self.optionNotice:SetText(""); self.optionsFrame:Show()
end
function U:AttachAuctionButton()
    G.AHUI:Attach(); self.auctionButton=G.AHUI.logoButton
    if G.AHUI.frame then G.AHUI.frame:Show() end
end
function U:Show(view)
    if not G.BetaAccess:Require() then return end
    if not G.initialized then G:Print(G:Text("NOT_READY")); return end
    if not self.ready then
        if self.unavailable then G:Print(G:Text("UI_UNAVAILABLE")); return end
        local ok,reason=pcall(self.Create,self)
        if not ok then self.unavailable=true; if self.frame then self.frame:Hide() end; G:ReportError("market window",reason); return end
    end
    self.view=view or self.view
    if self.toolsMenu then self.toolsMenu:Hide() end
    if G.UI.frame then G.UI:Hide() end
    self:ApplyScale(); self.frame:Show()
    G.Theme:Apply()
    if G.Scan.opened then local ok,why=G.AHUI:Takeover(); if not ok then G:ReportError("AH presentation",why) end end
    if G.Market.dirty and (self.view=="buy" or self.view=="market" or self.view=="history" or self.view=="pricing") then G.Market:Begin() end
    self:Refresh(true)
end
