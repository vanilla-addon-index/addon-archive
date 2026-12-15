local _, W = ...
local function label(parent,text,x,y)
 local t=parent:CreateFontString(nil,'OVERLAY','GameFontHighlight'); t:SetPoint('TOPLEFT',x,y); t:SetText(text); return t
end
local function place(b,x,y) b:SetPoint('TOPLEFT',x,y); return b end
local function scroll(parent,x,y,w,h)
 local f=CreateFrame('ScrollFrame',nil,parent,'UIPanelScrollFrameTemplate'); f:SetPoint('TOPLEFT',x,y); f:SetSize(w,h); local c=CreateFrame('Frame',nil,f); c:SetSize(w-4,h); f:SetScrollChild(c); return f,c
end
local function check(parent,text,t,k,x,y,fn)
 local b=CreateFrame('CheckButton',nil,parent,'UICheckButtonTemplate'); b:SetPoint('TOPLEFT',x,y); b:SetSize(25,25); local l=label(parent,text,x+30,y-7); b:SetChecked(t[k]); b:SetScript('OnClick',function(self) t[k]=self:GetChecked() and true or false; if fn then fn() end; W.apply() end); return b
end
local function number(parent,text,t,k,x,y,lo,hi,step,fn)
 label(parent,text,x,y-6); local e=W.edit(parent,75); e:SetPoint('TOPLEFT',x+255,y); e:SetText(tostring(t[k])); local function save() local n=tonumber(e:GetText()); if n then t[k]=math.floor(math.max(lo,math.min(hi,n))/step+.5)*step; W.apply(); if fn then fn() end end; e:SetText(tostring(t[k])); e:ClearFocus() end; e:SetScript('OnEnterPressed',save); e:SetScript('OnEscapePressed',function() e:SetText(tostring(t[k])); e:ClearFocus() end); place(W.button(parent,'Apply',58,save),x+338,y); return e
end
local function color(parent,text,t,x,y)
 label(parent,text,x,y-4); local b=W.button(parent,'',55,function() if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then return end; local old={r=t.r,g=t.g,b=t.b}; ColorPickerFrame:SetupColorPickerAndShow({r=t.r,g=t.g,b=t.b,swatchFunc=function() t.r,t.g,t.b=ColorPickerFrame:GetColorRGB(); W.apply() end,cancelFunc=function() t.r,t.g,t.b=old.r,old.g,old.b; W.apply() end}) end); b:SetPoint('TOPLEFT',x+255,y); local tex=b:CreateTexture(nil,'OVERLAY'); tex:SetPoint('TOPLEFT',8,-5); tex:SetPoint('BOTTOMRIGHT',-8,5); tex:SetColorTexture(t.r,t.g,t.b,1); b:SetScript('OnUpdate',function() tex:SetColorTexture(t.r,t.g,t.b,1) end)
end
local function clean(c) for _,child in ipairs({c:GetChildren()}) do child:Hide() end; for _,r in ipairs({c:GetRegions()}) do r:Hide() end end
local function sorted(t) local a={} for k in pairs(t) do if type(k)=='string' then a[#a+1]=k end end; table.sort(a,function(x,y) return x:lower()<y:lower() end); return a end
local function showList(parent,t,selected,onSelect,remove)
 local f,c=scroll(parent,12,-118,445,260); local rows={}; local function redraw()
  local keys=sorted(t); c:SetHeight(math.max(260,#keys*25)); for i=1,math.max(#rows,#keys) do local r=rows[i]; if not r then r=W.button(c,'',420,function(self) if self.key then onSelect(self.key) end end); r:SetPoint('TOPLEFT',0,-(i-1)*25); rows[i]=r end; local k=keys[i]; if k then r.key=k; r:SetText(k..'  :  '..tostring(t[k])); r:Show() else r:Hide() end end
 end; redraw(); return redraw
end
local function newOptions()
 W.optionsSerial=(W.optionsSerial or 0)+1; local f=W.panel('WIM_OptionsForever'..W.optionsSerial,510,490); W.heading(f,'WIM Options'); W.escape(f,true); f.pages={}; local tabNames={'General','Windows','Aliases','Filters','History'}
 for i,n in ipairs(tabNames) do local b=W.button(f,n,94,function() for _,p in pairs(f.pages) do p:Hide() end; f.pages[n]:Show(); f.active=n end); b:SetPoint('TOPLEFT',10+(i-1)*97,-34); local p=CreateFrame('Frame',nil,f); p:SetPoint('TOPLEFT',9,-62); p:SetPoint('BOTTOMRIGHT',-9,8); p:Hide(); f.pages[n]=p end
 local d=WIM_Data; local p=f.pages.General
 local items={{'enableWIM',WIM_L_ENABLEWIM},{'supressWisps',WIM_L_SUPRESSWHISPFROMDEFCHAT},{'popNew',WIM_L_POPUPWINDOWWHENRECEIVINGNEWWHISP},{'popUpdate',WIM_L_POPUPWINDOWWHENRECEIVINGREPLIES},{'popOnSend',WIM_L_POPUPWINDOWWHENSENDINGWHISP},{'popCombat',WIM_L_DISABLEPOPUPSINCOMBAT},{'autoFocus',WIM_L_HISTORYAUTOFOCUS},{'keepFocus',WIM_L_HISTORYFOCUSSENDMESS},{'keepFocusRested',WIM_L_HISTORYFOCUSONLYCITY},{'playSoundWisp',WIM_L_PLAYSOUND},{'showAFK',WIM_L_AFKANDDNDMESS},{'showToolTips',WIM_L_SHOWTOOLTIPS},{'hookWispParse','Open WIM on native whisper actions'},{'sortAlpha',WIM_L_SORTCONV},{'showMiniMap',WIM_L_SHOWMINIMAPICON}}
 for i,a in ipairs(items) do check(p,a[2] or a[1],d,a[1],10,-(i-1)*25,function() if not d.enableWIM then WIM_HideAll() end end) end
 p=f.pages.Windows; local sf,c=scroll(p,6,-2,462,404); c:SetHeight(680)
 local wi={{'showTimeStamps',WIM_L_SHOWTIMESTAMPS},{'showShortcutBar',WIM_L_SHOWSHORTCUTBAR},{'useEscape',WIM_L_ESCTOCLOSEWINDOWS}}
 for i,a in ipairs(wi) do check(c,a[2],d,a[1],6,-(i-1)*25) end
 check(c,WIM_L_SHOWCHARINFO,d.characterInfo,'show',6,-75); check(c,WIM_L_CLASSICONS,d.characterInfo,'classIcon',25,-100); check(c,WIM_L_CLASSCOLORS,d.characterInfo,'classColor',25,-125); check(c,WIM_L_CHARDETAILS,d.characterInfo,'details',25,-150); check(c,WIM_L_FREEMOVING,d.miniFreeMoving,'enabled',6,-175); check(c,'Cascade windows',d.winCascade,'enabled',6,-200)
 label(c,'Cascade direction',6,-231); local dirs={'downright','downleft','upright','upleft','up','down','left','right'}; local cycle=W.button(c,d.winCascade.direction,110,function(self) local idx=1; for i,v in ipairs(dirs) do if v==d.winCascade.direction then idx=i end end; d.winCascade.direction=dirs[idx%#dirs+1]; self:SetText(d.winCascade.direction) end); cycle:SetPoint('TOPLEFT',261,-225)
 number(c,'Font size',d,'fontSize',6,-254,8,30,1); number(c,'Window scale',d,'windowSize',6,-285,.5,2,.05); number(c,'Background opacity (0–1)',d,'windowAlpha',6,-316,0,1,.05); number(c,'Default width',d.winSize,'width',6,-347,300,1000,1); number(c,'Default height',d.winSize,'height',6,-378,200,800,1)
 place(W.button(c,'Use current window location',215,function() for _,f in pairs(WIM_Windows) do if f:IsShown() and f:GetLeft() and f:GetTop() then local scale=f:GetEffectiveScale()/UIParent:GetEffectiveScale(); d.foreverLocation={x=f:GetLeft()*scale,y=f:GetTop()*scale}; W.say('Default window location saved'); return end end; W.say('Open a conversation first') end),6,-411)
 local cs={{'wispIn',WIM_L_INCOMWHISP},{'wispOut',WIM_L_OUTGOMWHISP},{'sysMsg',WIM_L_SYSMESS},{'errorMsg',WIM_L_ERRORMESS},{'webAddress',WIM_L_WEBADDRESSLINK}}; for i,a in ipairs(cs) do color(c,a[2],d.displayColors[a[1]],6,-445-(i-1)*30) end
 p=f.pages.Aliases; check(p,WIM_L_ALIASING,d,'enableAlias',10,0); check(p,WIM_L_SHOWASCOMMENT,d,'aliasAsComment',10,-25); label(p,'Character name',12,-55); label(p,'Alias',220,-55); local name=W.edit(p,195); name:SetPoint('TOPLEFT',12,-73); local value=W.edit(p,195); value:SetPoint('TOPLEFT',220,-73); local redraw; redraw=showList(p,WIM_Alias,nil,function(k) name:SetText(k); value:SetText(WIM_Alias[k]) end); place(W.button(p,'Save',95,function() local k,v=name:GetText(),value:GetText(); if k~='' and v~='' then WIM_Alias[k]=v; redraw(); W.apply() end end),12,-385); place(W.button(p,'Remove',95,function() WIM_Alias[name:GetText()]=nil; redraw(); W.apply() end),115,-385)
 p=f.pages.Filters; check(p,WIM_L_ENABLEFILTER,d,'enableFilter',10,0); label(p,'Lua pattern / keyword',12,-42); local pat=W.edit(p,250); pat:SetPoint('TOPLEFT',12,-62); local action='Ignore'; local mode=W.button(p,action,105,function(self) action=action=='Ignore' and 'Block' or 'Ignore'; self:SetText(action) end); mode:SetPoint('TOPLEFT',278,-62); local draw; draw=showList(p,WIM_Filters,nil,function(k) pat:SetText(k); action=WIM_Filters[k]; mode:SetText(action) end); place(W.button(p,'Save',90,function() local v=pat:GetText(); if v~='' and pcall(string.find,'',v) then WIM_Filters[v]=action; draw() else W.say('Invalid or empty Lua pattern') end end),12,-385); place(W.button(p,'Remove',90,function() WIM_Filters[pat:GetText()]=nil; draw() end),110,-385)
 p=f.pages.History; local h=d.historySettings; check(p,WIM_L_ENABLEHISTORY,d,'enableHistory',10,0); check(p,WIM_L_RECEVERYONE,h,'recordEveryone',10,-26); check(p,WIM_L_RECFRIENDS,h,'recordFriends',10,-52); check(p,WIM_L_RECGUILD,h,'recordGuild',10,-78); check(p,WIM_L_SHOWHISTORYINMESS,h.popWin,'enabled',10,-104); number(p,'Messages loaded',h.popWin,'count',10,-132,1,1000,1); check(p,WIM_L_SETMAXMESSPERUSER,h.maxMsg,'enabled',10,-164); number(p,'Maximum messages',h.maxMsg,'count',10,-192,1,10000,1); check(p,WIM_L_DELMESSOLDERTHAN,h.autoDelete,'enabled',10,-224); number(p,'Retention (days)',h.autoDelete,'days',10,-252,1,3650,1); color(p,WIM_L_INCOMMESS,h.colorIn,10,-286); color(p,WIM_L_OUTGOMMESS,h.colorOut,10,-316); place(W.button(p,'View history',140,function() W.showHistory() end),10,-353); place(W.button(p,'Purge expired',140,function() W.purge(); W.say('History retention applied') end),160,-353)
 f.pages.General:Show(); f.active='General'; return f
end
function W.showOptions() if not W.options then W.options=newOptions() end; W.options:Show(); W.options:Raise() end
local function listRows(parent,child,rows,keys,callback)
 child:SetHeight(math.max(1,#keys*26)); for i=1,math.max(#rows,#keys) do local b=rows[i]; if not b then b=W.button(child,'',parent:GetWidth()-10,function(self) callback(self.key) end); b:SetPoint('TOPLEFT',1,-(i-1)*26); rows[i]=b end; local entry=keys[i]; if entry then b.key=entry[1]; b:SetText(entry[2]); b:Show() else b:Hide() end end
end
local function newHistory()
 local f=W.panel('WIM_HistoryFrame',700,440); W.heading(f,'WIM History'); W.escape(f,true); local sf,c=scroll(f,12,-66,195,325); f.rows={}; f.search=W.edit(f,190); f.search:SetPoint('TOPLEFT',12,-37); f.messages=W.messageFrame(f); f.messages:SetPoint('TOPLEFT',236,-40); f.messages:SetPoint('BOTTOMRIGHT',-15,45); f.messages:SetMaxLines(10000)
 f.select=function(name) f.selected=W.historyName(name); f.messages:Clear(); W.renderHistory(f.messages,f.selected); f.messages:ScrollToBottom() end
 f.refresh=function() local keys={}; local q=f.search:GetText():lower(); for _,n in ipairs(sorted(WIM_History)) do if type(WIM_History[n])=='table' and n:lower():find(q,1,true) then keys[#keys+1]={n,n..' ('..#WIM_History[n]..')'} end end; listRows(sf,c,f.rows,keys,f.select) end
 f.search:SetScript('OnTextChanged',f.refresh); place(W.button(f,'Open conversation',150,function() if f.selected then W.open(f.selected,true) end end),235,-405); place(W.button(f,'Delete selected',125,function() if f.selected then WIM_History[f.selected]=nil; f.selected=nil; f.messages:Clear(); f.refresh() end end),395,-405); f:SetScript('OnShow',f.refresh); return f
end
function W.showHistory(name) if not W.history then W.history=newHistory() end; W.history:Show(); W.history:Raise(); W.history.refresh(); if name then W.history.select(name) end end
-- Binding remains compatible with original name, even before the viewer exists.
function WIM_ShowHistory() W.showHistory() end
local function newConversations()
 local f=W.panel('WIM_ConversationsForever',310,375); W.heading(f,'WIM Conversations'); W.escape(f,true); local sf,c=scroll(f,12,-76,265,250); f.rows={}; f.new=W.edit(f,180); f.new:SetPoint('TOPLEFT',14,-38); local function open() local s=f.new:GetText(); if s~='' then W.open(s,true); f.new:SetText(''); f.new:ClearFocus(); W.refreshConversations() end end; f.new:SetScript('OnEnterPressed',open); place(W.button(f,'Open',70,open),207,-38)
 f.refresh=function() local keys={}; for _,v in pairs(WIM_Windows) do keys[#keys+1]={v.user,v.user..(v.unread>0 and ' ('..v.unread..')' or '')} end; table.sort(keys,function(a,b) if not WIM_Data.sortAlpha then local aa,bb=WIM_Windows[W.key(a[1])],WIM_Windows[W.key(b[1])]; if aa.unread~=bb.unread then return aa.unread>bb.unread end end; return a[1]:lower()<b[1]:lower() end); listRows(sf,c,f.rows,keys,function(n) W.open(n,true); f.refresh() end) end
 place(W.button(f,'Show all',85,WIM_ShowAll),12,-340); place(W.button(f,'Hide all',85,WIM_HideAll),105,-340); place(W.button(f,'History',85,function() W.showHistory() end),198,-340); return f
end
function W.refreshConversations() if W.conversations and W.conversations:IsShown() then W.conversations.refresh() end end
function W.showConversations() if not W.conversations then W.conversations=newConversations() end; local f=W.conversations; if f:IsShown() then f:Hide() else f:Show(); f:Raise(); f.refresh() end end
