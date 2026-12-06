-- Own the visible AH session; retain stock UI as an explicit fallback.
local G=Goblinomics
local A={}
G.AHUI=A

function A:Attach()
    if self.frame or not G.globals.AuctionFrame then return end
    local parent=G.globals.AuctionFrame
    local f=CreateFrame("Button","GoblinomicsAuctionLauncher",parent,"UIPanelButtonTemplate2")
    self.frame=f
    f:SetWidth(164); f:SetHeight(26); f:SetPoint("TOPLEFT",parent,"BOTTOMLEFT",16,-34)
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    f:SetText(G:Text("TITLE")); self.logoButton=f
    f:SetScript("OnClick",function() G.MarketUI:Show("buy") end)
    G.Theme:Register(f,"button")
end

function A:Categories()
    local getter=G.globals.GetAuctionItemClasses
    if type(getter)~="function" then return {} end
    local values={pcall(getter)}
    if not values[1] then return {} end
    local result={}
    for i=2,17 do
        local name=values[i]
        if name==nil then break end
        if type(name)~="string" or string.len(name)>128 then return {} end
        table.insert(result,{id=i-1,name=name})
    end
    return result
end

function A:Subcategories(class)
    local getter=G.globals.GetAuctionItemSubClasses
    if type(getter)~="function" or not G.Auction:Integer(class,16) or class<1 then return {} end
    local values={pcall(getter,class)}
    if not values[1] then return {} end
    local result={}
    for i=2,33 do
        local name=values[i]
        if name==nil then break end
        if type(name)~="string" or string.len(name)>128 then return {} end
        table.insert(result,{id=i-1,name=name})
    end
    return result
end

function A:HideNative()
 local frame=G.globals.AuctionFrame
 if self.frame then self.frame:Hide() end
 if not frame or not frame:IsShown() or self.masking then return true end
 self.masking=true
 local old=frame:GetScript("OnHide")
 -- Stock OnHide closes the AH. This one presentation-only hide must not.
 frame:SetScript("OnHide",nil)
 local ok,why
 if type(G.globals.HideUIPanel)=="function" then ok,why=pcall(G.globals.HideUIPanel,frame)
 else ok,why=pcall(frame.Hide,frame) end
 if frame:GetScript("OnHide")==nil then frame:SetScript("OnHide",old) end
 self.masking=false
 if not ok then return nil,why end
 if self.frame then self.frame:Hide() end
 return true
end
function A:WatchNative()
 local frame=G.globals.AuctionFrame
 if not frame or (self.native==frame and frame:GetScript("OnShow")==self.showWrapper) then return end
 local original=frame:GetScript("OnShow")
 local wrapper=function(...)
  if original then original(unpack(arg)) end
  if A.session and not A.nativeMode and not A.switching then
   local ok,why=A:HideNative(); if not ok then G:ReportError("native AH presentation",why) end
  end
 end
 self.native=frame; self.originalShow=original; self.showWrapper=wrapper
 frame:SetScript("OnShow",wrapper)
end
function A:Takeover()
 if not G.Scan.opened or not G.MarketUI.frame or not G.MarketUI.frame:IsShown() then return true end
 self.session=true; self.nativeMode=false; self.switching=true
 self:Attach(); self:WatchNative()
 local ok,why=self:HideNative()
 self.switching=false
 if not ok then
  self.nativeMode=true; self.ownerVisible=false; self.switching=true; G.MarketUI.frame:Hide(); self.switching=false
  return nil,why
 end
 self.ownerVisible=G.Scan.opened==true
 return true
end
function A:Open()
 self.session=true; self.nativeMode=false; self.ownerVisible=false
 G.MarketUI:Show("buy")
 if not G.MarketUI.ready or not G.MarketUI.frame:IsShown() then self.nativeMode=true; return end
 G.Work:Cancel(self.reconcile)
 self.reconcile=G.Work:After(0,function()
  A.reconcile=nil
  if A.session and A.ownerVisible and not A.nativeMode then
   local ok,why=A:Takeover(); if not ok then G:ReportError("AH presentation",why) end
  end
 end)
end
function A:UseNative()
 if not G.Scan.opened then return nil,G:Text("AH_CLOSED") end
 if G.Auction.lease or G.Scan:Active() or G.Scan.state=="Paused" then return nil,G:Text("DEFAULT_AH_HINT") end
 local frame=G.globals.AuctionFrame
 if not frame then return nil,"Native AH frame is unavailable" end
 self.nativeMode=true; self.ownerVisible=false; self.switching=true
 if G.MarketUI.frame then G.MarketUI.frame:Hide() end
 local ok,why
 if type(G.globals.ShowUIPanel)=="function" then ok,why=pcall(G.globals.ShowUIPanel,frame)
 else ok,why=pcall(frame.Show,frame) end
 self.switching=false
 if self.frame then self.frame:Show() end
 if not ok then return nil,why end
 return true
end
function A:MainHidden()
 if not self.session or not self.ownerVisible or self.nativeMode or self.switching or self.closing then return end
 self.ownerVisible=false; self.closing=true
 G.Scan:Cancel("Auction window closed")
 G.Trading:Stop("Auction window closed")
 if G.Trading.action then G.Trading:EndAction("Auction window closed after submission; outcome unknown") end
 if G.Posting.active then G.Posting:Stop("Auction window closed",G.Posting.phase=="submitted") end
 local fn=G.globals.CloseAuctionHouse
 if type(fn)=="function" then
  local ok,why=pcall(fn)
  if not ok then self.closing=false; self:UseNative(); G:ReportError("close auction house",why) end
 else self.closing=false; self:UseNative() end
end
function A:Closed()
 local was=self.session
 self.session=false; self.ownerVisible=false; self.nativeMode=false; self.closing=false
 local ok,why=self:HideNative(); if not ok then G:ReportError("closed AH presentation",why) end
 G.Work:Cancel(self.reconcile); self.reconcile=nil
 if self.native and self.native:GetScript("OnShow")==self.showWrapper then self.native:SetScript("OnShow",self.originalShow) end
 self.native=nil; self.showWrapper=nil; self.originalShow=nil
 if self.frame then self.frame:Hide() end
 if was and G.MarketUI.frame then G.MarketUI.frame:Hide() end
end
G.Events:Subscribe("ADDON_LOADED",function()
 if A.session and not A.nativeMode and G.MarketUI.ready then A:Takeover() end
end)
