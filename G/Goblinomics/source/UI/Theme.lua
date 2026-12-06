-- Independent skins on our widgets only; no pfUI APIs/hooks or copied assets.
local G=Goblinomics
local T={widgets={}}
G.Theme=T
local wow={bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,insets={left=8,right=8,top=8,bottom=8}}
local flat={bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",tile=false,edgeSize=1,insets={left=1,right=1,top=1,bottom=1}}
local function field(t,key) if type(t)=="table" then return rawget(t,key) end end
local function color(value,fallback)
    if type(value)~="string" or string.len(value)>80 then return fallback end
    local _,_,r,g,b,a=string.find(value,"^%s*([%d%.]+)%s*,%s*([%d%.]+)%s*,%s*([%d%.]+)%s*,%s*([%d%.]+)%s*$")
    local result={tonumber(r),tonumber(g),tonumber(b),tonumber(a)}
    for i=1,4 do if not G:IsFinite(result[i]) or result[i]<0 or result[i]>1 then return fallback end end
    return result
end
function T:Resolve()
    local requested=G.Storage:GetSetting("appearance") or "auto"
    local pf=rawget(G.globals,"pfUI")
    self.available=type(pf)=="table" and type(rawget(pf,"api"))=="table"
    self.requested=requested; self.effective="wow"
    if self.available and (requested=="auto" or requested=="pfui") then self.effective="pfui" end
    local border=field(field(rawget(G.globals,"pfUI_config"),"appearance"),"border")
    self.background=color(field(border,"background"),{0.04,0.04,0.04,1})
    self.border=color(field(border,"color"),{0.2,0.2,0.2,1})
    self.background[4]=math.max(0.90,self.background[4])
    return self.effective
end
function T:ButtonState(widget)
    if widget.IsEnabled then
        local ok,enabled=pcall(widget.IsEnabled,widget)
        if ok and (enabled==false or enabled==nil or enabled==0) then return "disabled" end
    end
    if widget.GetButtonState then
        local ok,state=pcall(widget.GetButtonState,widget)
        if ok and state=="DISABLED" then return "disabled" end
        if ok and state=="PUSHED" then return "pushed" end
    end
    return "normal"
end
function T:RefreshButton(entry)
    if not entry.parts or self.effective~="wow" or entry.kind~="button" then return end
    local state=self:ButtonState(entry.widget)
    local file="Interface\\Buttons\\UI-Panel-Button-"..(state=="disabled" and "Disabled" or state=="pushed" and "Down" or "Up")
    if file~=entry.lastFile then
        for _,texture in ipairs(entry.parts) do texture:SetTexture(file) end
        entry.lastFile=file
    end
end
function T:RefreshButtons()
    for _,entry in ipairs(self.widgets) do
        local ok,reason=pcall(self.RefreshButton,self,entry); if not ok then self.lastError=tostring(reason) end
    end
end
-- Persistent selection, separate from mouse-over and native button skins.
-- Anchors follow resizing; pooled row widgets reuse these five textures.
function T:SelectRow(frame,selected)
    local parts=frame.goblinomicsSelection
    if not parts then
        parts={}; frame.goblinomicsSelection=parts
        for i=1,5 do
            local t=frame:CreateTexture(nil,i==1 and "BACKGROUND" or "OVERLAY")
            t:SetTexture("Interface\\Buttons\\WHITE8X8")
            if i==1 then t:SetVertexColor(.34,.24,.035,.94) else t:SetVertexColor(1,.78,.18,1) end
            parts[i]=t
        end
    end
    local w,h=math.max(1,frame:GetWidth() or 1),math.max(1,frame:GetHeight() or 1)
    local positions={{0,0,w,h},{0,0,w,1},{0,-h+1,w,1},{0,0,4,h},{w-1,0,1,h}}
    frame.goblinomicsSelected=selected and true or false
    for i,part in ipairs(parts) do
        local p=positions[i]; part:ClearAllPoints(); part:SetPoint("TOPLEFT",frame,"TOPLEFT",p[1],p[2]); part:SetWidth(p[3]); part:SetHeight(p[4])
        if selected then part:Show() else part:Hide() end
    end
end
function T:ApplyWidget(entry)
    local f,kind=entry.widget,entry.kind
    local flatMode=self.effective=="pfui" or kind=="column"
    for _,texture in ipairs(entry.textures) do
        if texture.SetAlpha then texture:SetAlpha(flatMode and 0 or (entry.alphas[texture] or 1)) end
        if flatMode then texture:Hide()
        elseif entry.roles[texture]~="highlight" then
            if entry.roles[texture]==self:ButtonState(f) then texture:Show() else texture:Hide() end
        end
    end
    for _,texture in ipairs(entry.backgrounds) do
        if texture.SetAlpha then texture:SetAlpha(flatMode and 0 or (entry.alphas[texture] or 1)) end
        if flatMode then texture:Hide() else texture:Show() end
    end
    if f.SetBackdrop then
        if kind=="panel" then
            f:SetBackdrop(flat)
            if f.SetBackdropColor then f:SetBackdropColor(0.035,0.035,0.035,1) end
            if f.SetBackdropBorderColor then f:SetBackdropBorderColor(0.20,0.20,0.20,1) end
        elseif flatMode then
            f:SetBackdrop(flat)
            if f.SetBackdropColor then f:SetBackdropColor(unpack(self.background)) end
            if f.SetBackdropBorderColor then f:SetBackdropBorderColor(unpack(self.border)) end
        elseif kind=="window" then
            f:SetBackdrop(wow)
            if f.SetBackdropColor then f:SetBackdropColor(0.05,0.05,0.05,0.97) end
            if f.SetBackdropBorderColor then f:SetBackdropBorderColor(1,1,1,1) end
        else f:SetBackdrop(nil) end
    end
    f.goblinomicsTheme=kind=="column" and "column" or self.effective
    f.goblinomicsSurface=kind=="window" or kind=="panel"
    entry.lastFile=nil
    self:RefreshButton(entry)
end
function T:Register(widget,kind)
    if widget.goblinomicsSkin then return end
    local entry={widget=widget,kind=kind,textures={},backgrounds={},roles={},alphas={}}
    widget.goblinomicsSkin=entry
    if kind=="button" then
        for _,pair in ipairs({{"GetNormalTexture","normal"},{"GetPushedTexture","pushed"},{"GetDisabledTexture","disabled"},{"GetHighlightTexture","highlight"}}) do
            local method=pair[1]
            if type(widget[method])=="function" then
                local ok,texture=pcall(widget[method],widget)
                if ok and texture and type(texture.Hide)=="function" then table.insert(entry.textures,texture); entry.roles[texture]=pair[2] end
            end
        end
    end
    if (kind=="edit" or kind=="button") and widget.GetName then
        local name=widget:GetName()
        if name then for _,suffix in ipairs({"Left","Middle","Right"}) do
            local texture=rawget(G.globals,name..suffix)
            if texture and type(texture.Hide)=="function" then table.insert(entry.backgrounds,texture) end
        end end
        if kind=="button" and table.getn(entry.backgrounds)==3 then entry.parts=entry.backgrounds end
    end
    for _,texture in ipairs(entry.textures) do
        if texture.GetAlpha then local ok,alpha=pcall(texture.GetAlpha,texture); if ok and G:IsFinite(alpha) then entry.alphas[texture]=alpha end end
    end
    for _,texture in ipairs(entry.backgrounds) do
        if texture.GetAlpha then local ok,alpha=pcall(texture.GetAlpha,texture); if ok and G:IsFinite(alpha) then entry.alphas[texture]=alpha end end
    end
    table.insert(self.widgets,entry); self:Resolve()
    local ok,reason=pcall(self.ApplyWidget,self,entry); if not ok then self.lastError=tostring(reason) end
end
function T:Apply()
    self:Resolve()
    for _,entry in ipairs(self.widgets) do local ok,reason=pcall(self.ApplyWidget,self,entry); if not ok then self.lastError=tostring(reason) end end
end
function T:Label()
    self:Resolve()
    local label=self.requested=="auto" and ("Auto ("..(self.effective=="pfui" and "pfUI" or "WoW")..")") or self.requested=="pfui" and (self.available and "pfUI" or "pfUI / WoW fallback") or "WoW"
    return G:Text("APPEARANCE")..": "..label
end
function T:Cycle()
    local value=G.Storage:GetSetting("appearance") or "auto"
    G.Storage:SetSetting("appearance",value=="auto" and "wow" or value=="wow" and "pfui" or "auto")
end
