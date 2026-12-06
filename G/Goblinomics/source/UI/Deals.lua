local G=Goblinomics
local U={mode="vendorProfit",page=1,rows={},serial=0}
G.DealsUI=U
local function text(p,value,x,y,w)
 local f=p:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall"); f:SetPoint("TOPLEFT",p,"TOPLEFT",x,y); f:SetWidth(w); f:SetJustifyH("LEFT"); f:SetText(value); return f
end
local function button(p,value,x,y,w,fn)
 U.serial=U.serial+1; local f=CreateFrame("Button","GoblinomicsDealButton"..U.serial,p,"UIPanelButtonTemplate2"); f:SetPoint("TOPLEFT",p,"TOPLEFT",x,y); f:SetWidth(w); f:SetHeight(22); f:SetText(value); f:SetScript("OnClick",fn); G.Theme:Register(f,"button"); return f
end
function U:Create(parent)
 if self.frame then return end
 local f=CreateFrame("Frame",nil,parent); self.frame=f; f:SetPoint("TOPLEFT",parent,"TOPLEFT",24,-174)
 self.modes={}
 for i,pair in ipairs({{"vendorProfit","DEAL_VENDOR"},{"resaleProfit","DEAL_RESALE"},{"deProfit","DEAL_DE"}}) do local mode=pair[1]; self.modes[mode]=button(f,G:Text(pair[2]),(i-1)*180,0,172,function() U.mode=mode; U.page=1; U:Refresh() end) end
 self.fees=button(f,G:Text("DEAL_FEES"),548,0,180,function()
  G.FinanceUI:Form(G:Text("DEAL_FEE_TITLE"),{{key="rate",label=G:Text("DEAL_FEE_PERCENT")},{key="fees",label=G:Text("DEAL_UNRECOVERED"),type="money"},{key="rounding",label=G:Text("DEAL_ROUNDING"),value="floor"}},function(values)
   local ok,why=G.Deals:SetFees(values.rate,values.rounding,values.fees,true); if ok then U:Refresh() end; return ok,why
  end)
 end)
 self.refresh=button(f,G:Text("REFRESH"),738,0,110,function() U:Refresh() end)
 self.query=CreateFrame("EditBox","GoblinomicsDealQuery",f,"InputBoxTemplate"); self.query:SetPoint("TOPLEFT",f,"TOPLEFT",6,-36); self.query:SetWidth(350); self.query:SetHeight(22); self.query:SetAutoFocus(false); self.query:SetMaxLetters(128); self.query:SetText(""); self.query:SetScript("OnEnterPressed",function() U.search:GetScript("OnClick")() end); self.query:SetScript("OnEscapePressed",function() U.query:ClearFocus() end); G.Theme:Register(self.query,"edit")
 self.search=button(f,G:Text("LIVE_SEARCH"),368,-36,125,function()
  local ok,why=G.Trading:Query("list",{name=U.query:GetText() or ""},0,true); U.notice=ok and nil or why; U.page=1; U:Refresh()
 end)
 self.summary=text(f,G:Text("DEAL_SCOPE"),0,-72,1000)
 self.header=text(f,G:Text("DEAL_ITEM_COLUMN"),0,-101,500)
 self.capitalHeader=text(f,G:Text("DEAL_CAPITAL"),500,-101,180); self.spreadHeader=text(f,G:Text("DEAL_SPREAD_COLUMN"),690,-101,240)
 for i=1,30 do
  local line=i; local b=CreateFrame("Button",nil,f); b:SetPoint("TOPLEFT",f,"TOPLEFT",0,-126-(i-1)*25); b:SetHeight(24); b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  b.label=text(b,"",6,-5,500); b.capital=text(b,"",500,-5,180); b.spread=text(b,"",690,-5,240); b:SetScript("OnClick",function() U.selected=U.data[(U.page-1)*U.size+line]; U:Refresh() end); self.rows[i]=b
 end
 self.previous=button(f,G:Text("PREVIOUS"),0,-430,110,function() U.page=math.max(1,U.page-1); U:Refresh() end)
 self.next=button(f,G:Text("NEXT"),120,-430,110,function() U.page=U.page+1; U:Refresh() end)
 self.pageLabel=text(f,"",240,-435,240)
 self.inspect=button(f,G:Text("DEAL_REVIEW"),500,-430,180,function()
  local selected=U.selected; if not selected then return end
  G.MarketUI:Navigate("buy"); G.TradeUI.selected=selected.row; G.TradeUI:Refresh()
 end)
 self.deValue=button(f,G:Text("DEAL_SET_DE"),690,-430,200,function()
  local selected=U.selected; if not selected then return end; local key=selected.row.itemKey
  G.FinanceUI:Form(G:Text("DEAL_DE_TITLE"),{{key="net",label=G:Text("DEAL_DE_VALUE"),type="money"}},function(v) local ok,why=G.Deals:SetDisenchant(key,v.net,true); if ok then U:Refresh() end; return ok,why end)
 end)
 self.detail=text(f,"",0,-470,1000); f:Hide()
end
function U:Refresh()
 if not self.frame or not self.frame:IsShown() then return end
 local parent=G.MarketUI.frame; local width=parent:GetWidth()-48; local height=parent:GetHeight()-230
 self.frame:SetWidth(width); self.frame:SetHeight(height); self.size=math.max(4,math.min(30,math.floor((height-205)/25))); self.summary:SetWidth(width); local capitalX=width-380; local spreadX=width-190
 self.header:SetWidth(capitalX-16); self.capitalHeader:ClearAllPoints(); self.capitalHeader:SetPoint("TOPLEFT",self.frame,"TOPLEFT",capitalX,-101); self.spreadHeader:ClearAllPoints(); self.spreadHeader:SetPoint("TOPLEFT",self.frame,"TOPLEFT",spreadX,-101); self.spreadHeader:SetWidth(190)
 for mode,b in pairs(self.modes) do if mode==self.mode then b:Disable() else b:Enable() end end
 local data={}; local unknown=0; local T=G.Trading
 if T.kind=="list" then for _,row in ipairs(T.rows) do
  local context=G.Search:Context(row); local deal=G.Search:Deal(row,context); local value=deal[self.mode]
  if value~=nil then table.insert(data,{row=row,deal=deal,context=context,value=value}) else unknown=unknown+1 end
 end end
 table.sort(data,function(a,b) if a.value==b.value then return a.row.ordinal<b.row.ordinal end; return a.value>b.value end); self.data=data
 if self.selected then local found; for _,value in ipairs(data) do if value.row==self.selected.row then found=value end end; self.selected=found end
 local pages=math.max(1,math.ceil(table.getn(data)/self.size)); self.page=math.min(self.page,pages)
 for i,b in ipairs(self.rows) do
  local record=data[(self.page-1)*self.size+i]
  if record and i<=self.size then
   b:SetWidth(width); G.Theme:SelectRow(b,self.selected and self.selected.row==record.row); b.label:SetWidth(capitalX-16); b.label:SetHeight(18); local r=record.row
   b.capital:ClearAllPoints(); b.capital:SetPoint("TOPLEFT",b,"TOPLEFT",capitalX,-5); b.spread:ClearAllPoints(); b.spread:SetPoint("TOPLEFT",b,"TOPLEFT",spreadX,-5); b.spread:SetWidth(185)
   b.label:SetText(G.TradeUI:QualityName(r).." x"..r.quantity); b.capital:SetText(G.FinanceUI:Money(r.buyout)); b.spread:SetText(G.FinanceUI:Money(record.value)..(U.mode=="resaleProfit" and record.deal.assumedFees and " *" or U.mode=="deProfit" and record.deal.speculative and " ~" or "")); b:Show()
  else b:Hide() end
 end
 local y=-(height-75)
 for _,b in ipairs({self.previous,self.next,self.inspect,self.deValue}) do local _,_,_,x=b:GetPoint(1); b:ClearAllPoints(); b:SetPoint("TOPLEFT",self.frame,"TOPLEFT",x or 0,y) end
 self.pageLabel:ClearAllPoints(); self.pageLabel:SetPoint("TOPLEFT",self.frame,"TOPLEFT",240,y-5); self.pageLabel:SetText(self.page.." / "..pages.." | "..unknown.." "..G:Text("DEAL_UNKNOWN"))
 self.summary:SetText(self.notice or G:Text("DEAL_SCOPE")..(T.stale and " "..G:Text("DEAL_STALE") or ""))
 self.detail:ClearAllPoints(); self.detail:SetPoint("TOPLEFT",self.frame,"TOPLEFT",0,-(height-40)); self.detail:SetWidth(width)
 local selected=self.selected
 if selected then
  local revenue=U.mode=="vendorProfit" and selected.deal.vendorRevenue or U.mode=="deProfit" and selected.deal.deRevenue or selected.deal.resaleRevenue
  local margin=revenue and revenue>0 and string.format("%.1f%%",selected.value/revenue*100) or G:Text("UNKNOWN")
  local markup=selected.deal.capital and selected.deal.capital>0 and string.format("%.1f%%",selected.value/selected.deal.capital*100) or G:Text("UNKNOWN")
  self.detail:SetText(G:Text("DEAL_CAPITAL")..": "..G.FinanceUI:Money(selected.deal.capital).." | "..G:Text("DEAL_MARGIN")..": "..margin.." | "..G:Text("DEAL_MARKUP")..": "..markup..". "..G:Text("DEAL_CAUTION"))
  self.inspect:Enable(); self.deValue:Enable()
 else self.detail:SetText(G:Text("DEAL_CAUTION")); self.inspect:Disable(); self.deValue:Disable() end
 G.Theme:RefreshButtons()
end
function U:Show(parent) self:Create(parent); self.frame:Show(); self:Refresh() end
function U:Hide() if self.frame then self.frame:Hide() end end
