local G=Goblinomics
local U=G.TradeUI
local function down(name)
    local fn=G.globals[name]; if type(fn)~="function" then return false end
    local ok,value=pcall(fn); return ok and (value==true or value==1)
end
function U:ClearAuctionSelection()
    self.marked={}; self.selectionRows=nil; self.selectionRevision=nil; self.selectionAnchor=nil; self.selected=nil
    if self.contextMenu then self.contextMenu:Hide() end
end
function U:ValidateAuctionSelection()
    local T=G.Trading
    if self.selectionRows and (self.selectionRows~=T.rows or self.selectionRevision~=T.revision.owner or T.kind~="owner") then self:ClearAuctionSelection() end
end
function U:IsAuctionSelected(row)
    return row and ((self.marked and self.marked[row]) or self.selected==row)
end
function U:SelectedAuctions()
    self:ValidateAuctionSelection()
    local result={}; local T=G.Trading
    if T.kind~="owner" or self.mode~="auctions" or (self.buffer or "owner")~="owner" then return result end
    for _,row in ipairs(T.rows) do if self.marked and self.marked[row] then table.insert(result,row) end end
    if table.getn(result)==0 and self.selected and T.rows[self.selected.ordinal]==self.selected then table.insert(result,self.selected) end
    return result
end
function U:MarkAuctions(rows,add)
    local marks={}; if add then for row in pairs(self.marked or {}) do marks[row]=true end end
    for _,row in ipairs(rows) do marks[row]=true end
    local count=0; for _ in pairs(marks) do count=count+1 end
    if count>100 then self:Message(G:Text("CANCEL_SELECTION_LIMIT")); return nil end
    self.marked=marks; self.selectionRows=G.Trading.rows; self.selectionRevision=G.Trading.revision.owner
    return true
end
function U:ClickAuction(row,mouse,anchor)
    local T=G.Trading
    if T.confirmation or T.cancelQueue or T.action or not row then return end
    self.notice=nil; if self.contextMenu then self.contextMenu:Hide() end
    local owner=self.mode=="auctions" and (self.buffer or "owner")=="owner" and T.kind=="owner"
    if not owner then
        T.afterPaymentChoice=nil
        if T.pending then T.pending.afterPayment=nil; T.pending.liveSelection=row.group and nil or row end
        if T.liveBefore then T.liveBefore.selection=row.group and nil or row end
        if row.group then self.expanded=self.expanded~=row.key and row.key or nil; self.selected=nil
        else self.selected=row; self:PreviewSelection() end
        self:Refresh(); return
    end
    self:ValidateAuctionSelection()
    if row.group then
        if mouse=="RightButton" then
            if not self:MarkAuctions(row.children,false) then return end
            self.selected=row.children[1]; self:OpenAuctionContext(anchor)
        else self.expanded=self.expanded~=row.key and row.key or nil end
        self:Refresh(); return
    end
    if mouse=="RightButton" then
        if not (self.marked and self.marked[row]) then self:MarkAuctions({row},false) end
        self.selected=row; self.selectionAnchor=row; self:Refresh(); self:OpenAuctionContext(anchor); return
    end
    if down("IsShiftKeyDown") and self.selectionAnchor then
        local from,to; for i,r in ipairs(self.orderedAuctions or {}) do if r==self.selectionAnchor then from=i end; if r==row then to=i end end
        local range={}
        if from and to then for i=math.min(from,to),math.max(from,to) do local r=self.orderedAuctions[i]; if not r.group then table.insert(range,r) end end
        else range={row} end
        if not self:MarkAuctions(range,down("IsControlKeyDown")) then return end
        self.selected=row
    elseif down("IsControlKeyDown") then
        if self.marked and self.marked[row] then self.marked[row]=nil; self.selected=nil
        else if not self:MarkAuctions({row},true) then return end; self.selected=row end
        self.selectionAnchor=row
    else self:MarkAuctions({row},false); self.selected=row; self.selectionAnchor=row end
    self:Refresh()
end
function U:CancellationBlocker(rows)
    local T=G.Trading
    if T.cancelQueue or T.action or T.pending or T.confirmation or T:CancellationHistoryBlocker() then return G:Text("CANCEL_BUSY") end
    if G.Posting and G.Posting:Unresolved() then return G:Text("CANCEL_BUSY") end
    local now=G.Auction:Now()
    if not G.Scan.opened or T.stale or not now or not T.capturedAt or now<T.capturedAt then return G:Text("CANCEL_REFRESH") end
    if not T.ownerReady or not T.counts or T.counts.batch~=table.getn(T.rows) then return G:Text("CANCEL_REFRESH") end
    if table.getn(rows)==0 then return G:Text("CANCEL_SELECTION_LIMIT") end
    for _,row in ipairs(rows) do local ok,why=T:CanCancel(row); if not ok then return why end end
end
function U:SelectAuctionMatches(all)
    local rows={}; local selected=self.selected
    for _,row in ipairs(G.Trading.rows) do if all or (selected and selected.itemKey==row.itemKey) then table.insert(rows,row) end end
    if self:MarkAuctions(rows,false) then self.notice=nil; self:Refresh() end
    self.contextMenu:Hide()
end
function U:CancellationPreview(token)
    local entries=token.cancelPlan; local lines={string.format(G:Text("CANCEL_SELECTED_TITLE"),table.getn(entries))}; local bids=0
    for i,entry in ipairs(entries) do
        if i<=5 then table.insert(lines,string.sub(entry.name,1,57)..(string.len(entry.name)>57 and "..." or "").." x"..entry.quantity) end
        if entry.bid>0 then bids=bids+1 end
    end
    if table.getn(entries)>5 then table.insert(lines,string.format(G:Text("CANCEL_MORE"),table.getn(entries)-5)) end
    if bids>0 then table.insert(lines,string.format(G:Text("CANCEL_BIDS_WARNING"),bids)) end
    table.insert(lines,"\n"..G:Text("LIVE_CANCEL_WARNING"))
    return table.concat(lines,"\n")
end
function U:OpenAuctionContext(anchor)
    local rows=self:SelectedAuctions(); local count=table.getn(rows)
    if count==0 then return end
    local p=self.contextMenu
    p:ClearAllPoints(); p:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,0)
    self.contextTitle:SetText(string.format(G:Text("CANCEL_SELECTED_TITLE"),count))
    self.contextCancel:SetText(G:Text(count>1 and "CANCEL_SELECTED" or "LIVE_CANCEL_AUCTION"))
    local why=self:CancellationBlocker(rows)
    if why then self.contextCancel:Disable() else self.contextCancel:Enable() end
    self.contextReason:SetText(why or G:Text("CANCEL_CONTEXT_HINT")); p:Show(); G.Theme:RefreshButtons()
end
function U:CreateAuctionContext()
    local p=CreateFrame("Frame","GoblinomicsAuctionContext",self.frame); self.contextMenu=p
    p:SetWidth(256); p:SetHeight(258); p:SetFrameStrata("FULLSCREEN_DIALOG"); p:SetClampedToScreen(true); p:EnableMouse(true); G.Theme:Register(p,"window")
    self.contextTitle=p:CreateFontString(nil,"ARTWORK","GameFontNormal"); self.contextTitle:SetPoint("TOPLEFT",p,"TOPLEFT",14,-14); self.contextTitle:SetWidth(228); self.contextTitle:SetJustifyH("LEFT")
    local function choice(name,text,y,callback)
        local b=CreateFrame("Button",name,p,"UIPanelButtonTemplate2"); b:SetPoint("TOPLEFT",p,"TOPLEFT",14,y); b:SetWidth(228); b:SetHeight(24)
        b:SetText(G:Text(text)); b:SetScript("OnClick",callback); G.Theme:Register(b,"button"); return b
    end
    self.contextCancel=choice("GoblinomicsContextCancel","LIVE_CANCEL_AUCTION",-40,function() U:Prepare("cancel") end)
    choice("GoblinomicsContextItem","CANCEL_SELECT_ITEM",-70,function() U:SelectAuctionMatches(false) end)
    choice("GoblinomicsContextAll","CANCEL_SELECT_ALL",-100,function() U:SelectAuctionMatches(true) end)
    choice("GoblinomicsContextClear","CANCEL_CLEAR",-130,function() U:ClearAuctionSelection(); U.notice=nil; U:Refresh() end)
    choice("GoblinomicsContextClose","CLOSE",-160,function() p:Hide() end)
    self.contextReason=p:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall"); self.contextReason:SetPoint("TOPLEFT",p,"TOPLEFT",14,-196); self.contextReason:SetWidth(228); self.contextReason:SetJustifyH("LEFT")
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsAuctionContext") end
    p:Hide()
end
