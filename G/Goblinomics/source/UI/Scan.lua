local G = Goblinomics
local U = {}
G.ScanUI = U

local function label(parent, text, x, y, width)
    local font=parent:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
    font:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); font:SetWidth(width); font:SetJustifyH("LEFT"); font:SetText(text)
    return font
end

function U:Action(mode)
    local ok, result, reason=pcall(function()
        if mode == "pause" then return G.Scan:Pause()
        elseif mode == "cancel" then return G.Scan:Cancel()
        elseif mode == "resume" then
            local value=self.input:GetText() or ""
            if string.find(value,"^scan:%d+$") then return G.Scan:Resume(value) end
            return G.Scan:Resume()
        else return G.Scan:Start(mode,self.input:GetText() or "") end
    end)
    if not ok then G:ReportError("scan control",result); self.notice=G:Text("COMPONENT_ERROR")
    elseif not result then self.notice=reason; G:Print(reason)
    else self.notice=nil end
    self:Refresh(true)
end

function U:Create()
    if self.frame then return self.ready end
    local frame=CreateFrame("Frame","GoblinomicsScanFrame",UIParent)
    self.frame=frame
    frame:SetWidth(560); frame:SetHeight(500); frame:SetPoint("CENTER",UIParent,"CENTER",0,0)
    frame:SetFrameStrata("DIALOG"); frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    if frame.SetBackdrop then frame:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,insets={left=8,right=8,top=8,bottom=8}}) end
    G.Theme:Register(frame,"window")
    frame:SetScript("OnDragStart",function() frame:StartMoving() end)
    frame:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
    frame:SetScript("OnShow",function() U:Refresh(true) end)
    frame:SetScript("OnHide",function()
        frame:StopMovingOrSizing()
        if U.input then U.input:ClearFocus() end
        if U.report then U.report:ClearFocus() end
    end)
    label(frame,G:Text("SCAN_TITLE"),24,-24,510)
    local close=CreateFrame("Button","GoblinomicsScanClose",frame,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-6,-6); close:SetScript("OnClick",function() frame:Hide() end)
    label(frame,G:Text("SCAN_INPUT"),24,-48,510)
    local input=CreateFrame("EditBox","GoblinomicsScanInput",frame,"InputBoxTemplate")
    self.input=input; input:SetPoint("TOPLEFT",frame,"TOPLEFT",30,-83); input:SetWidth(500); input:SetHeight(24)
    input:SetAutoFocus(false); input:SetMaxLetters(4096)
    G.Theme:Register(input,"edit")
    input:SetScript("OnEscapePressed",function() frame:Hide() end)
    input:SetScript("OnEnterPressed",function() input:ClearFocus() end)
    local n=0
    local function control(key,mode,x,y)
        n=n+1
        local button=CreateFrame("Button","GoblinomicsScanControl"..n,frame,"UIPanelButtonTemplate2")
        button:SetPoint("TOPLEFT",frame,"TOPLEFT",x,y); button:SetWidth(96); button:SetHeight(24); button:SetText(G:Text(key))
        button:SetScript("OnClick",function() U:Action(mode) end)
        G.Theme:Register(button,"button")
    end
    control("SCAN_PROBE","probe",24,-118); control("SCAN_FULL","full",126,-118); control("SCAN_ITEM","item",228,-118)
    control("SCAN_CATEGORY","category",330,-118); control("SCAN_SHOPPING","shopping",432,-118)
    control("SCAN_PAUSE","pause",24,-151); control("SCAN_RESUME","resume",126,-151); control("SCAN_CANCEL","cancel",228,-151)
    local refresh=CreateFrame("Button","GoblinomicsScanRefresh",frame,"UIPanelButtonTemplate2")
    refresh:SetPoint("TOPLEFT",frame,"TOPLEFT",330,-151); refresh:SetWidth(96); refresh:SetHeight(24); refresh:SetText(G:Text("REFRESH"))
    refresh:SetScript("OnClick",function() U:Refresh(true) end)
    G.Theme:Register(refresh,"button")
    local scroll=CreateFrame("ScrollFrame","GoblinomicsScanScroll",frame,"UIPanelScrollFrameTemplate")
    self.scroll=scroll; scroll:SetPoint("TOPLEFT",frame,"TOPLEFT",24,-188); scroll:SetWidth(486); scroll:SetHeight(250)
    local report=CreateFrame("EditBox","GoblinomicsScanReport",scroll)
    self.report=report; report:SetMultiLine(true); report:SetAutoFocus(false); report:SetFontObject(GameFontHighlightSmall)
    report:SetWidth(474); report:SetHeight(900); report:SetMaxLetters(40000)
    report:SetScript("OnEscapePressed",function() frame:Hide() end); scroll:SetScrollChild(report)
    label(frame,G:Text("SCAN_FOOTER"),24,-460,510)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"GoblinomicsScanFrame") end
    self.ready=true
    frame:Hide()
    return true
end

function U:Refresh(force)
    if not self.ready or not self.frame:IsShown() then return end
    local now=G.Work.elapsed
    if not force and self.refreshed and now-self.refreshed < 0.5 then return end
    self.refreshed=now
    local text=(self.notice and (self.notice.."\n\n") or "")..G.Scan:Report()
    local height=20
    for line in string.gfind(text.."\n","(.-)\n") do height=height+math.max(1,math.ceil(string.len(line)/60))*14 end
    self.report:SetHeight(math.max(250,height)); self.report:SetText(text)
    if self.scroll.UpdateScrollChildRect then self.scroll:UpdateScrollChildRect() end
end

function U:Show()
    if not G.BetaAccess:Require() then return end
    if not G.initialized then G:Print(G:Text("NOT_READY")); return end
    if self.unavailable then G:Print(G:Text("UI_UNAVAILABLE")); return end
    if not self.ready then
        local ok, result=pcall(self.Create,self)
        if not ok or not result then
            self.unavailable=true
            if self.frame then self.frame:Hide() end
            G:ReportError("scan window",result); return
        end
    end
    local scale=G.Storage:GetSetting("scale") or 1
    if UIParent.GetWidth and UIParent.GetHeight then
        local width,height=UIParent:GetWidth(),UIParent:GetHeight()
        if G:IsFinite(width) and G:IsFinite(height) and width>40 and height>40 then scale=math.min(scale,(width-20)/560,(height-20)/500) end
    end
    self.frame:SetScale(scale)
    self.frame:Show(); self:Refresh(true)
end
