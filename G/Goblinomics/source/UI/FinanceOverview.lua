-- Read-only cash overview. Groups never reclassify the underlying ledger.
local G=Goblinomics
local U=G.FinanceUI
local function label(parent,value,x,y,width,large)
 local t=parent:CreateFontString(nil,"ARTWORK",large and "GameFontNormalLarge" or "GameFontHighlightSmall")
 t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); t:SetWidth(width); t:SetHeight(large and 24 or 18); t:SetJustifyH("LEFT"); t:SetText(value); return t
end
local function button(parent,value,width,fn)
 U.serial=U.serial+1
 local b=CreateFrame("Button","GoblinomicsFinanceControl"..U.serial,parent,"UIPanelButtonTemplate2")
 b:SetWidth(width); b:SetHeight(22); b:SetText(value); b:SetScript("OnClick",fn); G.Theme:Register(b,"button"); return b
end
local function place(widget,parent,x,y,width,height)
 widget:ClearAllPoints(); widget:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
 if width then widget:SetWidth(width) end; if height then widget:SetHeight(height) end
end
local function colored(t,value,side)
 if value==nil then t:SetTextColor(.7,.7,.7)
 elseif value==0 then t:SetTextColor(.55,.55,.55)
 elseif side=="spent" or value<0 then t:SetTextColor(1,.4,.35)
 else t:SetTextColor(.35,.9,.5) end
end
function U:ResetPages()
 for _,v in ipairs(self.instances) do v.page=1; if v.overview then v.overview.page=1 end end
 self.selected=nil
end
function U:ChooseView(view,category)
 self.view=view; self.cashCategory=view=="cash" and category or nil; self.notice=nil; self:ResetPages(); self:Refresh()
end
function U:CategoryLabel(id)
 for _,group in ipairs(G.Ledger.groups) do if group.id==id then return G:Text(group.label) end end
 return G.L["CATEGORY_"..string.upper(id)] or id
end
function U:OverviewGroups(totals)
 local result={}
 for _,group in ipairs(G.Ledger.groups) do
  local row={id=group.id,label=G:Text(group.label),received=0,spent=0}
  if totals then
   for _,category in ipairs(group.categories) do
    local flow=totals.categoryFlows[category]
    row.received=G.Finance:Add(row.received,flow and flow.received or 0)
    row.spent=G.Finance:Add(row.spent,flow and flow.spent or 0)
   end
   row.net=G.Finance:Add(row.received,-row.spent)
  else row.received=nil; row.spent=nil end
  table.insert(result,row)
 end
 return result
end
function U:CreateOverview(v)
 local o={page=1,cards={},rows={}}; v.overview=o
 o.frame=CreateFrame("Frame",nil,v.body); place(o.frame,v.body,0,-66)
 o.caption=label(v.body,"",490,-36,400)
 for i,key in ipairs({"received","spent","net","balance"}) do
  local c={key=key,frame=CreateFrame("Frame",nil,o.frame)}; o.cards[i]=c; G.Theme:Register(c.frame,"panel")
  c.title=label(c.frame,G:Text("FIN_CARD_"..string.upper(key)),12,-8,200)
  c.amount=label(c.frame,"",12,-30,200,true)
 end
 o.table=CreateFrame("Frame",nil,o.frame); G.Theme:Register(o.table,"panel")
 o.headers={}; for i,key in ipairs({"SOURCE","MONEY_IN","MONEY_OUT","NET"}) do o.headers[i]=label(o.table,G:Text("FIN_OVERVIEW_"..key),0,-8,100) end
 for i=1,18 do
  local row={frame=CreateFrame("Button",nil,o.table),cells={}}; o.rows[i]=row
  row.frame:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  row.shade=row.frame:CreateTexture(nil,"BACKGROUND")
  local textured=pcall(function() row.shade:SetTexture("Interface\\Buttons\\WHITE8X8"); row.shade:SetVertexColor(.12,.12,.12,math.mod(i,2)==0 and .7 or .15) end)
  if not textured then row.shade:Hide() end
  for j=1,4 do row.cells[j]=label(row.frame,"",0,-3,100) end
  local index=i
  row.frame:SetScript("OnClick",function() local selected=o.data[(o.page-1)*o.capacity+index]; if selected and o.totals then U:ChooseView("cash",selected.id) end end)
 end
 o.previous=button(o.table,G:Text("PREVIOUS"),90,function() o.page=math.max(1,o.page-1); U:Refresh() end)
 o.next=button(o.table,G:Text("NEXT"),90,function() o.page=o.page+1; U:Refresh() end)
 o.pageText=label(o.table,"",110,0,150)
 o.side=CreateFrame("Frame",nil,o.frame); G.Theme:Register(o.side,"panel")
 o.recentTitle=label(o.side,G:Text("FIN_RECENT"),14,-10,240,true)
 o.recent={}; for i=1,10 do o.recent[i]={name=label(o.side,"",14,-42-(i-1)*37,240),amount=label(o.side,"",14,-58-(i-1)*37,240)} end
 o.reviewTitle=label(o.side,G:Text("FIN_NEEDS_REVIEW"),14,-164,240)
 o.reviewAmount=label(o.side,"",14,-185,240,true)
 o.review=button(o.side,G:Text("FIN_REVIEW_UNCATEGORIZED"),235,function() U:ChooseView("cash","uncategorized") end)
 o.transactions=button(o.side,G:Text("FIN_ALL_TRANSACTIONS"),235,function() U:ChooseView("cash") end)
 o.export=button(o.side,G:Text("FIN_EXPORT"),235,function() U:Export() end)
 o.frame:Hide(); o.caption:Hide()
end
function U:RefreshOverview(v,width,height)
 local o=v.overview
 for _,name in ipairs({"summary","head","list","detail","previous","next","pageText","export","source","preview","apply","rollback","useSettings","location","character","moreStock","receiptRules","receive","clearCategory"}) do v[name]:Hide() end
 for name,b in pairs(v.tabs) do if name=="overview" then b:Disable() else b:Enable() end end
 for name,b in pairs(v.periods) do b:Show(); if name==self.period then b:Disable() else b:Enable() end end
 v.scope:Show(); v.scope:SetText(G:Text(self.scope=="realm" and "FIN_REALM" or "FIN_CHARACTER"))
 o.frame:SetWidth(width); o.frame:SetHeight(height-66); o.frame:Show(); o.caption:Show(); o.caption:SetWidth(width-490)
 local identity=G.Storage.identity
 local scope=identity and (self.scope=="realm" and identity.realm.." / "..identity.faction or identity.name) or G:Text("IDENTITY_PENDING")
 local period=self.period=="custom" and tostring(self.from).." - "..tostring(self.to) or G:Text("FIN_"..string.upper(self.period))
 o.caption:SetText(scope.." | "..period)
 local totals,why=G.Ledger:Totals(self:Options()); o.totals=totals; o.data=self:OverviewGroups(totals)
 if totals then o.caption:SetText(o.caption:GetText().." | "..string.format(G:Text("FIN_RECORDED_COUNT"),totals.count)) end
 local cardWidth=math.floor((width-30)/4)
 for i,c in ipairs(o.cards) do
  place(c.frame,o.frame,(i-1)*(cardWidth+10),0,cardWidth,62); c.title:SetWidth(cardWidth-24); c.amount:SetWidth(cardWidth-24)
  local value=c.key=="balance" and G.Compat:Money() or totals and totals[c.key]
  c.amount:SetText(self:Money(value)); if c.key=="balance" then c.amount:SetTextColor(1,.82,.25) else colored(c.amount,value,c.key) end
 end
 local side=265; local left=width-side-14; local tableHeight=math.max(210,height-166)
 place(o.table,o.frame,0,-76,left,tableHeight); place(o.side,o.frame,left+14,-76,side,tableHeight)
 local column=math.floor((left-30)*.22); local first=left-24-column*3
 local xs={12,12+first,12+first+column,12+first+column*2}; local ws={first,column,column,column}
 for i,t in ipairs(o.headers) do place(t,o.table,xs[i],-8,ws[i]-8,18); t:SetJustifyH(i==1 and "LEFT" or "RIGHT"); t:SetTextColor(1,.82,.25) end
 local rowHeight=math.max(20,math.min(28,math.floor((tableHeight-57)/12)))
 o.capacity=math.max(1,math.min(18,math.floor((tableHeight-57)/rowHeight)))
 local pages=math.max(1,math.ceil(table.getn(o.data)/o.capacity)); o.page=math.min(o.page,pages)
 for i,row in ipairs(o.rows) do
  local data=o.data[(o.page-1)*o.capacity+i]
  if i<=o.capacity and data then
   place(row.frame,o.table,6,-30-(i-1)*rowHeight,left-12,rowHeight); place(row.shade,row.frame,0,0,left-12,rowHeight)
   for j,t in ipairs(row.cells) do
    place(t,row.frame,xs[j]-6,-3,ws[j]-8,18); t:SetJustifyH(j==1 and "LEFT" or "RIGHT")
    if j==1 then t:SetText(data.label); t:SetTextColor(data.id=="uncategorized" and totals and totals.unexplained>0 and 1 or .9,.82,.65)
    else local key=j==2 and "received" or j==3 and "spent" or "net"; t:SetText(data[key]==0 and "-" or U:Money(data[key])); colored(t,data[key],key) end
   end
   if totals then row.frame:Enable() else row.frame:Disable() end; row.frame:Show()
  else row.frame:Hide() end
 end
 place(o.previous,o.table,12,-(tableHeight-27)); place(o.next,o.table,left-102,-(tableHeight-27)); place(o.pageText,o.table,115,-(tableHeight-22),left-230)
 if pages>1 then o.previous:Show(); o.next:Show(); o.pageText:SetText(o.page.." / "..pages) else o.previous:Hide(); o.next:Hide(); o.pageText:SetText(G:Text("FIN_CATEGORY_HINT")) end
 if o.page>1 then o.previous:Enable() else o.previous:Disable() end; if o.page<pages then o.next:Enable() else o.next:Disable() end
 o.recentCount=math.max(1,math.min(10,math.floor((tableHeight-180)/37)))
 local rows,problem=G.Ledger:Rows({period=self.period,scope=self.scope,from=self.from,to=self.to,limit=o.recentCount})
 for i,line in ipairs(o.recent) do
  local row=rows and rows[i]
  line.name:SetText(row and ((row.day or "?").."  "..self:CategoryLabel(row.category)) or (i==1 and (problem or G:Text("FIN_NO_ACTIVITY")) or ""))
  line.amount:SetText(row and self:Money(row.delta) or ""); colored(line.amount,row and row.delta)
  if i<=o.recentCount then line.name:Show(); line.amount:Show() else line.name:Hide(); line.amount:Hide() end
 end
 o.reviewAmount:SetText(totals and self:Money(totals.unexplained) or G:Text("UNKNOWN")); o.reviewAmount:SetTextColor(1,.75,.3)
 local reviewY=53+o.recentCount*37
 place(o.reviewTitle,o.side,14,-reviewY); place(o.reviewAmount,o.side,14,-(reviewY+21))
 place(o.review,o.side,14,-(reviewY+49)); place(o.transactions,o.side,14,-(reviewY+76)); place(o.export,o.side,14,-(reviewY+103))
 if totals and totals.unexplained>0 then o.review:Enable() else o.review:Disable() end
 if totals then o.export:Enable() else o.export:Disable() end
 place(v.status,v.body,0,-(height-20),width,18)
 v.status:SetText(self.notice or why or G:Text("FIN_OVERVIEW_NOTE")); G.Theme:RefreshButtons()
end
