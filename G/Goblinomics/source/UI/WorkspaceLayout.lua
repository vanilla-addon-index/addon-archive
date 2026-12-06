-- Responsive geometry for our workspace. All child rules retain immutable base coordinates.
local G=Goblinomics
local U=G.MarketUI
function U:Track(widget,parent,x,y,width,height,kind)
    table.insert(self.layoutRules,{widget=widget,parent=parent,x=x,y=y,width=width,height=height,kind=kind})
end
function U:Viewport()
    if type(UIParent.GetWidth)~="function" or type(UIParent.GetHeight)~="function" then return nil end
    local ok,w=pcall(UIParent.GetWidth,UIParent); local yes,h=pcall(UIParent.GetHeight,UIParent)
    if not ok or not yes or not G:IsFinite(w) or not G:IsFinite(h) or w<=40 or h<=40 or w>32768 or h>32768 then return nil end
    return w,h
end
function U:RememberNormalPoint()
    local point,relative,relativePoint,x,y=self.frame:GetPoint(1)
    if (relative==nil or relative==UIParent) and type(point)=="string" and type(relativePoint)=="string" and G:IsFinite(x) and G:IsFinite(y) then
        self.normalPoint={point=point,relativePoint=relativePoint,x=x,y=y}
    end
end
function U:ToggleMaximize()
    local requested=G.Storage:GetSetting("maximized")==true
    if not requested then
        if not self:Viewport() then return end
        self:RememberNormalPoint()
    end
    G.Storage:SetSetting("maximized",not requested)
end
function U:Reflow(width,height)
    if G.SellUI then G.SellUI:Layout(width,height) end
    if G.PriceChart then G.PriceChart:Layout(width,height) end
    local dw,dh=width-860,height-620
    local right=math.min(560,390+math.floor(dw/2))
    local left=width-78-right
    local detailX=left+48
    -- 230 top + 90 reserved for page controls/footer; absorb floating-point boundary error.
    self.pageSize=math.max(12,math.min(40,math.floor((height-320)/25+0.000001)))
    self.content:SetWidth(width); self.content:SetHeight(height-90)
    for _,rule in ipairs(self.layoutRules) do
        local f,p=rule.widget,rule.parent
        local x,y,w,h=rule.x,rule.y,rule.width,rule.height
        if rule.kind=="full" then
            w=width-48; h=390+dh
            if f==self.financePanel then w=width-48; x=24; h=height-228
            elseif f==self.auctionsPanel then w=math.min(760,w); x=(width-w)/2; h=260
            elseif f==self.comparisonPanel then w=math.min(1100,w) end
        elseif p==self.frame then
            if f.goblinomicsTabIndex then w=136; x=24+(f.goblinomicsTabIndex-1)*144
            elseif f==self.footer then w=math.min(1200,width-54); y=-(height-56)
            elseif x>=660 then x=x+dw
            elseif x==300 then w=math.min(560,w+dw) end
        elseif p==self.content then
            if x>=440 then
                x=detailX+(x-440)
                if rule.width==390 then w=right
                elseif rule.width==190 then
                    if rule.x>=638 then x=detailX+right/2+4 end
                    w=right/2-4
                end
            elseif rule.kind=="row" then w=left
            elseif f==self.search then w=left-132
            elseif f==self.updateButton then x=left-92
            elseif f==self.columnButtons.name then w=left-166
            elseif f==self.columnButtons.quantity then x=left-138
            elseif f==self.columnButtons.price then x=left-84
            elseif f==self.pageText then w=math.min(300,left-160)
            elseif rule.kind=="button" and rule.y==-485 and rule.x==340 then x=left-52
            elseif rule.kind=="text" and rule.y==-100 then w=left-2 end
            if rule.kind=="detail" then h=235+dh
            elseif rule.kind~="row" and y<=-485 then y=y-dh end
        elseif p.goblinomicsLayout=="row" then
            if rule.x==7 then w=left-170
            elseif rule.x==237 then x=left-155
            elseif rule.x==286 then x=left-106 end
        elseif p.goblinomicsLayout=="detail" then
            if rule.kind=="text" and rule.width==390 then w=right end
            if rule.kind=="scroll" then w=right-22; h=h+dh end
            if rule.kind=="button" and y<=-218 then y=y-dh end
            if p==self.views.market and rule.kind=="button" and rule.x==200 then x=right-rule.width end
            if p==self.views.history then
                if rule.x==342 then x=right-48
                elseif rule.x==170 and rule.width==166 then w=right-224
                elseif rule.kind=="button" and rule.x>=300 then x=right-(390-rule.x) end
            elseif p==self.views.pricing then
                if f==self.quantity then x=right-77
                elseif rule.y==2 and rule.x==252 then x=right-138; w=52
                elseif rule.y<=-36 and rule.y>=-70 and rule.x>=198 then x=rule.x+(right-390)/2
                elseif rule.kind=="button" and rule.x==262 then x=right-rule.width-3 end
            end
        elseif p.goblinomicsLayout=="full" then
            if p==self.financePanel or p==self.auctionsPanel then
                x=x+24; y=y-20
                if rule.kind=="text" then w=math.min(rule.width,math.min(760,width-48)-48) end
            elseif p==self.scanPanel then
                if rule.kind=="bar" then w=math.min(1000,width-70)
                elseif rule.kind=="text" then w=math.min(rule.width,860) end
            elseif p==self.comparisonPanel then
                if rule.kind=="text" and rule.width>=790 then w=math.min(1100,width-48)-6 end
            elseif p==self.aboutPanel and rule.kind=="text" then w=math.min(800,width-48) end
        end
        f:ClearAllPoints(); f:SetPoint("TOPLEFT",p,"TOPLEFT",x,y); f:SetWidth(w)
        if h then f:SetHeight(h) end
    end
    for _,entry in ipairs(self.scrollers) do
        local scroll,edit=entry.scroll,entry.edit
        edit:SetWidth(scroll:GetWidth()-8)
        edit.goblinomicsViewportHeight=scroll:GetHeight()
    end
    local aboutHeight=390+dh
    local artHeight=math.max(140,math.min(260,aboutHeight-218))
    local aboutY=math.max(0,(aboutHeight-artHeight-212)/2)
    if self.aboutLeft and self.aboutRight then
        local x=(width-48-artHeight*2)/2
        self.aboutLeft:SetWidth(artHeight); self.aboutLeft:SetHeight(artHeight)
        self.aboutRight:SetWidth(artHeight); self.aboutRight:SetHeight(artHeight)
        self.aboutLeft:ClearAllPoints(); self.aboutLeft:SetPoint("TOPLEFT",self.aboutPanel,"TOPLEFT",x,-aboutY)
        self.aboutRight:ClearAllPoints(); self.aboutRight:SetPoint("TOPLEFT",self.aboutPanel,"TOPLEFT",x+artHeight,-aboutY)
    end
    local captionX=(width-48-math.min(800,width-48))/2
    local captionY=aboutY+artHeight+8
    self.aboutVersion:ClearAllPoints(); self.aboutVersion:SetPoint("TOPLEFT",self.aboutPanel,"TOPLEFT",captionX,-captionY); self.aboutVersion:SetHeight(20)
    self.aboutBody:ClearAllPoints(); self.aboutBody:SetPoint("TOPLEFT",self.aboutPanel,"TOPLEFT",captionX,-captionY-28); self.aboutBody:SetHeight(32)
    local creditX=(width-48-504)/2; local creditY=captionY+76
    self.aboutDeveloper:ClearAllPoints(); self.aboutDeveloper:SetPoint("TOPLEFT",self.aboutPanel,"TOPLEFT",creditX,-creditY); self.aboutDeveloper:SetWidth(352); self.aboutDeveloper:SetHeight(24)
    self.aboutThanks:ClearAllPoints(); self.aboutThanks:SetPoint("TOPLEFT",self.aboutPanel,"TOPLEFT",creditX,-creditY-32); self.aboutThanks:SetWidth(352); self.aboutThanks:SetHeight(88)
    if self.aboutGuild then
        self.aboutGuild:ClearAllPoints(); self.aboutGuild:SetPoint("TOPLEFT",self.aboutPanel,"TOPLEFT",creditX+376,-creditY)
    end
end
function U:ApplyScale()
    if not self.ready then return end
    local preferred=G.Storage:GetSetting("scale") or 1
    if not G:IsFinite(preferred) or preferred<0.75 or preferred>1.5 then preferred=1 end
    local pw,ph=self:Viewport()
    local requested=G.Storage:GetSetting("maximized")==true
    local width,height,scale=1060,700,preferred
    self.isMaximized=requested and pw~=nil
    if pw then
        if self.isMaximized then
            -- Keep control/font scale equal to normal mode; add usable space instead.
            scale=math.min(preferred,(pw-24)/1060,(ph-24)/700)
            width=(pw-24)/scale; height=(ph-24)/scale
        else scale=math.min(preferred,(pw-24)/width,(ph-24)/height) end
    end
    self.frame:StopMovingOrSizing(); self.frame:SetScale(scale); self.frame:SetWidth(width); self.frame:SetHeight(height)
    if self.isMaximized then
        self.frame:ClearAllPoints(); self.frame:SetPoint("CENTER",UIParent,"CENTER",0,0)
    elseif self.normalPoint then
        local pos=self.normalPoint
        self.frame:ClearAllPoints(); self.frame:SetPoint(pos.point,UIParent,pos.relativePoint,pos.x,pos.y)
    end
    self.maximizeButton:SetText(G:Text(requested and "RESTORE_WINDOW" or "MAXIMIZE_WINDOW"))
    if pw or requested then self.maximizeButton:Enable() else self.maximizeButton:Disable() end
    self:Reflow(width,height); self:Refresh(true)
end
G.Events:Subscribe("DISPLAY_SIZE_CHANGED",function() U:ApplyScale() end)
