-- Bounded, session-only status and an owner-controlled copyable beta report.
local G=Goblinomics
local S={entries={},last={},limit=60,page=0}
G.Status=S
local function text(parent,value,x,y,width)
 local f=parent:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
 f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(width); f:SetJustifyH("LEFT"); f:SetText(value); return f
end
local function button(parent,name,value,x,y,width,fn)
 local b=CreateFrame("Button",name,parent,"UIPanelButtonTemplate2")
 b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetWidth(width); b:SetHeight(22); b:SetText(value); b:SetScript("OnClick",fn); G.Theme:Register(b,"button"); return b
end
function S:Record(source,message)
 if type(message)~="string" or message=="" then return end
 if source~="Auction" and source~="Scan" and source~="Sell" then source="System" end
 message=string.sub(string.gsub(message,"[%c]"," "),1,200)
 if self.last[source]==message then return end
 self.last[source]=message
 table.insert(self.entries,{source=source,message=message,at=G.Auction and G.Auction:Now() or G.Work.elapsed})
 if table.getn(self.entries)>self.limit then table.remove(self.entries,1) end
 self.page=0; self:Refresh()
end
function S:PageText()
 local r=G.Scan.record; if not r then return G:Text("NO_ACTIVE_SCAN") end
 local total="?"
 if r.mode~="shopping" and G:IsFinite(r.reportedTotal) and r.reportedTotal>=0 then total=tostring(math.max(1,math.ceil(r.reportedTotal/G.Auction.pageSize))) end
 return string.format(G:Text("SCAN_PAGE_PROGRESS"),r.passPages or 0,total,r.passRows or 0,r.elapsed or 0,r.retries or 0)
end
function S:Report()
 local p=G.Trading.pending; local now=G.Auction:Now() or 0
 local cancellation=G.Trading.cancelQueue or G.Trading.cancelResult
 local profile=G.Compat:Profile()
 local lines={"Goblinomics "..G.version,"Client "..profile.version.." / build "..profile.build,
  "AH open: "..tostring(G.Scan.opened),"View: "..tostring(G.MarketUI.view),
  "Query: "..tostring(p and p.kind or "none").." / "..tostring(p and p.phase or "idle"),
  "Query wait: "..tostring(p and math.max(0,math.floor(now-p.started)) or 0).."s",
  "Broker: "..tostring(G.Auction.lease or "free"),"Response drain remaining: "..math.ceil(math.max(0,(G.Auction.notBefore or 0)-now)).."s",
  "Last query status: "..tostring(G.Trading.status),"Capture source: "..tostring(G.Trading.captureSource or "none"),
  "Owner list loaded this AH visit: "..tostring(G.Trading.ownerReady==true),
  "Owner requests / update events: "..tostring(G.Trading.ownerRequests or 0).." / "..tostring(G.Trading.ownerEvents or 0),
  "Bidder list event observed this AH visit: "..tostring(G.Trading.bidderReady==true),
  "Bidder page reads / update events: "..tostring(G.Trading.bidderRequests or 0).." / "..tostring(G.Trading.bidderEvents or 0),self:TradeStatus(),
  "Captured buffer / rows / total: "..tostring(G.Trading.kind or "none").." / "..table.getn(G.Trading.rows).." / "..tostring(G.Trading.counts and G.Trading.counts.total or "unknown"),
  "Displayed rows / unknown filters: "..tostring(G.TradeUI.displayCount or 0).." / "..tostring(G.TradeUI.filterUnknown or 0),
  "Scan: "..tostring(G.Scan.state),self:PageText(),self:ScanTiming(),
  "Market: "..tostring(G.Market:ProgressText()),"Market readable / preparing save: "..tostring(G.Market.indexReady==true).." / "..tostring(G.Market.savingHistory==true),
  "Posting: "..tostring(G.Posting.state or "Idle"),
  "Cancellation completed / selected: "..tostring(cancellation and cancellation.completed or 0).." / "..tostring(cancellation and (cancellation.total or table.getn(cancellation.entries)) or 0),
  "Cancellation awaiting / stop requested: "..tostring(G.Trading.cancelQueue and G.Trading.action~=nil or false).." / "..tostring(G.Trading.cancelQueue and G.Trading.cancelQueue.stopRequested==true or false),
  "Last cancellation evidence: "..tostring(G.Trading.lastCancellation or "none"),
  "Posting progress: "..G.Posting:ProgressText(),"Posting initial owner requests this queue: "..tostring(G.Posting.ownerRequests or 0),
  "Last staged-item comparison: "..tostring(G.Posting.lastStageCheck or "none"),
  "Last split bag check: "..tostring(G.Posting.lastSplitSpace or "none"),
  "Component errors: "..G.errors,"Last component error: "..tostring(G.lastError or "none"),
  "Local diagnostic report. No saved databases or chat history. Nothing is sent automatically.","","Session status log:"}
 for _,entry in ipairs(self.entries) do table.insert(lines,string.format("[%.1fs] %s: %s",entry.at or 0,entry.source,entry.message)) end
 return table.concat(lines,"\n")
end
function S:TradeStatus()
 local r=G.Trading.lastTrade
 if not r then return "Last buy/bid this session: none submitted" end
 return "Last buy/bid this session: "..tostring(r.operation).." / "..tostring(r.status).." / "..tostring(r.amount).." copper | client accepted "..tostring(r.clientAccepted==true).." | linked payment "..tostring(G.Trading:AcceptedPayment(r)==true)
end
function S:ScanTiming()
 local r=G.Scan.record
 if not r then return "Scan timing: unavailable" end
 local reply,accepted="unknown","unknown"
 if r.firstEvent and r.firstEvent.count>0 then reply=string.format("%.3fs",r.firstEvent.sum/r.firstEvent.count) end
 if r.latency and r.latency.count>0 then accepted=string.format("%.3fs",r.latency.sum/r.latency.count) end
 local rate=G:IsFinite(r.elapsed) and r.elapsed>0 and string.format("%.1f",(r.pages or 0)/r.elapsed) or "unknown"
 return "Scan timing: "..rate.." pages/s | mean first event "..reply.." | mean accepted page "..accepted.." (attribution uncertain)"
end
function S:Create(parent)
 if self.button then return end
 self.parent=parent
 self.button=button(parent,"GoblinomicsStatusToggle",G:Text("STATUS_LOG"),0,0,120,function()
  S.expanded=not S.expanded; S.report=false; S:Refresh()
 end)
 self.summary=text(parent,"",0,0,600)
 local panel=CreateFrame("Frame","GoblinomicsStatusPanel",parent); self.panel=panel
 panel:SetFrameStrata("FULLSCREEN_DIALOG"); panel:EnableMouse(true); panel:SetHeight(242); G.Theme:Register(panel,"panel")
 self.hint=text(panel,G:Text("STATUS_COPY"),12,-12,700)
 local scroll=CreateFrame("ScrollFrame","GoblinomicsStatusScroll",panel,"UIPanelScrollFrameTemplate"); self.scroll=scroll
 scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",12,-38); scroll:SetHeight(160)
 local body=CreateFrame("EditBox","GoblinomicsStatusText",scroll); self.body=body
 body:SetMultiLine(true); body:SetAutoFocus(false); body:SetFontObject(GameFontHighlightSmall); body:SetMaxLetters(30000)
 body:SetScript("OnEscapePressed",function() body:ClearFocus(); S.expanded=false; S:Refresh() end); scroll:SetScrollChild(body)
 self.older=button(panel,"GoblinomicsStatusOlder",G:Text("PREVIOUS"),12,-207,88,function() S.report=false; S.page=S.page+1; S:Refresh() end)
 self.newer=button(panel,"GoblinomicsStatusNewer",G:Text("NEXT"),108,-207,88,function() S.report=false; S.page=math.max(0,S.page-1); S:Refresh() end)
 self.reportButton=button(panel,"GoblinomicsStatusReport",G:Text("STATUS_REPORT"),210,-207,170,function() S.reportText=S:Report(); S.report=true; S:Refresh() end)
 panel:SetScript("OnHide",function() body:ClearFocus() end)
 panel:Hide(); self:Refresh()
end
function S:Refresh()
 local ok,why=pcall(self.Render,self)
 if not ok and not self.failed then self.failed=true; self.failedReason=tostring(why); G:ReportError("status display",why) end
end
function S:Render()
 if not self.button then return end
 local parent=self.parent; local width=parent:GetWidth()
 self.button:ClearAllPoints(); self.button:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",24,8)
 self.summary:ClearAllPoints(); self.summary:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",154,13); self.summary:SetWidth(math.max(100,width-180)); self.summary:SetHeight(16)
 local message=table.getn(self.entries)>0 and self.entries[table.getn(self.entries)].message or G:Text("STATUS_EMPTY")
 if G.Scan:Active() then message=self:PageText()
 elseif G.Trading.pending then message=G.Trading:WaitText()
 elseif G.Posting.active then message=G.Posting.status end
 self.summary:SetText(message)
 self.button:SetText(G:Text(self.expanded and "STATUS_HIDE" or "STATUS_LOG").." ("..table.getn(self.entries)..")")
 self.panel:ClearAllPoints(); self.panel:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",24,36); self.panel:SetWidth(width-48)
 self.hint:SetWidth(width-78); self.scroll:SetWidth(width-98); self.body:SetWidth(width-110)
 if not self.expanded then self.panel:Hide(); return end
 local maximum=math.max(0,math.ceil(table.getn(self.entries)/8)-1); self.page=math.min(self.page,maximum)
 local lines={}; local value
 if self.report then value=self.reportText or self:Report() else
  local start=math.max(1,table.getn(self.entries)-self.page*8-7)
  for i=start,math.min(table.getn(self.entries),start+7) do
   local entry=self.entries[i]; table.insert(lines,string.format("[%.1fs] %s: %s",entry.at or 0,entry.source,entry.message))
  end
  value=table.getn(lines)>0 and table.concat(lines,"\n") or G:Text("STATUS_EMPTY")
 end
 if value~=self.body:GetText() then
  self.body:SetText(value); local height=20
  for line in string.gfind(value.."\n","(.-)\n") do height=height+14*math.max(1,math.ceil(string.len(line)/math.max(30,math.floor((width-110)/6)))) end
  self.body:SetHeight(math.max(160,height)); if self.scroll.UpdateScrollChildRect then self.scroll:UpdateScrollChildRect() end
 end
 if self.page<maximum then self.older:Enable() else self.older:Disable() end
 if self.page>0 then self.newer:Enable() else self.newer:Disable() end
 self.panel:Show()
end
