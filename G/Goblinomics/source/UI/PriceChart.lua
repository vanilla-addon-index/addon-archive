-- Read-only chart of the selected exact-variant/stack cohort's retained days.
-- Uses native texture coordinates and an authored alpha stripe; no rotation API.
local G=Goblinomics
local C={span=7,mode="unit",textures={},hits={},labels={}}
G.PriceChart=C
local lengths={31,28,31,30,31,30,31,31,30,31,30,31}
local function leap(y) return math.mod(y,4)==0 and (math.mod(y,100)~=0 or math.mod(y,400)==0) end
local function yearStart(y) local n=y-1; return 365*n+math.floor(n/4)-math.floor(n/100)+math.floor(n/400) end
function C:Serial(date)
 if type(date)~="string" then return nil end
 local _,_,y,m,d=string.find(date,"^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
 y=tonumber(y); m=tonumber(m); d=tonumber(d)
 if not y or y<1 or not m or m<1 or m>12 or not d then return nil end
 local maximum=lengths[m]+((m==2 and leap(y)) and 1 or 0)
 if d<1 or d>maximum then return nil end
 local n=yearStart(y)+d
 for i=1,m-1 do n=n+lengths[i]+((i==2 and leap(y)) and 1 or 0) end
 return n
end
function C:Date(n)
 if not G.Auction:Integer(n,3652059) or n<1 then return nil end
 local y=math.min(9999,math.max(1,math.floor((n-1)/365.2425)+1))
 while yearStart(y)>=n do y=y-1 end
 while y<9999 and yearStart(y+1)<n do y=y+1 end
 local d=n-yearStart(y); local m=1
 while m<12 do local size=lengths[m]+((m==2 and leap(y)) and 1 or 0); if d<=size then break end; d=d-size; m=m+1 end
 return string.format("%04d-%02d-%02d",y,m,d)
end
function C:Model(entry,span,mode,anchor)
 local result={cells={},observed=0,partial=0,invalid=0,maximum=0,anchor=anchor,span=span,mode=mode}
 local last=self:Serial(anchor)
 if not last or (span~=7 and span~=14 and span~=31) or (mode~="unit" and mode~="stack") then result.error=G:Text("CHART_DATE_UNKNOWN"); return result end
 if type(entry)~="table" or type(entry.days)~="table" or not G.Auction:Integer(entry.quantity,100000) or entry.quantity<1 then result.error=G:Text("SELECT_ITEM"); return result end
 local multiplier=mode=="stack" and entry.quantity or 1
 for i=1,span do
  local date=self:Date(last-span+i); local point=date and entry.days[date]
  local cell={date=date}; result.cells[i]=cell
  if type(point)=="table" then
   local value=G.Pricing:Value(point.median); local low=G.Pricing:Value(point.low); local high=G.Pricing:Value(point.high)
   if G.Auction:Integer(point.count,100000) and point.count>0 and value and low and high and low>0 and low<=value and value<=high and high*multiplier<=9007199254740991 then
    cell.point=point; cell.value=value*multiplier; cell.low=low*multiplier; cell.high=high*multiplier
    result.maximum=math.max(result.maximum,cell.high); result.observed=result.observed+1
    if point.partial then result.partial=result.partial+1 end
   else result.invalid=result.invalid+1 end
  end
 end
 -- Explicit zero baseline, with headroom; empty days never become zero prices.
 result.ceiling=result.maximum>0 and math.min(9007199254740991,result.maximum*1.1) or 1
 return result
end
local function text(parent,value,x,y,width,large)
 local f=parent:CreateFontString(nil,"ARTWORK",large and "GameFontNormalLarge" or "GameFontHighlightSmall")
 f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(width); f:SetHeight(22); f:SetJustifyH("LEFT"); f:SetText(value); return f
end
local function place(f,parent,x,y,w,h)
 f:ClearAllPoints(); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(w); if h then f:SetHeight(h) end
end
local function button(parent,key,fn)
 C.serial=(C.serial or 0)+1
 local f=CreateFrame("Button","GoblinomicsChartButton"..C.serial,parent,"UIPanelButtonTemplate2"); f:SetHeight(24); f:SetText(G:Text(key)); f:SetScript("OnClick",fn); G.Theme:Register(f,"button"); return f
end
function C:Create(parent)
 local f=CreateFrame("Frame","GoblinomicsPriceChart",parent); self.frame=f; self.parent=parent
 G.Theme:Register(f,"panel")
 self.title=text(f,G:Text("PRICE_GRAPH"),0,0,500,true)
 self.subtitle=text(f,"",0,-27,700)
 self.back=button(f,"TAB_MARKET",function() G.MarketUI:Navigate("market") end)
 self.tableButton=button(f,"CHART_TABLE",function() G.MarketUI:Navigate("history") end)
 self.periods={}
 for _,n in ipairs({7,14,31}) do
  local span=n
  local b=button(f,"CHART_"..n.."_DAYS",function() C.span=span; C.cache=nil; C:Render() end)
  self.periods[n]=b
 end
 self.unit=button(f,"CHART_PER_ITEM",function() C.mode=C.mode=="unit" and "stack" or "unit"; C.cache=nil; C:Render() end)
 self.legend=text(f,G:Text("CHART_LEGEND"),0,-87,700)
 local plot=CreateFrame("Frame",nil,f); self.plot=plot
 self.empty=text(plot,"",0,0,500,true)
 self.note=text(f,"",0,0,700)
 for i=1,5 do self.labels[i]=text(f,"",0,0,80); self.labels[i+5]=text(f,"",0,0,80) end
 for i=1,31 do
  local index=i; local hit=CreateFrame("Frame",nil,plot); hit:EnableMouse(true)
  hit:SetScript("OnEnter",function() C:Tooltip(index,hit) end)
  hit:SetScript("OnLeave",function() if G.globals.GameTooltip then G.globals.GameTooltip:Hide() end end)
  self.hits[i]=hit
 end
 f:SetScript("OnHide",function() if G.globals.GameTooltip then G.globals.GameTooltip:Hide() end end)
 f:Hide()
end
function C:Layout(width,height)
 if not self.frame or (self.parentWidth==width and self.parentHeight==height) then return end
 self.parentWidth=width; self.parentHeight=height; self.cache=nil
 local w,h=width-48,height-228
 place(self.frame,self.parent,24,-174,w,h)
 place(self.title,self.frame,12,-10,w-308,24); place(self.subtitle,self.frame,12,-39,w-24,22)
 place(self.tableButton,self.frame,w-286,-8,132,24); place(self.back,self.frame,w-144,-8,132,24)
 for i,n in ipairs({7,14,31}) do place(self.periods[n],self.frame,12+(i-1)*90,-65,82,24) end
 place(self.unit,self.frame,w-180,-65,168,24)
 place(self.legend,self.frame,12,-99,w-24,20)
 place(self.plot,self.frame,86,-134,w-110,h-200)
 place(self.note,self.frame,12,-h+31,w-24,22)
 place(self.empty,self.plot,12,-self.plot:GetHeight()/2+12,self.plot:GetWidth()-24,36)
end
function C:Region(file)
 self.used=self.used+1
 local t=self.textures[self.used]
 if not t then t=self.plot:CreateTexture(nil,"ARTWORK"); self.textures[self.used]=t end
 if t.goblinomicsChartFile~=file then t:SetTexture(file); t.goblinomicsChartFile=file end
 return t
end
function C:Box(x,y,w,h,color)
 local t=self:Region("Interface\\Buttons\\WHITE8X8"); t:SetTexCoord(0,1,0,1)
 place(t,self.plot,x,-y,math.max(1,w),math.max(1,h)); t:SetVertexColor(color[1],color[2],color[3],color[4] or 1); t:Show()
end
function C:Line(x1,y1,x2,y2)
 -- Sample a horizontal two-texel alpha stripe along the true perpendicular
 -- distance. Native eight-coordinate UVs keep a constant, filtered 2-unit
 -- stroke at every slope, rather than a staircase of filled rectangles.
 if x2<x1 then x1,x2=x2,x1; y1,y2=y2,y1 end
 local dx,dy=x2-x1,y2-y1; local length=math.sqrt(dx*dx+dy*dy)
 if length<0.000001 then self:Box(x1-1,y1-1,2,2,{1,.78,.12,1}); return end
 -- Subdivide only to keep every UV inside the texture's transparent padding.
 local pieces=math.max(1,math.ceil((math.abs(dx*dy)/length+4)/120))
 for i=1,pieces do
  local a=(i-1)/pieces; local b=i/pieces
  local ax,ay=x1+dx*a,y1+dy*a; local bx,by=x1+dx*b,y1+dy*b
  -- Adjacent pieces meet without drawing the shared end twice.
  local left=math.min(ax,bx)-(i==1 and 2 or 0); local right=math.max(ax,bx)+(i==pieces and 2 or 0)
  if math.abs(dx)<0.000001 then left=ax-2; right=ax+2 end
  local top=math.min(ay,by)-2; local bottom=math.max(ay,by)+2
  local function v(x,y) return .5+(dy*(x-x1)-dx*(y-y1))/(length*256) end
  local t=self:Region("Interface\\AddOns\\Goblinomics\\Media\\ChartLine")
  place(t,self.plot,left,-top,math.max(1,right-left),math.max(1,bottom-top))
  t:SetTexCoord(0,v(left,top),0,v(left,bottom),1,v(right,top),1,v(right,bottom))
  t:SetVertexColor(1,.78,.12,1); t:Show()
 end
end
function C:Money(value)
 if not G:IsFinite(value) then return G:Text("UNKNOWN_VALUE") end
 if value>0 and value<1 then return string.format("~%.6fc",value) end
 return G.MarketUI:Money(value,true)
end
function C:Tooltip(index,owner)
 local cell=self.model and self.model.cells[index]; local tip=G.globals.GameTooltip
 if not cell or not tip then return end
 tip:SetOwner(owner,"ANCHOR_RIGHT"); if tip.ClearLines then tip:ClearLines() end
 tip:AddLine(cell.date or G:Text("CHART_DATE_UNKNOWN"))
 if cell.point then
  tip:AddLine(G:Text("CHART_MEDIAN")..": "..self:Money(cell.value))
  tip:AddLine(G:Text("CHART_RANGE")..": "..self:Money(cell.low).." - "..self:Money(cell.high))
  tip:AddLine(G:Text("CHART_ROWS")..": "..cell.point.count)
  local at=G:IsFinite(cell.point.at) and G.Compat:SafeCall("date","%Y-%m-%d %H:%M",cell.point.at)
  tip:AddLine(G:Text("CHART_OBSERVED")..": "..tostring(at or G:Text("UNKNOWN_VALUE")))
  if cell.point.partial then tip:AddLine(G:Text("CHART_PARTIAL"),1,0.5,0.1) end
  tip:AddLine(G:Text(self.mode=="unit" and "CHART_PER_ITEM" or "CHART_PER_STACK"))
 else tip:AddLine(G:Text("CHART_NO_DAY")) end
 tip:Show()
end
function C:Render()
 if not self.frame or not self.frame:IsShown() then return end
 local e=self.entry
 local now=G.Compat:Epoch(); local anchor=G.Market:Day(now)
 local fromLatest=false
 if not anchor and e and type(e.latest)=="table" then anchor=G.Market:Day(e.latest.at); fromLatest=true end
 local model=self:Model(e,self.span,self.mode,anchor); self.model=model
 self.note:SetText(G.Market.building and G.Market:ProgressText() or (fromLatest and G:Text("CHART_THROUGH_LAST") or string.format(G:Text("CHART_NOTE"),model.observed,model.partial,model.invalid)))
 local w,h=self.plot:GetWidth(),self.plot:GetHeight()
 local signature={tostring(e),tostring(anchor),self.span,self.mode,w,h,tostring(G.Theme.effective),tostring(G.Market.building)}
 for _,cell in ipairs(model.cells) do table.insert(signature,tostring(cell.point)..":"..tostring(cell.value)..":"..tostring(cell.low)..":"..tostring(cell.high)..":"..tostring(cell.point and cell.point.partial)) end
 local key=table.concat(signature,"|"); if self.cache==key then return end; self.cache=key
 self.title:SetText(G:Text("PRICE_GRAPH")..(e and (" - "..e.name) or ""))
 local first=model.cells[1] and model.cells[1].date
 self.subtitle:SetText(e and (G:Text("STACK")..": "..e.quantity.." | "..G:Text(self.mode=="unit" and "CHART_PER_ITEM" or "CHART_PER_STACK")..(first and (" | "..first.." - "..anchor) or "")) or G:Text("SELECT_ITEM"))
 self.unit:SetText(G:Text(self.mode=="unit" and "CHART_PER_ITEM" or "CHART_PER_STACK"))
 for n,b in pairs(self.periods) do if n==self.span then b:Disable() else b:Enable() end end
 self.used=0
 local scale=model.ceiling and model.ceiling>=10000 and 10000 or model.ceiling and model.ceiling>=100 and 100 or 1
 local suffix=scale==10000 and "g" or scale==100 and "s" or "c"
 local decimals=model.ceiling and model.ceiling/scale<0.001 and 6 or model.ceiling and model.ceiling/scale<1 and 4 or 2
 for i=1,5 do
  local fraction=(i-1)/4; local y=h*(1-fraction)
  self:Box(0,math.min(h-1,y),w,1,{0.25,0.25,0.25,0.65})
  place(self.labels[i],self.frame,8,-134-y+8,70,20)
  self.labels[i]:SetJustifyH("RIGHT")
  local label=model.observed>0 and string.format("%."..decimals.."f%s",model.ceiling*fraction/scale,suffix) or "-"
  if string.len(label)>11 then label=string.format("%.3g%s",model.ceiling*fraction/scale,suffix) end
  self.labels[i]:SetText(label)
  local index=1+math.floor((self.span-1)*fraction)
  local cell=model.cells[index]; local dateX=3+(w-6)*(index-1)/(self.span-1)
  place(self.labels[i+5],self.frame,86+math.max(0,math.min(w-80,dateX-40)),-144-h,80,20)
  self.labels[i+5]:SetJustifyH(i==1 and "LEFT" or i==5 and "RIGHT" or "CENTER")
  self.labels[i+5]:SetText(cell and cell.date and string.sub(cell.date,6) or "")
 end
 local previous
 for i=1,31 do
  local cell=model.cells[i]; local hit=self.hits[i]
  if cell then
   local x=3+(w-6)*(i-1)/(self.span-1); local half=w/(self.span-1)/2
   place(hit,self.plot,math.max(0,x-half),0,math.min(w,x+half)-math.max(0,x-half),h); hit:Show()
   if cell.value then
    local y=h*(1-cell.value/model.ceiling)
    self:Box(x-1,h*(1-cell.high/model.ceiling),2,math.max(1,h*(cell.high-cell.low)/model.ceiling),{0.25,0.7,0.92,0.85})
    if previous then self:Line(previous.x,previous.y,x,y) end
    local color=cell.point.partial and {1,0.4,0.08,1} or {1,0.82,0.18,1}
    self:Box(x-3,math.min(h-6,math.max(0,y-3)),6,6,color); previous={x=x,y=y}
   else previous=nil end
  else hit:Hide() end
 end
 for i=self.used+1,table.getn(self.textures) do self.textures[i]:Hide() end
 if model.error or model.observed==0 then self.empty:SetText(model.error or G:Text("NO_HISTORY")); self.empty:Show() else self.empty:Hide() end
end
function C:Show(parent,entry)
 if not G.BetaAccess:Require() then return end
 if not self.frame then self:Create(parent) end
 local key=entry and (entry.itemKey.."/stack:"..entry.quantity)
 self.entry=G.Market.scope==G.Market:Scope() and key and G.Market.byKey and G.Market.byKey[key] or nil
 self:Layout(parent:GetWidth(),parent:GetHeight()); self.frame:Show(); self:Render()
end
function C:Hide() if self.frame then self.frame:Hide() end end
