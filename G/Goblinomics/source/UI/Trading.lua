-- Live AH workspace. Fixed-size native buttons; additional space goes to rows and item names.
local G=Goblinomics
local U={rows={},serial=0,localPage=1,sort="unit",descending=false,expression="",shoppingIndex=1}
G.TradeUI=U
local function label(parent,text,x,y,w,style)
    local f=parent:CreateFontString(nil,"ARTWORK",style or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(w); f:SetJustifyH("LEFT"); f:SetText(text); return f
end
local function button(parent,key,x,y,w,callback)
    U.serial=U.serial+1
    local b=CreateFrame("Button","GoblinomicsTradeButton"..U.serial,parent,"UIPanelButtonTemplate2")
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetWidth(w); b:SetHeight(24); b:SetText(G:Text(key)); b:SetScript("OnClick",callback)
    G.Theme:Register(b,"button"); return b
end
local function edit(parent,name,x,y,w,max)
    local f=CreateFrame("EditBox","GoblinomicsTrade"..name,parent,"InputBoxTemplate")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(w); f:SetHeight(24); f:SetAutoFocus(false); f:SetMaxLetters(max)
    f:SetText(""); f:SetScript("OnEscapePressed",function() f:ClearFocus() end); G.Theme:Register(f,"edit"); return f
end
local function place(f,parent,x,y,w,h)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(w); if h then f:SetHeight(h) end
end
function U:Message(value) self.notice=value; self:Refresh() end
function U:Run()
    self:ClearAuctionSelection(); self.notice=nil; self.localPage=1; self.scrollOffset=0
    if self.mode~="buy" then
        local ok,reason=G.Trading:Query(self.buffer or "owner",{},0,true)
        if not ok then self:Message(reason) end
        return
    end
    self.hasLiveSearch=true
    local name=self.name:GetText() or ""
    if self.shopping then
        local plan,reason=G.Scan:Plan("shopping",self.shoppingInput:GetText() or "")
        if not plan then self:Message(reason); return end
        self.shoppingIndex=math.mod(self.shoppingIndex-1,table.getn(plan))+1; name=plan[self.shoppingIndex].name
        self.name:SetText(name)
    end
    local tree,why=G.Search:Compile(self.filterInput:GetText() or "")
    if not tree then self:Message(why); return end
    self.expression=self.filterInput:GetText() or ""; self.tree=tree
    local query={name=name,class=self.category and self.category.id,subclass=self.subcategory and self.subcategory.id,usable=self.usableCheck:GetChecked() and true or false,
        minLevel=tonumber(self.minLevel:GetText()),maxLevel=tonumber(self.maxLevel:GetText()),quality=tonumber(self.quality:GetText())}
    for _,field in ipairs({self.minLevel,self.maxLevel,self.quality}) do
        if field:GetText()~="" and not tonumber(field:GetText()) then self:Message(G:Text("LIVE_BAD_NUMBER")); return end
        field:ClearFocus()
    end
    self.name:ClearFocus(); self.filterInput:ClearFocus(); self.filters:Hide(); self.saved:Hide(); self.shoppingPanel:Hide(); self.categoryMenu:Hide(); self.viewMenu:Hide(); self.rarityMenu:Hide()
    local ok,reason=G.Trading:Query(self.mode=="buy" and "list" or (self.buffer or "owner"),query,0,true)
    if not ok then self:Message(reason) end
end
function U:Page(delta)
    local T=G.Trading
    if not T.counts or not T.kind or T.kind=="owner" then return end
    local page=math.max(0,math.min(math.max(0,math.ceil(T.counts.total/50)-1),(T.page or 0)+delta))
    local ok,reason=T:Query(T.kind,T.query,page,true); if not ok then self:Message(reason) end
end
function U:Overlay(panel)
    for _,f in ipairs({self.filters,self.saved,self.shoppingPanel,self.categoryMenu,self.viewMenu,self.rarityMenu}) do if f~=panel then f:Hide() end end
    if panel:IsShown() then panel:Hide() else panel:Show() end
end
function U:Prepare(operation)
    self.notice=nil
    self.viewMenu:Hide()
    self.rarityMenu:Hide()
    if self.contextMenu then self.contextMenu:Hide() end
    local token,reason
    if operation=="cancel" then token,reason=G.Trading:PrepareCancellations(self:SelectedAuctions())
    else token,reason=G.Trading:Prepare(self.selected,operation) end
    if not token then self:Message(reason) end
end
function U:PaymentResults(previous)
    if not self.frame or not self.frame:IsShown() or self.mode~="buy" or previous.operation~="buy" then return end
    self.notice=nil; self:Refresh()
    -- Highlight a fresh, filtered matching stack only. Buying it still requires
    -- a new explicit preview/confirmation with current seller and total price.
    for index,row in ipairs(self.orderedAuctions or {}) do
        if not row.group and row.itemKey==previous.itemKey and row.quantity==previous.quantity and not row.incomplete
            and row.owner~=(G.Storage.identity and G.Storage.identity.name) and row.buyout and row.buyout>0 and row.highBidder~=true and row.highBidder~=1 then
            local offset=self.scrollOffset or 0
            if index<=offset then self.scrollOffset=index-1
            elseif index>offset+self.rowCount then self.scrollOffset=index-self.rowCount end
            self.selected=row; self:Refresh(); return true
        end
    end
end
function U:CategoryLabel()
    local name=self.category and self.category.name or G:Text("LIVE_ALL_CATEGORIES")
    if self.subcategory then name=name.." / "..self.subcategory.name end
    self.categoryPath=name; self.categoryButton:SetText(G:Text("LIVE_CATEGORIES"))
    if self.sidebar then self:RefreshSidebar() end
end
function U:CategoryMenu()
    if self.categoryMenu:IsShown() then self.categoryMenu:Hide(); return end
    self.menuClasses=G.AHUI:Categories(); self.menuSubs=self.category and G.AHUI:Subcategories(self.category.id) or {}
    self.classPage=1; self.subPage=1
    self:UpdateCategoryMenu(); self:Overlay(self.categoryMenu)
end
function U:UpdateCategoryMenu()
    local classes,subs=self.menuClasses or {},self.menuSubs or {}
    self.classPage=math.min(self.classPage or 1,math.max(1,math.ceil(table.getn(classes)/12)))
    self.subPage=math.min(self.subPage or 1,math.max(1,math.ceil(table.getn(subs)/12)))
    for i=1,12 do
        local b=self.classChoices[i]; local c=classes[(self.classPage-1)*12+i]; b.choice=c
        if c then b:SetText(c.name); b:Show(); if self.category and c.id==self.category.id then b:Disable() else b:Enable() end else b:Hide() end
        b=self.subChoices[i]; c=subs[(self.subPage-1)*12+i]; b.choice=c
        if c then b:SetText(c.name); b:Show(); if self.subcategory and c.id==self.subcategory.id then b:Disable() else b:Enable() end else b:Hide() end
    end
    if table.getn(classes)==0 then self.categoryUnavailable:Show() else self.categoryUnavailable:Hide() end
    if self.category and table.getn(subs)==0 then self.subUnavailable:Show() else self.subUnavailable:Hide() end
    if self.classPage>1 then self.classPrevious:Enable() else self.classPrevious:Disable() end
    if self.classPage*12<table.getn(classes) then self.classNext:Enable() else self.classNext:Disable() end
    if self.subPage>1 then self.subPrevious:Enable() else self.subPrevious:Disable() end
    if self.subPage*12<table.getn(subs) then self.subNext:Enable() else self.subNext:Disable() end
    if self.category then self.allSubcategories:Enable() else self.allSubcategories:Disable() end
    local paged=table.getn(classes)>12 or table.getn(subs)>12
    local body=70+math.max(2,math.min(12,math.max(table.getn(classes),table.getn(subs))))*24
    for _,b in ipairs({self.classPrevious,self.classNext}) do if table.getn(classes)>12 then b:Show() else b:Hide() end end
    for _,b in ipairs({self.subPrevious,self.subNext}) do if table.getn(subs)>12 then b:Show() else b:Hide() end end
    place(self.classPrevious,self.categoryMenu,14,-body-8,108,24); place(self.classNext,self.categoryMenu,130,-body-8,112,24)
    place(self.subPrevious,self.categoryMenu,270,-body-8,112,24); place(self.subNext,self.categoryMenu,390,-body-8,122,24)
    local closeY=body+(paged and 40 or 8)
    place(self.categoryClose,self.categoryMenu,14,-closeY,104,24)
    place(self.categoryHint,self.categoryMenu,134,-closeY-6,378)
    self.categoryMenu:SetHeight(closeY+36)
    self:CategoryLabel(); G.Theme:RefreshButtons()
end
function U:CreateCategoryMenu()
    local p=CreateFrame("Frame","GoblinomicsCategoryMenu",self.frame); self.categoryMenu=p
    p:SetPoint("TOPLEFT",self.frame,"TOPLEFT",200,-36); p:SetWidth(526); p:SetHeight(436)
    p:SetFrameStrata("FULLSCREEN_DIALOG"); p:EnableMouse(true); G.Theme:Register(p,"window")
    label(p,G:Text("LIVE_CATEGORY_TITLE"),14,-16,228,"GameFontNormal")
    label(p,G:Text("LIVE_SUBCATEGORY_TITLE"),270,-16,242,"GameFontNormal")
    button(p,"LIVE_ALL_CATEGORIES",14,-40,228,function()
        U.category=nil; U.subcategory=nil; U:CategoryLabel(); p:Hide(); U:Run()
    end)
    self.allSubcategories=button(p,"LIVE_ALL_SUBCATEGORIES",270,-40,242,function()
        U.subcategory=nil; U:CategoryLabel(); p:Hide(); U:Run()
    end)
    self.classChoices={}; self.subChoices={}
    for i=1,12 do
        local index=i
        self.classChoices[i]=button(p,"",14,-70-(i-1)*24,228,function()
            local c=U.classChoices[index].choice; if not c then return end
            U.category=c; U.subcategory=nil; U.menuSubs=G.AHUI:Subcategories(c.id); U.subPage=1; U:UpdateCategoryMenu(); U:Run(); p:Show()
        end)
        self.subChoices[i]=button(p,"",270,-70-(i-1)*24,242,function()
            local c=U.subChoices[index].choice; if not c then return end
            U.subcategory=c; U:CategoryLabel(); p:Hide(); U:Run()
        end)
    end
    self.categoryUnavailable=label(p,G:Text("LIVE_CATEGORIES_UNAVAILABLE"),14,-78,228)
    self.subUnavailable=label(p,G:Text("LIVE_SUBCATEGORIES_UNAVAILABLE"),270,-78,242)
    self.classPrevious=button(p,"PREVIOUS",14,-366,108,function() U.classPage=math.max(1,U.classPage-1); U:UpdateCategoryMenu() end)
    self.classNext=button(p,"NEXT",130,-366,112,function() U.classPage=U.classPage+1; U:UpdateCategoryMenu() end)
    self.subPrevious=button(p,"PREVIOUS",270,-366,112,function() U.subPage=math.max(1,U.subPage-1); U:UpdateCategoryMenu() end)
    self.subNext=button(p,"NEXT",390,-366,122,function() U.subPage=U.subPage+1; U:UpdateCategoryMenu() end)
    self.categoryClose=button(p,"CLOSE",14,-400,104,function() p:Hide() end)
    self.categoryHint=label(p,G:Text("LIVE_CATEGORY_SEARCH_HINT"),134,-406,378)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsCategoryMenu") end
    p:Hide()
end
function U:Create(parent)
    local f=CreateFrame("Frame","GoblinomicsLiveWorkspace",parent); self.frame=f
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",24,-154); f:SetWidth(1012); f:SetHeight(500)
    self.name=edit(f,"Name",6,-4,240,128)
    self.nameLabel=label(f,G:Text("LIVE_NAME_HINT"),6,12,240)
    self.name:SetScript("OnEnterPressed",function() U:Run() end)
    self.search=button(f,"LIVE_SEARCH",252,-4,88,function() U:Run() end)
    self.categoryButton=button(f,"LIVE_ALL_CATEGORIES",348,-4,136,function() U:CategoryMenu() end)
    self.filterButton=button(f,"LIVE_FILTERS",492,-4,96,function() U:Overlay(U.filters) end)
    self.savedButton=button(f,"LIVE_SAVED",596,-4,96,function() U:Overlay(U.saved) end)
    self.shoppingButton=button(f,"LIVE_SHOPPING",700,-4,112,function() U:Overlay(U.shoppingPanel) end)
    self.stop=button(f,"SCAN_CANCEL",820,-4,88,function() if G.Trading.cancelQueue then G.Trading:StopCancellations() else G.Trading:Stop("Query stopped; refresh before acting") end end)
    self.owner=button(f,"LIVE_OWNED",0,-4,136,function() U.buffer="owner"; U:Run() end)
    self.bidder=button(f,"LIVE_BIDS",144,-4,136,function() U.buffer="bidder"; U:Run() end)
    self.refresh=button(f,"REFRESH",288,-4,104,function() U:Run() end)
    self.deals=button(f,"LIVE_DEALS",144,-34,136,function() U.dealsOnly=not U.dealsOnly; U:Refresh() end)
    self.group=button(f,"LIVE_GROUP",0,-34,136,function() U.grouped=not U.grouped; U.expanded=nil; U:Refresh() end)
    self.headers={}
    for _,key in ipairs({"name","quantity","level","time","owner","bid","total","unit"}) do
        local field=key
        local b=button(f,"LIVE_COL_"..string.upper(key),0,-62,100,function()
            if U.sort==field then U.descending=not U.descending else U.sort=field; U.descending=false end; U.scrollOffset=0; U:Refresh()
        end)
        b.goblinomicsSkin.kind="column"; self.headers[key]=b
    end
    for i=1,40 do
        local n=i; local row={}
        row.frame=CreateFrame("Button","GoblinomicsLiveRow"..i,f)
        row.frame:SetHeight(25); row.frame:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        if row.frame.SetBackdrop then row.frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}) end
        if row.frame.SetBackdropColor then local c=math.mod(i,2)==0 and .10 or .06; row.frame:SetBackdropColor(c,c,c,.8) end
        row.frame:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row.frame:SetScript("OnClick",function(first,second)
            U:ClickAuction(U.rows[n].entry,second or G.globals.arg1,row.frame)
        end)
        row.frame:SetScript("OnEnter",function()
            local r=U.rows[n].entry
            if r and not r.group then U:RowTooltip(r,row.frame) end
        end)
        row.frame:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        for _,key in ipairs({"name","quantity","level","time","owner","bid","total","unit"}) do row[key]=label(row.frame,"",0,-7,100) end
        self.rows[i]=row
    end
    self.previous=button(f,"PREVIOUS",0,-460,88,function() U:Page(-1) end)
    self.next=button(f,"NEXT",100,-460,88,function() U:Page(1) end)
    self.localNext=button(f,"LIVE_MORE_ROWS",200,-460,104,function() U.localPage=U.localPage+1; U:Refresh() end)
    self.pageLabel=label(f,"",316,-466,300)
    self.itemTitle=label(f,G:Text("LIVE_SELECT"),680,-62,320,"GameFontNormalLarge")
    self.details=label(f,"",680,-98,320)
    self.buy=button(f,"LIVE_BUY",680,-280,104,function() U:Prepare("buy") end)
    self.bid=button(f,"LIVE_BID",792,-280,104,function() U:Prepare("bid") end)
    self.cancel=button(f,"LIVE_CANCEL_AUCTION",680,-280,164,function() U:Prepare("cancel") end)
    self.review=button(f,"LIVE_REVIEW",680,-320,220,function()
        local record,id=G.Trading:Unresolved("purchase")
        if not record then record,id=G.Trading:Unresolved() end
        if type(record)~="table" then U:Message(G:Text("LIVE_NO_REVIEW")); return end
        if U.reviewID~=id then U.reviewID=id; U:Message(G:Text("LIVE_REVIEW_WARNING")); return end
        local ok,why=G.Trading:ReviewUnknown(id); U.reviewID=nil; if not ok then U:Message(why) end
    end)
    self.status=label(f,"",0,-498,980)
    self.filters=CreateFrame("Frame","GoblinomicsLiveFilters",f); local p=self.filters
    p:SetPoint("TOPLEFT",f,"TOPLEFT",0,-36); p:SetWidth(920); p:SetHeight(192); p:SetFrameStrata("FULLSCREEN_DIALOG"); p:EnableMouse(true); G.Theme:Register(p,"window")
    label(p,G:Text("LIVE_FILTER_GUIDE"),16,-16,880)
    self.filterInput=edit(p,"Filter",22,-55,860,1024)
    label(p,G:Text("LIVE_FILTER_FIELDS"),16,-91,880)
    self.minLevel=edit(p,"MinLevel",196,-133,48,4); self.maxLevel=edit(p,"MaxLevel",256,-133,48,4)
    self.quality=edit(p,"Quality",550,-133,48,3)
    button(p,"LIVE_APPLY",16,-154,104,function() U:Run() end)
    button(p,"LIVE_RESET",128,-154,104,function()
        for _,field in ipairs({U.name,U.filterInput,U.minLevel,U.maxLevel,U.quality}) do field:SetText("") end
        U.expression=""; U.tree=nil; U.category=nil; U.subcategory=nil; U:CategoryLabel(); U.shopping=false; U.dealsOnly=false; U:Refresh()
        U.usableCheck:SetChecked(false)
    end)
    button(p,"CLOSE",240,-154,88,function() U.filters:Hide() end); p:Hide()
    self.saved=CreateFrame("Frame","GoblinomicsLiveSaved",f); p=self.saved
    p:SetPoint("TOPLEFT",f,"TOPLEFT",0,-36); p:SetWidth(650); p:SetHeight(158); p:SetFrameStrata("FULLSCREEN_DIALOG"); p:EnableMouse(true); G.Theme:Register(p,"window")
    label(p,G:Text("LIVE_SAVED_HELP"),16,-16,620); self.savedName=edit(p,"SavedName",22,-45,330,64)
    button(p,"LIVE_SAVE_SEARCH",16,-85,144,function()
        local query=U.shopping and U.shoppingInput:GetText() or U.name:GetText()
        local spec={class=U.category and U.category.id,subclass=U.subcategory and U.subcategory.id,usable=U.usableCheck:GetChecked() and true or false,minLevel=tonumber(U.minLevel:GetText()),maxLevel=tonumber(U.maxLevel:GetText()),quality=tonumber(U.quality:GetText())}
        local ok,reason=G.Search:Save(U.savedName:GetText(),query or "",U.filterInput:GetText() or "",U.shopping,spec)
        U:Message(ok and G:Text("LIVE_SAVED_OK") or reason)
    end)
    button(p,"LIVE_LOAD_NEXT",168,-85,144,function()
        local saved=G.Search:Saved(); if table.getn(saved)==0 then U:Message(G:Text("LIVE_NO_SAVED")); return end
        U.savedIndex=math.mod(U.savedIndex or 0,table.getn(saved))+1
        local s=saved[U.savedIndex]; U.savedName:SetText(s.name); U.filterInput:SetText(s.value.expression); U.expression=s.value.expression; U.tree=G.Search:Compile(U.expression)
        U.shopping=s.value.shopping; U.shoppingIndex=1
        if U.shopping then U.shoppingInput:SetText(s.value.query); U.name:SetText("") else U.name:SetText(s.value.query) end
        local spec=type(s.value.server)=="table" and s.value.server or {}
        U.usableCheck:SetChecked(spec.usable==true)
        U.minLevel:SetText(tostring(spec.minLevel or "")); U.maxLevel:SetText(tostring(spec.maxLevel or "")); U.quality:SetText(tostring(spec.quality or ""))
        U.category=nil; U.subcategory=nil
        if G.Auction:Integer(spec.class,16) and spec.class>0 then
            U.category={id=spec.class,name=G:Text("LIVE_CATEGORY_TITLE").." "..spec.class}
            for _,c in ipairs(G.AHUI:Categories()) do if c.id==spec.class then U.category=c end end
            if G.Auction:Integer(spec.subclass,32) and spec.subclass>0 then
                U.subcategory={id=spec.subclass,name=G:Text("LIVE_SUBCATEGORY_TITLE").." "..spec.subclass}
                for _,c in ipairs(G.AHUI:Subcategories(spec.class)) do if c.id==spec.subclass then U.subcategory=c end end
            end
        end
        U:CategoryLabel()
        U:Message(G:Text("LIVE_LOADED")..s.name)
    end)
    button(p,"CLOSE",320,-85,88,function() U.saved:Hide() end); p:Hide()
    self.shoppingPanel=CreateFrame("Frame","GoblinomicsLiveShopping",f); p=self.shoppingPanel
    p:SetPoint("TOPLEFT",f,"TOPLEFT",0,-36); p:SetWidth(800); p:SetHeight(160); p:SetFrameStrata("FULLSCREEN_DIALOG"); p:EnableMouse(true); G.Theme:Register(p,"window")
    label(p,G:Text("LIVE_SHOPPING_HELP"),16,-16,760); self.shoppingInput=edit(p,"Shopping",22,-45,750,4096)
    button(p,"LIVE_USE_LIST",16,-88,144,function() U.shopping=true; U.shoppingIndex=1; U:Run() end)
    button(p,"LIVE_NEXT_ITEM",168,-88,144,function() U.shopping=true; U.shoppingIndex=U.shoppingIndex+1; U:Run() end)
    button(p,"LIVE_SINGLE_SEARCH",320,-88,144,function() U.shopping=false; U.shoppingPanel:Hide(); U:Refresh() end)
    button(p,"CLOSE",472,-88,88,function() U.shoppingPanel:Hide() end); p:Hide()
    self.confirm=CreateFrame("Frame","GoblinomicsAuctionConfirmation",parent); p=self.confirm
    p:SetWidth(500); p:SetHeight(300); p:SetPoint("CENTER",parent,"CENTER",0,0); p:SetFrameStrata("FULLSCREEN_DIALOG"); p:EnableMouse(true); G.Theme:Register(p,"window")
    self.confirmTitle=label(p,G:Text("LIVE_CONFIRM_TITLE"),24,-24,452,"GameFontNormalLarge")
    self.confirmText=label(p,"",24,-62,452)
    self.submit=button(p,"LIVE_CONFIRM_ONCE",24,-245,190,function()
        local token=G.Trading.confirmation; U.confirm:Hide()
        local ok,reason=G.Trading:Confirm(token); if not ok then U:Message(reason) end
    end)
    self.keep=button(p,"LIVE_KEEP_UNCHANGED",230,-245,220,function() G.Trading:CancelConfirmation(); U.confirm:Hide() end)
    p:Hide(); self:CreateCategoryMenu(); self:CreateAuctionLayout(); self:CreateAuctionContext(); f:Hide()
end
function U:Show(parent,mode)
    if not self.frame then self:Create(parent) end
    local opened=self.mode~=mode or not self.frame:IsShown() or self.liveVisit~=G.Trading.visit
    self.liveVisit=G.Trading.visit
    if mode=="buy" and self.mode=="auctions" then self:CancelOwnerWait() end
    if self.mode~=mode then self:ClearAuctionSelection(); self.selected=nil; self.notice=nil; self.mode=mode; self.categoryMenu:Hide(); self.viewMenu:Hide(); self.rarityMenu:Hide() end
    self:Reflow(parent:GetWidth(),parent:GetHeight()); self.frame:Show(); self:Refresh()
    if opened and mode=="auctions" and G.Scan.opened then self.buffer="owner"; self:Run() end
    if opened and mode=="buy" and G.Scan.opened and self.hasLiveSearch then self:Run() end
    if mode=="buy" then G.Trading:WatchLiveList() end
end
function U:CancelOwnerWait()
    local T=G.Trading
    if T.nextQuery and (T.nextQuery.kind=="owner" or T.nextQuery.kind=="bidder") then T.nextQuery=nil end
    if T.pending and (T.pending.kind=="bidder" or (T.pending.kind=="owner" and not T.pending.sent)) then T:Stop("Account auction list read canceled on navigation") end
end
function U:OwnedChanged(kind)
    kind=kind or "owner"
    if self.mode~="auctions" or not self.frame or not self.frame:IsShown() or not G.Scan.opened or (self.buffer or "owner")~=kind then return end
    if G.Trading.cancelQueue or G.Trading.action or G.Trading.confirmation then return end
    local ok,reason=G.Trading:Query(kind,{},kind=="bidder" and (G.Trading.page or 0) or 0,true)
    if not ok then self:Message(reason) else self.notice=nil end
end
function U:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    self:RefreshQuickFilters()
    local T=G.Trading; local buy=self.mode=="buy"
    for _,b in ipairs({self.name,self.nameLabel,self.search,self.categoryButton,self.filterButton,self.savedButton,self.shoppingButton}) do if buy then b:Show() else b:Hide() end end
    if buy and G.Storage:GetSetting("categoriesCollapsed")==true then self.categoryButton:Hide() end
    for _,b in ipairs({self.owner,self.bidder,self.refresh}) do if buy then b:Hide() else b:Show() end end
    self.deals:SetText(G:Text("LIVE_DEALS")..(self.dealsOnly and " *" or ""))
    if buy then self.deals:Show() else self.deals:Hide() end
    self.group:SetText(G:Text("LIVE_GROUP")..(self.grouped and " *" or ""))
    self.stop:SetText(G:Text(T.cancelQueue and "CANCEL_STOP" or "SCAN_CANCEL")); if T.pending or T.cancelQueue then self.stop:Enable() else self.stop:Disable() end
    local expected=buy and "list" or (self.buffer or "owner")
    local sourceRows,excluded=T.rows,nil
    if buy then sourceRows,excluded=T:LiveDisplay() end
    local list={}; local unknown=0; local tree=self.tree or {op="all"}; local contexts={}
    if T.kind==expected then
        for _,r in ipairs(sourceRows) do
            local key=tostring(r.itemKey).."/"..tostring(r.quantity)
            local context=contexts[key] or G.Search:Context(r,G.Search:NeedsMetadata(tree)); contexts[key]=context
            local match=G.Search:Evaluate(buy and tree or {op="all"},G.Search:Values(r,context))
            if buy and self.dealsOnly then
                local deal=G.Search:Deal(r,context)
                if deal.vendorProfit==nil then match=nil elseif deal.vendorProfit<=0 then match=false end
            end
            if r.ordinal~=excluded then
                if match==true then table.insert(list,r) elseif match==nil then unknown=unknown+1 end
            end
        end
    end
    self.displayCount=table.getn(list); self.filterUnknown=unknown; self.displayExpected=expected
    table.sort(list,function(a,b)
        local key=U.sort; local av,bv
        if key=="total" then av=a.buyout; bv=b.buyout
        elseif key=="unit" then av=a.quantity and a.buyout and a.buyout>0 and a.buyout/a.quantity; bv=b.quantity and b.buyout and b.buyout>0 and b.buyout/b.quantity
        else av=a[key]; bv=b[key] end
        if key=="time" then av=a.timeBucket; bv=b.timeBucket end
        if av==false then av=nil end; if bv==false then bv=nil end
        if av==nil or bv==nil then if av==nil and bv==nil then return a.ordinal<b.ordinal end; return bv==nil end
        if av==bv then return a.ordinal<b.ordinal end
        if U.descending then return av>bv else return av<bv end
    end)
    if self.grouped then
        local groups,ordered={},{}
        for _,r in ipairs(list) do
            local key=tostring(r.itemKey).."/stack:"..tostring(r.quantity)
            if not groups[key] then groups[key]={group=true,key=key,name=r.name,quantity=r.quantity,quality=r.quality,rawLink=r.rawLink,texture=r.texture,children={}}; table.insert(ordered,groups[key]) end
            table.insert(groups[key].children,r)
        end
        list={}
        for _,group in ipairs(ordered) do
            table.insert(list,group)
            if self.expanded==group.key then for _,r in ipairs(group.children) do table.insert(list,r) end end
        end
    end
    self:ValidateAuctionSelection()
    self.orderedAuctions=list
    if self.displayRows~=sourceRows then self.scrollOffset=0; self.displayRows=sourceRows end
    self.scrollMax=math.max(0,table.getn(list)-self.rowCount)
    self.scrollOffset=math.min(self.scrollOffset or 0,self.scrollMax)
    self.scrollSync=true; self.scrollbar:SetMinMaxValues(0,self.scrollMax); self.scrollbar:SetValue(self.scrollOffset); self.scrollSync=nil
    if self.scrollMax>0 then self.scrollbar:Show() else self.scrollbar:Hide() end
    self.localNext:Hide()
    for i,line in ipairs(self.rows) do
        local r=i<=self.rowCount and list[self.scrollOffset+i]; line.entry=r
        if r then
            line.name:SetText((r.group and ("["..table.getn(r.children).."] ") or "")..self:QualityName(r))
            self:ColorRow(line,r)
            self:RowState(line,r,i)
            line.quantity:SetText(tostring(r.quantity or "?")); line.total:SetText(r.buyout==0 and G:Text("LIVE_BID_ONLY") or G.MarketUI:Money(r.buyout,true))
            line.unit:SetText(G.MarketUI:Money(r.buyout and r.buyout>0 and r.quantity and r.buyout/r.quantity,true)); line.owner:SetText(r.owner or "?")
            line.level:SetText(r.level and tostring(r.level) or "?"); line.time:SetText(r.timeBucket and G.L["LIVE_TIME_"..r.timeBucket] or "?")
            line.bid:SetText(r.bid==0 and G:Text("LIVE_NO_BIDS") or G.MarketUI:Money(r.bid,true))
            line.icon:SetTexture(r.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
            line.frame:Show()
        else line.frame:Hide() end
    end
    if T.pending then self.pageLabel:SetText(G:Text(T.nextQuery and "LIVE_WAIT_PREVIOUS_SHORT" or T.pending.phase=="acquire" and "LIVE_WAIT_READY_SHORT" or T.pending.phase=="throttle" and "LIVE_WAIT_PERMISSION_SHORT" or "LIVE_LOADING"))
    elseif not T.counts or T.kind~=expected then self.pageLabel:SetText(G:Text(buy and "LIVE_NO_SEARCH" or "LIVE_OWNER_UNAVAILABLE"))
    elseif T.captureSource=="client-owner-buffer" then self.pageLabel:SetText(string.format(G:Text(T.counts.batch~=T.counts.total and "LIVE_OWNER_PARTIAL_COUNT" or "LIVE_OWNER_COUNT"),T.counts.batch,T.counts.total))
    else self.pageLabel:SetText(G:Text("LIVE_PAGE").." "..((T.page or 0)+1).." / "..(T.counts and math.max(1,math.ceil(T.counts.total/50)) or "?").."  | "..table.getn(list).." results") end
    local r=self.selected
    if r and (sourceRows[r.ordinal]~=r or r.ordinal==excluded or T.kind~=expected) then r=nil; self.selected=nil end
    self.itemTitle:SetText(r and self:QualityName(r) or G:Text("LIVE_SELECT"))
    self.selectionSummary:SetText(r and ("Stack: "..tostring(r.quantity or "?").." | Seller: "..tostring(r.owner or "?").." | Buyout: "..G.MarketUI:Money(r.buyout and r.buyout>0 and r.buyout,true)) or G:Text("LIVE_SELECT_HINT"))
    if r and self:UseState(r)=="unusable" then self.selectionSummary:SetText(self.selectionSummary:GetText().."\n|cffff6060"..G:Text("LIVE_CANNOT_USE").."|r") end
    if r then self.detailsButton:Enable() else self.detailsButton:Disable(); self.detailPanel:Hide() end
    if r then
        local context=G.Search:Context(r); local deal=G.Search:Deal(r,context); local vp=deal.vendorProfit
        local bid=r.bid and r.bid>0 and r.increment and r.bid+r.increment or r.minBid
        self.details:SetText(G:Text("LIVE_DETAIL_STACK")..tostring(r.quantity or "?").."\n"..G:Text("LIVE_DETAIL_SELLER")..tostring(r.owner or "?")
            .."\n"..G:Text("LIVE_DETAIL_BID")..G.MarketUI:Money(bid).."\n"..G:Text("LIVE_DETAIL_BUYOUT")..G.MarketUI:Money(r.buyout and r.buyout>0 and r.buyout)
            .."\n"..G:Text("LIVE_CURRENT_BID")..G.MarketUI:Money(r.bid)
            .."\n"..G:Text("LIVE_DETAIL_TIME")..tostring(r.timeBucket or "?").." | "..G:Text("LIVE_DETAIL_LEVEL")..tostring(r.level or "?")
            .."\n\n"..G:Text("LIVE_VENDOR_SPREAD")..(vp and ((vp<0 and "-" or "")..G.MarketUI:Money(math.abs(vp))) or G:Text("UNKNOWN_VALUE"))
            .."\n"..G:Text("DEAL_RESALE")..": "..G.FinanceUI:Money(deal.resaleProfit)..(deal.assumedFees and " * "..G:Text("DEAL_FEES") or "").."\n"..G:Text("DEAL_DE")..": "..G.FinanceUI:Money(deal.deProfit)..(deal.speculative and " ~" or "").."\n\n"..G:Text("LIVE_NO_SALE_PROMISE"))
    else self.details:SetText(G:Text("LIVE_HELP")) end
    local marked=self:SelectedAuctions(); local markCount=table.getn(marked)
    if expected=="owner" then
        self.selectionSummary:SetText(string.format(G:Text("CANCEL_SELECTION"),markCount))
        if markCount>1 then self.itemTitle:SetText(string.format(G:Text("CANCEL_SELECTED_TITLE"),markCount)) end
    end
    self.buy:Hide(); self.bid:Hide(); self.cancel:Hide()
    self.buy:Disable(); self.bid:Disable()
    if expected~="owner" then self.buy:Show(); self.bid:Show() end
    local purchaseRecord,purchaseID=T:Unresolved("purchase")
    local record,id=purchaseRecord,purchaseID
    if not record then record,id=T:Unresolved() end
    local buyBlockReason
    local cancelBlockReason
    if expected=="owner" and markCount>0 then
        self.cancel:Show(); self.cancel:SetText(G:Text(markCount>1 and "CANCEL_SELECTED" or "LIVE_CANCEL_AUCTION"))
        local why=self:CancellationBlocker(marked)
        if why then self.cancel:Disable(); cancelBlockReason=why else self.cancel:Enable() end
    end
    if expected~="owner" and r then
        local own=G.Storage.identity and r.owner==G.Storage.identity.name
        if T.pending or T.action or T.cancelQueue or T.confirmation then buyBlockReason=G:Text("LIVE_BUY_WAIT")
        elseif purchaseRecord then buyBlockReason=G:Text("LIVE_BUY_REVIEW")
        elseif T.stale then buyBlockReason=G:Text("LIVE_BUY_REFRESH")
        elseif r.incomplete then buyBlockReason=G:Text("LIVE_BUY_INCOMPLETE")
        elseif own then buyBlockReason=G:Text("LIVE_BUY_OWN")
        elseif r.highBidder==true or r.highBidder==1 then buyBlockReason=G:Text("LIVE_BUY_HIGH_BIDDER")
        else self.buy:Enable(); self.bid:Enable(); if not r.buyout or r.buyout==0 then self.buy:Disable(); buyBlockReason=G:Text("LIVE_BUY_BID_ONLY") end end
    end
    if record then self.review:Show() else self.review:Hide(); self.reviewID=nil end
    if purchaseRecord then self.selectionSummary:Hide() else self.selectionSummary:Show() end
    if T.action or T.pending then self.review:Disable() else self.review:Enable() end
    if G.Scan.opened and not G.Auction.lease and not G.Scan:Active() and G.Scan.state~="Paused" then self.fullScanButton:Enable() else self.fullScanButton:Disable() end
    local status=self.notice or T:WaitText()
    if cancelBlockReason and not self.notice and not T.cancelQueue and not T.pending and not T.action and not T.confirmation then status=cancelBlockReason end
    if not self.notice and not T.cancelQueue and not T.pending and not T.lastQueryError and record and type(record)=="table" and (purchaseRecord or expected=="owner") then status=tostring(id)..": "..tostring(record.status)..". "..((record.status=="Ambiguous" and record.outcome) or record.signal or record.outcome or "") end
    if buyBlockReason and not self.notice then status=buyBlockReason.." | "..(status or "") end
    self.status:SetText(string.sub(status or "",1,260)..(unknown>0 and (" | "..unknown..G:Text("LIVE_UNKNOWN_FILTERS")) or ""))
    local token=T.confirmation
    if token then
        self.confirm:SetHeight(token.cancelPlan and 380 or 300)
        place(self.submit,self.confirm,24,token.cancelPlan and -325 or -245,190,24)
        place(self.keep,self.confirm,230,token.cancelPlan and -325 or -245,220,24)
        self.confirmTitle:SetText(G:Text(token.cancelPlan and "CANCEL_REVIEW" or "LIVE_CONFIRM_TITLE"))
        if token.cancelPlan then self.confirmText:SetText(self:CancellationPreview(token))
        else self.confirmText:SetText(string.upper(token.operation)..": "..tostring(token.name).." x"..token.quantity.."\n"..G:Text("LIVE_DETAIL_SELLER")..token.seller
            .."\n"..G:Text("LIVE_TOTAL_APPROVAL")..G.MarketUI:Money(token.amount).."\n\n"..G:Text(token.operation=="cancel" and "LIVE_CANCEL_WARNING" or "LIVE_ACTION_WARNING")) end
        self.confirm:Show()
    else self.confirm:Hide() end
    if G.Status then G.Status:Refresh() end
    if expected=="owner" then self.previous:Disable(); self.next:Disable() else self.previous:Enable(); self.next:Enable() end
    G.Theme:RefreshButtons()
end
function U:Hide()
    G.Trading:CancelLiveRead()
    if G.Trading.cancelQueue then G.Trading:StopCancellations() end
    self:ClearAuctionSelection()
    if G.Trading.pending and G.Trading.pending.afterPayment and not G.Trading.pending.sent then G.Trading:Stop("Automatic purchase refresh canceled on navigation") end
    if self.mode=="auctions" then self:CancelOwnerWait() end
    if self.frame then
        self.frame:Hide(); self.confirm:Hide(); self.categoryMenu:Hide(); self.detailPanel:Hide(); self.viewMenu:Hide(); self.rarityMenu:Hide()
        for _,field in ipairs({self.name,self.filterInput,self.savedName,self.shoppingInput,self.minLevel,self.maxLevel,self.quality}) do field:ClearFocus() end
    end
    if G.Trading.confirmation then G.Trading:CancelConfirmation() end
end
