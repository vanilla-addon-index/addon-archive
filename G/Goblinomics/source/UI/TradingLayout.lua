-- Auctionator-style task layout, independently built with native Vanilla widgets.
local G=Goblinomics
local U=G.TradeUI
local qualities={[0]="9d9d9d",[1]="ffffff",[2]="1eff00",[3]="0070dd",[4]="a335ee",[5]="ff8000",[6]="e6cc80"}
local views={large={icon=32,row=40},medium={icon=24,row=32},small={icon=16,row=24},list={icon=0,row=22}}
local function place(f,p,x,y,w,h)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT",p,"TOPLEFT",x,y); f:SetWidth(w); if h then f:SetHeight(h) end
end
local function label(p,value,x,y,w)
    local f=p:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
    place(f,p,x,y,w); f:SetJustifyH("LEFT"); f:SetText(value); return f
end
local function panel(name,parent)
    local p=CreateFrame("Frame",name,parent); G.Theme:Register(p,"panel"); return p
end
local function background(parent)
    local t=parent:CreateTexture(nil,"BACKGROUND")
    t:SetTexture("Interface\\Buttons\\WHITE8X8"); t:SetVertexColor(.035,.035,.035,1); return t
end
local function wheel(first,second)
    local value=second
    if type(value)~="number" then value=type(first)=="number" and first or G.globals.arg1 end
    return G:IsFinite(value) and value or 0
end
local function slider(name,parent,changed)
    local f=CreateFrame("Slider",name,parent)
    f.scrollStep=1
    if f.SetOrientation then f:SetOrientation("VERTICAL") end
    if f.SetThumbTexture then
        f:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
        local thumb=f.GetThumbTexture and f:GetThumbTexture()
        if thumb then thumb:SetWidth(14); thumb:SetHeight(22) end
    end
    for _,choice in ipairs({{name="Up",anchor="BOTTOM",edge="TOP",offset=2,delta=-1},{name="Down",anchor="TOP",edge="BOTTOM",offset=-2,delta=1}}) do
        local step=choice.delta
        local b=CreateFrame("Button",name..choice.name,f)
        b:SetWidth(16); b:SetHeight(16); b:SetPoint(choice.anchor,f,choice.edge,0,choice.offset)
        b:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-Scroll"..choice.name.."Button-Up")
        b:SetHighlightTexture("Interface\\Buttons\\UI-ScrollBar-Scroll"..choice.name.."Button-Highlight")
        if b.SetPushedTexture then b:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-Scroll"..choice.name.."Button-Down") end
        b:SetScript("OnClick",function() f:SetValue((f:GetValue() or 0)+step) end)
    end
    local ready=false
    f:SetScript("OnValueChanged",function(first,second)
        if not ready then return end
        local value=second
        if type(value)~="number" then value=type(first)=="number" and first or G.globals.arg1 end
        if not G:IsFinite(value) and f.GetValue then value=f:GetValue() end
        if G:IsFinite(value) then changed(math.max(0,math.floor(value+0.5))) end
    end)
    -- A plain Slider has no inherited ScrollFrame-only handlers. Suppress
    -- our own callback too until constructor range/value setup is complete.
    f:SetMinMaxValues(0,0); f:SetValueStep(1); f:SetValue(0)
    ready=true
    return f
end
function U:QualityHex(row)
    if qualities[row.quality] then return qualities[row.quality] end
    if type(row.rawLink)=="string" and G.Compat:TooltipItemString(row.rawLink) then
        local _,_,hex=string.find(string.lower(row.rawLink),"^|cff(%x%x%x%x%x%x)|hitem:")
        for _,known in pairs(qualities) do if hex==known then return hex end end
    end
    return "ffffff"
end
function U:QualityName(row,name)
    return "|cff"..self:QualityHex(row)..(name or row.name or G:Text("UNKNOWN_VALUE")).."|r"
end
function U:ColorRow(line,row)
    local hex=self:QualityHex(row)
    local r,g,b=tonumber(string.sub(hex,1,2),16)/255,tonumber(string.sub(hex,3,4),16)/255,tonumber(string.sub(hex,5,6),16)/255
    if line.name.SetTextColor then line.name:SetTextColor(r,g,b,1) end
    for _,edge in ipairs(line.iconBorders or (line.iconBorder and {line.iconBorder} or {})) do edge:SetVertexColor(r,g,b,1) end
    if line.level and line.level.SetTextColor then
        local restricted=self:UseState(row)=="unusable"
        line.level:SetTextColor(1,restricted and .25 or 1,restricted and .25 or 1,1)
    end
end
function U:RowState(line,row,index)
    local selected=self:IsAuctionSelected(row)
    G.Theme:SelectRow(line.frame,selected)
    if line.frame.SetBackdropColor then
        local shade=math.mod(index,2)==0 and .08 or .045
        if selected then line.frame:SetBackdropColor(.24,.17,.035,1)
        else line.frame:SetBackdropColor(shade,shade,shade,1) end
    end
    for _,edge in ipairs(line.selectionEdges) do if selected then edge:Show() else edge:Hide() end end
    if self:UseState(row)=="unusable" then line.useBadge:Show() else line.useBadge:Hide() end
end
function U:UseState(row)
    if not row or row.group or row.nativePlaceholder or (row.kind~="list" and row.kind~="owner" and row.kind~="bidder") then return "unknown" end
    if row.usable==true or row.usable==1 then return "usable" end
    if row.usable==false or row.usable==0 then return "unusable" end
    -- Vanilla uses nil for a false canUse flag too. Only interpret it after
    -- a populated item/auction tuple; an uncached placeholder remains unknown.
    if row.usable~=nil or row.missingCore or type(row.name)~="string" or row.name=="" or type(row.texture)~="string" or row.texture==""
        or not G.Compat:TooltipItemString(row.rawLink) or not G.Auction:Integer(row.quantity) or row.quantity==0
        or not G.Auction:Integer(row.quality,100) or not G.Auction:Integer(row.level,1000) then return "unknown" end
    for _,field in ipairs({"minBid","increment","buyout","bid"}) do if not G.Auction:Integer(row[field]) then return "unknown" end end
    return "unusable"
end
function U:RowTooltip(row,owner)
    local shown=G.Compat:ItemTooltip(owner,row.itemKey or row.rawLink,row.name)
    if shown and self:UseState(row)=="unusable" then
        pcall(function() GameTooltip:AddLine("|cffff6060"..G:Text("LIVE_CANNOT_USE").."|r"); GameTooltip:Show() end)
    end
end
function U:ViewStyle()
    local key=G.Storage:GetSetting("listView")
    if not views[key] then key="medium" end
    return views[key],key
end
function U:SetView(key)
    if not views[key] then return false end
    local ok=G.Storage:SetSetting("listView",key)
    if self.viewMenu then self.viewMenu:Hide() end
    return ok
end
function U:ToggleCategories()
    G.Storage:SetSetting("categoriesCollapsed",G.Storage:GetSetting("categoriesCollapsed")~=true)
end
function U:PreviewSelection()
    local row=self.selected
    if not row or row.group or not self.previewCheck or not self.previewCheck:GetChecked() then return end
    local link=row.rawLink or row.itemKey
    if type(link)~="string" or not G.Compat:TooltipItemString(link) then return end
    local ok=pcall(G.globals.DressUpItemLink,link)
    if not ok then self:Message(G:Text("LIVE_PREVIEW_ERROR")) end
end
function U:RefreshQuickFilters()
    if not self.rarityButton then return end
    local value=tonumber(self.quality:GetText())
    local text=G:Text("LIVE_ALL_RARITIES")
    if self.quality:GetText()~="" then text=(value and G.L["LIVE_RARITY_"..value]) or G:Text("LIVE_UNKNOWN_RARITY") end
    self.rarityButton:SetText(text)
    self.previewCheck:SetChecked(G.Storage:GetSetting("previewCharacter")==true)
end
function U:CreateQuickFilters()
    local f=self.frame
    self.minLevel:SetParent(f); self.maxLevel:SetParent(f); self.quality:Hide()
    self.levelLabel=label(f,G:Text("LIVE_LEVEL_RANGE"),0,0,120)
    self.levelDash=label(f,"-",0,0,12)
    self.rarityLabel=label(f,G:Text("LIVE_RARITY"),0,0,140)
    self.rarityButton=CreateFrame("Button","GoblinomicsRarityButton",f,"UIPanelButtonTemplate2"); G.Theme:Register(self.rarityButton,"button")
    local menu=panel("GoblinomicsRarityMenu",f); self.rarityMenu=menu
    menu:SetWidth(184); menu:SetHeight(226); menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:EnableMouse(true)
    menu:SetPoint("TOPLEFT",self.rarityButton,"BOTTOMLEFT",0,-4)
    self.rarityChoices={}
    for i=-1,6 do
        local quality=i; local b=CreateFrame("Button","GoblinomicsRarityChoice"..(i+1),menu,"UIPanelButtonTemplate2")
        place(b,menu,10,-10-(i+1)*26,164,24)
        b:SetText(i==-1 and G:Text("LIVE_ALL_RARITIES") or ("|cff"..qualities[i]..G:Text("LIVE_RARITY_"..i).."|r"))
        b:SetScript("OnClick",function() U.quality:SetText(quality==-1 and "" or tostring(quality)); U:RefreshQuickFilters(); menu:Hide() end)
        G.Theme:Register(b,"button"); self.rarityChoices[i]=b
    end
    self.rarityButton:SetScript("OnClick",function() U:Overlay(menu) end)
    self.usableCheck=CreateFrame("CheckButton","GoblinomicsUsableCheck",f,"UICheckButtonTemplate"); G.Theme:Register(self.usableCheck,"check")
    self.usableLabel=label(f,G:Text("LIVE_USABLE_ITEMS"),0,0,110)
    self.previewCheck=CreateFrame("CheckButton","GoblinomicsPreviewCheck",f,"UICheckButtonTemplate"); G.Theme:Register(self.previewCheck,"check")
    self.previewLabel=label(f,G:Text("LIVE_DISPLAY_CHARACTER"),0,0,170)
    self.previewCheck:SetScript("OnClick",function()
        G.Storage:SetSetting("previewCharacter",U.previewCheck:GetChecked() and true or false); U:PreviewSelection()
    end)
    menu:Hide(); self:RefreshQuickFilters()
end
function U:ScrollRows(delta)
    self.scrollOffset=math.max(0,math.min(self.scrollMax or 0,(self.scrollOffset or 0)+delta)); self:Refresh()
end
function U:ScrollSidebar(delta)
    self.sidebarOffset=math.max(0,math.min(self.sidebarMax or 0,(self.sidebarOffset or 0)+delta)); self:RefreshSidebar()
end
function U:RefreshSidebar()
    if not self.sidebar then return end
    local classes=G.AHUI:Categories(); local entries={{name=G:Text("LIVE_ALL_CATEGORIES")}}
    for _,category in ipairs(classes) do
        table.insert(entries,{name=category.name,category=category})
        if self.category and category.id==self.category.id and not (self.closedCategories and self.closedCategories[category.id]) then
            for _,sub in ipairs(G.AHUI:Subcategories(category.id)) do
                table.insert(entries,{name=sub.name,category=category,sub=sub})
            end
        end
    end
    self.sidebarMax=math.max(0,table.getn(entries)-(self.sidebarCount or 10))
    self.sidebarOffset=math.min(self.sidebarOffset or 0,self.sidebarMax)
    for i,b in ipairs(self.sidebarRows) do
        local entry=i<=(self.sidebarCount or 10) and entries[self.sidebarOffset+i]
        b.entry=entry
        if entry then
            local selected=(not entry.category and not self.category) or (entry.category and self.category and entry.category.id==self.category.id
                and ((entry.sub and self.subcategory and entry.sub.id==self.subcategory.id) or (not entry.sub and (not self.subcategory or (self.closedCategories and self.closedCategories[entry.category.id])))))
            b.label:SetText((entry.sub and "    " or "")..(selected and "|cffffd100" or "|cffeeeeee")..entry.name.."|r")
            G.Theme:SelectRow(b,selected)
            if entry.category and not entry.sub then
                local expanded=self.category and entry.category.id==self.category.id and not (self.closedCategories and self.closedCategories[entry.category.id])
                b.expander:SetTexture(expanded and "Interface\\Buttons\\UI-MinusButton-UP" or "Interface\\Buttons\\UI-PlusButton-UP"); b.expander:Show(); b.fold:Show()
            else b.expander:Hide(); b.fold:Hide() end
            b:Show()
        else b:Hide() end
    end
    self.sidebarSync=true; self.sidebarScroll:SetMinMaxValues(0,self.sidebarMax); self.sidebarScroll:SetValue(self.sidebarOffset); self.sidebarSync=nil
    if self.sidebarMax>0 then self.sidebarScroll:Show() else self.sidebarScroll:Hide() end
end
function U:CreateAuctionLayout()
    local f=self.frame
    self.sidebar=panel("GoblinomicsCategoriesPanel",f)
    self.resultsPanel=background(f)
    self.actionPanel=background(f)
    self.group:SetParent(self.sidebar); self.deals:SetParent(self.sidebar)
    self.sidebarRows={}
    for i=1,40 do
        local b=CreateFrame("Button","GoblinomicsCategoryRow"..i,self.sidebar)
        b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); b:SetBackdropColor(.04,.04,.04,1); b:SetHeight(23)
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        b.label=label(b,"",17,-5,125); self.sidebarRows[i]=b; G.Theme:SelectRow(b,false)
        b.expander=b:CreateTexture(nil,"ARTWORK"); place(b.expander,b,2,-5,12,12)
        b:SetScript("OnClick",function()
            local entry=b.entry; if not entry then return end
            self.closedCategories=self.closedCategories or {}
            self.category=entry.category; self.subcategory=entry.sub
            if entry.category then self.closedCategories[entry.category.id]=false end
            self:CategoryLabel(); self:Run()
        end)
        b.fold=CreateFrame("Button",nil,b); place(b.fold,b,0,0,16,23)
        b.fold:SetScript("OnClick",function()
            local entry=b.entry; if not entry or not entry.category or entry.sub then return end
            if not self.category or self.category.id~=entry.category.id then b:GetScript("OnClick")(); return end
            self.closedCategories=self.closedCategories or {}
            self.closedCategories[entry.category.id]=not self.closedCategories[entry.category.id]; self:RefreshSidebar()
        end)
        if b.EnableMouseWheel then b:EnableMouseWheel(true); b:SetScript("OnMouseWheel",function(a,c) U:ScrollSidebar(-wheel(a,c)*3) end) end
    end
    self.sidebarScroll=slider("GoblinomicsCategoryScroll",self.sidebar,function(value)
        if not U.sidebarSync and U.sidebarOffset~=value then U.sidebarOffset=value; U:RefreshSidebar() end
    end)
    self.scrollbar=slider("GoblinomicsResultScroll",f,function(value)
        if not U.scrollSync and U.scrollOffset~=value then U.scrollOffset=value; U:Refresh() end
    end)
    if f.EnableMouseWheel then
        f:EnableMouseWheel(true); f:SetScript("OnMouseWheel",function(a,b) U:ScrollRows(-wheel(a,b)*3) end)
        self.sidebar:EnableMouseWheel(true); self.sidebar:SetScript("OnMouseWheel",function(a,b)
            U:ScrollSidebar(-wheel(a,b)*3)
        end)
        for _,row in ipairs(self.rows) do row.frame:EnableMouseWheel(true); row.frame:SetScript("OnMouseWheel",function(a,b) U:ScrollRows(-wheel(a,b)*3) end) end
    end
    for _,row in ipairs(self.rows) do
        G.Theme:SelectRow(row.frame,false)
        row.iconBorders={}
        for i=1,4 do
            local edge=row.frame:CreateTexture(nil,"OVERLAY"); edge:SetTexture("Interface\\Buttons\\WHITE8X8"); row.iconBorders[i]=edge
        end
        row.iconBorder=row.iconBorders[1]
        row.icon=row.frame:CreateTexture(nil,"ARTWORK"); row.icon:SetWidth(24); row.icon:SetHeight(24)
        row.selectionEdges={}
        for i=1,4 do
            local edge=row.frame:CreateTexture(nil,"OVERLAY"); edge:SetTexture("Interface\\Buttons\\WHITE8X8"); edge:SetVertexColor(1,.78,.18,1)
            row.selectionEdges[i]=edge; edge:Hide()
        end
        row.useBadge=CreateFrame("Frame",nil,row.frame)
        local fill=background(row.useBadge); fill:SetVertexColor(.34,.035,.035,1); row.useBadgeFill=fill
        row.useLabel=label(row.useBadge,G:Text("LIVE_CANNOT_USE_BADGE"),6,-2,94)
        row.useLabel:SetTextColor(1,.8,.8,1); row.useBadge:Hide()
    end
    self.sidebarToggle=CreateFrame("Button","GoblinomicsCategoryToggle",f,"UIPanelButtonTemplate2")
    self.sidebarToggle:SetScript("OnClick",function() U:ToggleCategories() end); G.Theme:Register(self.sidebarToggle,"button")
    self.sidebarToggle:SetScript("OnEnter",function()
        G.Compat:ItemTooltip(U.sidebarToggle,nil,G:Text(G.Storage:GetSetting("categoriesCollapsed")==true and "LIVE_SHOW_CATEGORIES" or "LIVE_HIDE_CATEGORIES"))
    end)
    self.sidebarToggle:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    self.viewButton=CreateFrame("Button","GoblinomicsViewButton",f,"UIPanelButtonTemplate2")
    G.Theme:Register(self.viewButton,"button")
    self.fullScanButton=CreateFrame("Button","GoblinomicsQuickFullScan",f,"UIPanelButtonTemplate2")
    self.fullScanButton:SetText(G:Text("SCAN_FULL")); G.Theme:Register(self.fullScanButton,"button")
    self.fullScanButton:SetScript("OnClick",function() G.MarketUI:StartFullScan() end)
    local menu=panel("GoblinomicsListViewMenu",f); self.viewMenu=menu
    menu:SetWidth(224); menu:SetHeight(212); menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:EnableMouse(true)
    menu:SetPoint("BOTTOMRIGHT",self.viewButton,"TOPRIGHT",0,4)
    self.viewChoices={}
    for i,key in ipairs({"large","medium","small","list"}) do
        local choice=key; local b=CreateFrame("Button","GoblinomicsViewChoice"..i,menu,"UIPanelButtonTemplate2")
        place(b,menu,12,-12-(i-1)*30,200,24); b:SetText(G:Text("LIVE_VIEW_"..string.upper(key)))
        b:SetScript("OnClick",function() U:SetView(choice) end); G.Theme:Register(b,"button"); self.viewChoices[key]=b
    end
    local group=CreateFrame("Button","GoblinomicsViewGroup",menu,"UIPanelButtonTemplate2")
    place(group,menu,12,-144,200,24); group:SetText(G:Text("LIVE_GROUP")); G.Theme:Register(group,"button")
    group:SetScript("OnClick",function() U.group:GetScript("OnClick")(); menu:Hide() end)
    self.viewDeals=CreateFrame("Button","GoblinomicsViewDeals",menu,"UIPanelButtonTemplate2")
    place(self.viewDeals,menu,12,-174,200,24); self.viewDeals:SetText(G:Text("LIVE_DEALS")); G.Theme:Register(self.viewDeals,"button")
    self.viewDeals:SetScript("OnClick",function() U.deals:GetScript("OnClick")(); menu:Hide() end)
    self.viewButton:SetScript("OnClick",function() U:Overlay(menu) end)
    menu:Hide()
    -- Optional details float above the table; no permanent empty right-hand column.
    self.details:Hide()
    local p=panel("GoblinomicsAuctionDetails",f); self.detailPanel=p
    p:SetFrameStrata("FULLSCREEN_DIALOG"); p:SetWidth(490); p:SetHeight(285); p:SetPoint("CENTER",f,"CENTER",0,0); p:EnableMouse(true)
    self.details=label(p,"",18,-20,454)
    local close=CreateFrame("Button","GoblinomicsAuctionDetailsClose",p,"UIPanelButtonTemplate2")
    place(close,p,18,-243,104,24); close:SetText(G:Text("CLOSE")); close:SetScript("OnClick",function() p:Hide() end); G.Theme:Register(close,"button")
    self.detailsButton=CreateFrame("Button","GoblinomicsAuctionDetailsButton",f,"UIPanelButtonTemplate2")
    self.detailsButton:SetText(G:Text("LIVE_DETAILS")); self.detailsButton:SetScript("OnClick",function() if p:IsShown() then p:Hide() else p:Show() end end)
    G.Theme:Register(self.detailsButton,"button")
    self.selectionSummary=label(f,G:Text("LIVE_SELECT_HINT"),0,0,500)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsAuctionDetails") end
    p:Hide(); self:CreateQuickFilters()
end
function U:Reflow(width,height)
    local f=self.frame; local w,h=width-48,height-218
    f:SetWidth(w); f:SetHeight(h)
    local collapsed=G.Storage:GetSetting("categoriesCollapsed")==true
    local style,key=self:ViewStyle(); self.rowHeight=style.row
    local x=self.mode=="auctions" and 0 or collapsed and 42 or 180; local tw=w-x-20; self.tableWidth=tw
    local rowsTop=self.mode=="auctions" and 72 or 114
    self.rowCount=math.max(5,math.min(40,math.floor((h-136-rowsTop)/style.row)))
    self.sidebarCount=math.max(6,math.min(40,math.floor((h-156)/23)))
    place(self.sidebar,f,0,-44,164,h-68)
    place(self.resultsPanel,f,x-4,-(rowsTop-32),tw+24,h-136-(rowsTop-32))
    place(self.actionPanel,f,x-4,-(h-96),tw+24,76)
    place(self.categoryButton,f,0,-4,116,24)
    self.categoryButton:SetText(G:Text("LIVE_CATEGORIES"))
    place(self.sidebarToggle,f,collapsed and 0 or 124,-4,collapsed and 34 or 40,24)
    self.sidebarToggle:SetText(collapsed and ">" or G:Text("LIVE_HIDE_CATEGORIES"))
    if self.mode=="auctions" then self.sidebarToggle:Hide() else self.sidebarToggle:Show() end
    local stop=w-88; local shopping=stop-120; local saved=shopping-104; local filters=saved-104; local search=filters-96
    place(self.name,f,x+6,-4,search-x-18,24); place(self.nameLabel,f,x,12,400)
    place(self.search,f,search,-4,88,24); place(self.filterButton,f,filters,-4,96,24)
    place(self.savedButton,f,saved,-4,96,24); place(self.shoppingButton,f,shopping,-4,112,24); place(self.stop,f,stop,-4,88,24)
    place(self.owner,f,x,-4,136,24); place(self.bidder,f,x+144,-4,136,24); place(self.refresh,f,x+288,-4,104,24)
    place(self.levelLabel,f,x,-36,120); place(self.minLevel,f,x+6,-54,44,24); place(self.levelDash,f,x+54,-60,12)
    place(self.maxLevel,f,x+70,-54,44,24); place(self.rarityLabel,f,x+136,-36,150); place(self.rarityButton,f,x+136,-54,156,24)
    place(self.usableCheck,f,x+316,-52,24,24); place(self.usableLabel,f,x+344,-59,110)
    place(self.previewCheck,f,x+466,-52,24,24); place(self.previewLabel,f,x+494,-59,180)
    for _,widget in ipairs({self.levelLabel,self.minLevel,self.maxLevel,self.levelDash,self.rarityLabel,self.rarityButton,self.usableCheck,self.usableLabel,self.previewCheck,self.previewLabel}) do
        if self.mode=="auctions" then widget:Hide() else widget:Show() end
    end
    place(self.group,f,4,-(h-90),156,24); place(self.deals,f,4,-(h-60),156,24)
    if self.mode=="auctions" then self.sidebar:Hide(); self.group:SetParent(f); place(self.group,f,432,-4,136,24)
    elseif collapsed then self.sidebar:Hide(); self.group:SetParent(self.sidebar)
    else self.sidebar:Show(); self.group:SetParent(self.sidebar) end
    local inset=style.icon>0 and style.icon+10 or 4
    local xs={name=inset,quantity=tw-484,level=tw-448,time=tw-420,owner=tw-360,bid=tw-274,total=tw-184,unit=tw-92}
    local ws={name=tw-484-inset,quantity=36,level=28,time=60,owner=86,bid=90,total=92,unit=92}
    for key,b in pairs(self.headers) do place(b,f,x+xs[key],-(rowsTop-28),ws[key],24) end
    for i,row in ipairs(self.rows) do
        place(row.frame,f,x,-rowsTop-(i-1)*style.row,tw,style.row)
        if style.icon>0 then
            local top=(style.row-style.icon)/2
            place(row.icon,row.frame,4,-top,style.icon,style.icon)
            -- Four one-unit edges, never a filled colored square behind art.
            place(row.iconBorders[1],row.frame,3,-top+1,style.icon+2,1)
            place(row.iconBorders[2],row.frame,3,-top-style.icon,style.icon+2,1)
            place(row.iconBorders[3],row.frame,3,-top,1,style.icon)
            place(row.iconBorders[4],row.frame,4+style.icon,-top,1,style.icon)
            row.icon:Show(); for _,edge in ipairs(row.iconBorders) do edge:Show() end
        else row.icon:Hide(); for _,edge in ipairs(row.iconBorders) do edge:Hide() end end
        for field,column in pairs(xs) do place(row[field],row.frame,column+3,-math.floor((style.row-14)/2),ws[field]-6-(field=="name" and 114 or 0),15) end
        place(row.selectionEdges[1],row.frame,0,0,tw,1)
        place(row.selectionEdges[2],row.frame,0,-style.row+1,tw,1)
        place(row.selectionEdges[3],row.frame,0,0,4,style.row)
        place(row.selectionEdges[4],row.frame,tw-1,0,1,style.row)
        place(row.useBadge,row.frame,xs.quantity-112,-math.floor((style.row-18)/2),106,18)
        place(row.useBadgeFill,row.useBadge,0,0,106,18)
    end
    for i,b in ipairs(self.sidebarRows) do place(b,self.sidebar,3,-4-(i-1)*23,142,23) end
    place(self.sidebarScroll,self.sidebar,146,-20,14,self.sidebarCount*23-32)
    place(self.scrollbar,f,w-16,-rowsTop-16,14,self.rowCount*style.row-32)
    place(self.previous,f,x,-(h-128),88,24); place(self.next,f,x+96,-(h-128),88,24)
    self.localNext:Hide(); place(self.pageLabel,f,x+200,-(h-122),tw-480)
    place(self.fullScanButton,f,w-272,-(h-128),104,24)
    place(self.viewButton,f,w-160,-(h-128),144,24)
    self.viewButton:SetText(G:Text("LIVE_VIEW_PREFIX")..G:Text("LIVE_VIEW_"..string.upper(key)))
    for choice,b in pairs(self.viewChoices) do if choice==key then b:Disable() else b:Enable() end end
    if self.mode=="auctions" then self.viewDeals:Hide() else self.viewDeals:Show() end
    place(self.itemTitle,f,x+10,-(h-88),tw-250,18)
    place(self.selectionSummary,f,x+10,-(h-62),tw-250,26)
    place(self.buy,f,w-226,-(h-88),104,24); place(self.bid,f,w-114,-(h-88),104,24)
    place(self.cancel,f,w-174,-(h-88),164,24); place(self.detailsButton,f,w-114,-(h-56),104,24)
    place(self.review,f,x+10,-(h-58),220,24)
    place(self.status,f,x,-(h-12),tw+20,30)
    self:RefreshSidebar(); self:RefreshQuickFilters()
end
