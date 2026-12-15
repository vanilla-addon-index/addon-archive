-- WIM 1.3.12 Forever port. Original assets, defaults, locales and history schema.
local addon, W = ...
WIM_VERSION = '1.3.12-forever.2'
local art = 'Interface\\AddOns\\WIM\\Images\\'
WIM_Windows = {}
local windows = WIM_Windows
local ready, last, focused, count = false, nil, nil, 0
local recent = {}
local events = {CHAT_MSG_WHISPER=1, CHAT_MSG_WHISPER_INFORM=2, CHAT_MSG_AFK=3, CHAT_MSG_DND=3}
local function plain(v) return not (issecretvalue and issecretvalue(v)) end
local function stringOK(v) return plain(v) and type(v)=='string' and v~='' end
W.plain, W.stringOK = plain, stringOK
function W.copy(t) local r={} for k,v in pairs(t) do r[k]=type(v)=='table' and W.copy(v) or v end return r end
function W.merge(t,d) for k,v in pairs(d) do if type(v)=='table' then if type(t[k])~='table' then t[k]=W.copy(v) else W.merge(t[k],v) end elseif type(t[k])~=type(v) then t[k]=v end end end
function W.say(msg) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cffc58affWIM:|r '..msg) end end
function W.call(fn,...) if type(fn)~='function' then return false end return pcall(fn,...) end
function W.filter(text)
 if not WIM_Data.enableFilter then return nil end
 for pattern, action in pairs(WIM_Filters) do if type(pattern)=='string' then local ok, found=pcall(string.find,text:lower(),pattern:lower()); if ok and found then return action end end end
end
function W.resetFilters() WIM_Filters=WIM_Filters or {}; for k in pairs(WIM_Filters) do WIM_Filters[k]=nil end; for _,v in ipairs({'^LVBM','^YOU ARE BEING WATCHED!','^YOU ARE MARKED!','^YOU ARE CURSED!','^YOU HAVE THE PLAGUE!','^YOU ARE BURNING!','^YOU ARE THE BOMB!','VOLATILE INFECTION'}) do WIM_Filters[v]='Ignore' end end
-- Incoming, outgoing and manually opened whispers must share a peer identity.
-- An unqualified name is local; only strip a realm suffix when it is our realm.
local function realmKey(realm) return realm:lower():gsub('%s+', '') end
local function localRealm()
 local ok, realm=W.call(GetNormalizedRealmName)
 if not ok or not stringOK(realm) then ok, realm=W.call(GetRealmName) end
 if ok and stringOK(realm) then return realmKey(realm) end
end
local function normalizeName(name)
 if not stringOK(name) then return end
 name=name:match('^%s*(.-)%s*$'); if name=='' then return end
 local player, realm=name:match('^([^%-]+)%-(.+)$')
 if player and realmKey(realm)==localRealm() then return player end
 return name
end
local function key(name)
 name=normalizeName(name); if not name then return end
 local player,realm=name:match('^([^%-]+)%-(.+)$')
 if player then return player:lower()..'-'..realmKey(realm) end
 return name:lower()
end
W.key=key
-- Keep the original display spelling in SavedVariables while indexing by identity.
function W.historyName(name)
 local normalized=normalizeName(name); if not normalized then return end
 if type(WIM_History[normalized])=='table' then return normalized end
 local id=key(normalized)
 for saved, entries in pairs(WIM_History) do
  if type(entries)=='table' and key(saved)==id then return saved end
 end
 return normalized
end
-- Repair old case/realm splits without dropping repeated legitimate messages.
-- Equal timestamps cannot reveal ordering between legacy buckets; keep each bucket's order.
local function mergeHistory()
 local names, groups, merged={}, {}, {}
 for name, entries in pairs(WIM_History) do
  if key(name) and type(entries)=='table' then names[#names+1]=name else merged[name]=entries end
 end
 table.sort(names, function(a,b) return a<b end)
 for _,name in ipairs(names) do
  local id=key(name); local group=groups[id]
  if not group then group={name=normalizeName(name), entries={}, sources=0}; groups[id]=group end
  group.sources=group.sources+1
  for _,entry in ipairs(WIM_History[name]) do
   group.entries[#group.entries+1]={entry=entry, order=#group.entries+1, stamp=type(entry)=='table' and (tonumber(entry.stamp) or 0) or 0}
  end
 end
 for _,group in pairs(groups) do
  if group.sources>1 then table.sort(group.entries,function(a,b) if a.stamp==b.stamp then return a.order<b.order end return a.stamp<b.stamp end) end
  local entries={}; for _,item in ipairs(group.entries) do entries[#entries+1]=item.entry end
  merged[group.name]=entries
 end
 for name in pairs(WIM_History) do WIM_History[name]=nil end
 for name,entries in pairs(merged) do WIM_History[name]=entries end
end
local function alias(name, short)
 local a=WIM_Data.enableAlias and WIM_Alias[name]
 if WIM_Data.enableAlias and not a then for k,v in pairs(WIM_Alias) do if type(k)=='string' and key(k)==key(name) then a=v; break end end end
 if not a or a=='' then return name end
 if WIM_Data.aliasAsComment then return short and name or name..' - '..a end
 return a
end
function W.button(parent,text,width,fn)
 local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate'); b:SetSize(width or 80,22); b:SetText(text); b:SetScript('OnClick',fn); return b
end
function W.panel(name,w,h)
 local f=CreateFrame('Frame',name,UIParent,'BackdropTemplate'); f:SetSize(w,h); f:SetPoint('CENTER'); f:SetFrameStrata('DIALOG'); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
 f:SetBackdrop({bgFile=art..'WIM_UI_BG',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',tile=true,tileSize=8,edgeSize=14,insets={left=3,right=3,top=3,bottom=3}}); f:SetBackdropColor(.07,.06,.11,.95); f:SetBackdropBorderColor(.55,.45,.72,1)
 f:Hide(); return f
end
function W.heading(f,text)
 local bar=CreateFrame('Frame',nil,f); bar:SetPoint('TOPLEFT',8,-5); bar:SetPoint('TOPRIGHT',-58,-5); bar:SetHeight(25); bar:EnableMouse(true); bar:RegisterForDrag('LeftButton'); bar:SetScript('OnDragStart',function() f:StartMoving() end); bar:SetScript('OnDragStop',function() f:StopMovingOrSizing() end)
 local t=bar:CreateFontString(nil,'OVERLAY','GameFontNormal'); t:SetPoint('LEFT',3,0); t:SetPoint('RIGHT',-3,0); t:SetJustifyH('LEFT'); t:SetText(text)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton'); close:SetPoint('TOPRIGHT',-1,-1); close:SetScript('OnClick',function() f:Hide() end); return t,close
end
function W.edit(parent,width)
 local e=CreateFrame('EditBox',nil,parent,'InputBoxTemplate'); e:SetSize(width or 160,25); e:SetAutoFocus(false); e:SetFontObject(ChatFontNormal or GameFontHighlight); return e
end
function W.escape(f,enable)
 local n=f:GetName(); if not n or not UISpecialFrames then return end
 for i=#UISpecialFrames,1,-1 do if UISpecialFrames[i]==n then table.remove(UISpecialFrames,i) end end
 if enable then table.insert(UISpecialFrames,n) end
end
local function urlLinks(msg)
 local c=WIM_Data.displayColors.webAddress
 local color=string.format('%02x%02x%02x',math.floor(c.r*255),math.floor(c.g*255),math.floor(c.b*255))
 -- Do not wrap existing hyperlinks again (saved history already contains links).
 if msg:find('|H',1,true) then return msg end
 return (msg:gsub('(https?://[^%s|]+)',function(u) return '|Hurl:'..u..'|h|cff'..color..u..'|r|h' end))
end
local function copyURL(url)
 if not W.url then local f=W.panel('WIM_URLCopyForever',480,90); W.heading(f,'Copy URL (Ctrl+C)'); f.edit=W.edit(f,440); f.edit:SetPoint('TOPLEFT',20,-38); f.edit:SetScript('OnEscapePressed',function() f:Hide() end); W.escape(f,true); W.url=f end
 W.url:Show(); W.url.edit:SetText(url); W.url.edit:SetFocus(); W.url.edit:HighlightText()
end
function W.link(frame,link,text,button)
 if not stringOK(link) then return end
 if link:sub(1,4)=='url:' then copyURL(link:sub(5)); return end
 if IsShiftKeyDown() and focused and focused:HasFocus() and stringOK(text) then focused:Insert(text); return end
 if SetItemRef then W.call(SetItemRef,link,text,button,frame) end
end
local function messageFrame(parent)
 local m=CreateFrame('ScrollingMessageFrame',nil,parent); m:SetFont(STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF',12,''); m:SetJustifyH('LEFT'); m:SetFading(false); m:SetMaxLines(1000); m:EnableMouse(true); m:EnableMouseWheel(true); m:SetHyperlinksEnabled(true); m:SetScript('OnHyperlinkClick',W.link)
 m:SetScript('OnMouseWheel',function(self,delta) if delta>0 then if IsShiftKeyDown() then self:PageUp() else self:ScrollUp() end else if IsShiftKeyDown() then self:PageDown() else self:ScrollDown() end end end); return m
end
W.messageFrame=messageFrame
local function rosterInfo(name)
 if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
  local ok,n=W.call(C_FriendList.GetNumFriends); if ok and plain(n) and type(n)=='number' then for i=1,n do local pass,x=W.call(C_FriendList.GetFriendInfoByIndex,i); if pass and plain(x) and type(x)=='table' and stringOK(x.name) and key(x.name)==key(name) then return {level=plain(x.level) and x.level or nil,class=plain(x.className) and x.className or nil,friend=true} end end end
 end
 if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
  local ok,n=W.call(GetNumGuildMembers); if ok and plain(n) and type(n)=='number' then for i=1,n do local pass,nm,_,_,level,class,_,_,_,_,_,token=W.call(GetGuildRosterInfo,i); if pass and stringOK(nm) and (key(nm)==key(name) or key(nm:gsub('%-.*$',''))==key(name)) then return {level=plain(level) and level or nil,class=plain(class) and class or nil,token=plain(token) and token or nil,guild=true} end end end
 end
end
local function classToken(info)
 if not info then return end
 if stringOK(info.token) then return info.token end
 if stringOK(info.class) then for token,name in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do if name==info.class then return token end end; for token,name in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do if name==info.class then return token end end; return info.class:upper() end
end
local function updateInfo(f)
 local settings=WIM_Data.characterInfo; local info=rosterInfo(f.user); local token=classToken(info); local c=settings.show and settings.classColor and token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]; f.title:SetTextColor(c and c.r or 1,c and c.g or .82,c and c.b or .5)
 f.title:SetText((f.gm and '<GM> ' or '')..alias(f.user)); f.classIcon:Hide(); if settings.show and settings.classIcon and token and token:match('^%u+$') and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token] then f.classIcon:SetTexture(art..'class'..token); f.classIcon:Show() end
 local detail=''; if settings.show and settings.details and info then detail=(info.level and tostring(info.level)..' ' or '')..(info.class or '')..(info.guild and ' • Guild' or info.friend and ' • Friend' or '') end; f.details:SetText(detail)
end
local function record(name,from,msg,kind,gm)
 if not WIM_Data.enableHistory then return end
 local h=WIM_Data.historySettings; local info=rosterInfo(name)
 if not (h.recordEveryone or (info and ((h.recordFriends and info.friend) or (h.recordGuild and info.guild)))) then return end
 local saved=W.historyName(name); if not saved then return end; local t=WIM_History[saved]; if type(t)~='table' then t={}; WIM_History[saved]=t end
 t[#t+1]={stamp=time(),date=date(WIM_L_DATE_FORMAT or '%Y-%m-%d'),time=date('%H:%M'),msg=urlLinks(msg),from=from,type=kind,isGM=gm or nil}
 if h.maxMsg.enabled then while #t>math.max(1,h.maxMsg.count) do table.remove(t,1) end end
end
function W.purge()
 local h=WIM_Data.historySettings; for name,t in pairs(WIM_History) do if type(t)=='table' then if h.autoDelete.enabled then local cutoff=time()-86400*h.autoDelete.days; for i=#t,1,-1 do if type(t[i])~='table' or (tonumber(t[i].stamp) or 0)<cutoff then table.remove(t,i) end end end; if h.maxMsg.enabled then while #t>math.max(1,h.maxMsg.count) do table.remove(t,1) end end; if #t==0 then WIM_History[name]=nil end end end
end
local function render(m,msg,from,kind,stamp,gm,historical)
 local d=WIM_Data; local color=historical and (kind==1 and d.historySettings.colorIn or d.historySettings.colorOut) or d.displayColors[kind==1 and 'wispIn' or kind==2 and 'wispOut' or kind==3 and 'sysMsg' or 'errorMsg']
 local prefix=(d.showTimeStamps and (stamp or date('%H:%M'))..' ' or '')
 if kind==1 or kind==2 then prefix=prefix..'['..(gm and '<GM>' or '')..alias(from,true)..']: ' end
 m:AddMessage(prefix..urlLinks(msg),color.r,color.g,color.b)
end
function W.renderHistory(m,name,limit)
 local saved=W.historyName(name); local t=saved and WIM_History[saved]; if type(t)~='table' then return end
 for i=math.max(1,#t-(limit or #t)+1),#t do local e=t[i]; if type(e)=='table' and stringOK(e.msg) and stringOK(e.from) then render(m,e.msg,e.from,e.type or 1,e.time,e.isGM,true) end end
end
local function openBlizzard(text)
 local fn=ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat; if fn then W.call(fn,text,DEFAULT_CHAT_FRAME) end
end
local function send(f)
 local text=f.input:GetText(); if not stringOK(text) or not text:find('%S') then return end
 if text:sub(1,1)=='/' then f.input:ClearFocus(); openBlizzard(text); f.input:SetText(''); return end
 local fn=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage; local ok,result=W.call(fn,text,'WHISPER',nil,f.user)
 if not ok or (plain(result) and result==false) then W.say('Unable to send. Use the default chat while chat is restricted.'); return end
 f.input:AddHistoryLine(text); f.input:SetText(''); if not WIM_Data.keepFocus or (WIM_Data.keepFocusRested and not IsResting()) then f.input:ClearFocus() end
end
local function updateBadge()
 if not W.icon then return end
 local n=0; for _,f in pairs(windows) do n=n+(f.unread or 0) end; W.icon.badge:SetText(n>0 and tostring(n) or ''); W.icon.tex:SetTexture(art..(not WIM_Data.enableWIM and 'miniDisabled' or n>0 and 'miniEnabled' or 'miniOff'))
end
W.updateBadge=updateBadge
local function applyFrame(f)
 local d=WIM_Data; local bottom=d.showShortcutBar and 62 or 36
 f:SetScale(math.max(.5,math.min(2,d.windowSize))); f:SetBackdropColor(.07,.06,.11,d.windowAlpha); f.messages:SetFont(STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF',math.max(8,math.min(30,d.fontSize)),''); f.messages:ClearAllPoints(); f.messages:SetPoint('TOPLEFT',12,-52); f.messages:SetPoint('BOTTOMRIGHT',-15,bottom); f.shortcuts:SetShown(d.showShortcutBar); W.escape(f,d.useEscape); updateInfo(f)
end
function W.apply() for _,f in pairs(windows) do applyFrame(f) end; if W.icon then W.positionIcon(); W.icon:SetShown(WIM_Data.showMiniMap); updateBadge() end end
local function markRead(f) f.unread=0; updateBadge() end
local function newWindow(name)
 count=count+1; local d=WIM_Data; local f=W.panel('WIMForeverConversation'..count,math.max(300,d.winSize.width),math.max(200,d.winSize.height)); f.user=name; f.unread=0; f:SetResizable(true); f:SetResizeBounds(300,200,1000,800)
 local offset=(count-1)%8; local dir=d.winCascade.direction; local dx,dy=0,0; if d.winCascade.enabled then dx=dir:find('left') and -25 or dir:find('right') and 25 or 0; dy=dir:find('up') and 25 or dir:find('down') and -25 or 0 end
 f:ClearAllPoints(); if d.foreverLocation then f:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',d.foreverLocation.x+dx*offset,d.foreverLocation.y+dy*offset) else f:SetPoint('CENTER',UIParent,'CENTER',-100+dx*offset,80+dy*offset) end
 f.title,f.close=W.heading(f,name); f.close:SetScript('OnClick',function() if IsShiftKeyDown() then W.close(f) else f:Hide() end end)
 f.details=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); f.details:SetPoint('TOPLEFT',34,-33); f.classIcon=f:CreateTexture(nil,'ARTWORK'); f.classIcon:SetSize(18,18); f.classIcon:SetPoint('TOPLEFT',12,-31)
 f.messages=messageFrame(f); f.input=W.edit(f); f.input:SetPoint('BOTTOMLEFT',14,8); f.input:SetPoint('BOTTOMRIGHT',-70,8); f.input:SetMaxLetters(255); f.input:SetHistoryLines(30); f.input:SetScript('OnEnterPressed',function() send(f) end); f.input:SetScript('OnEscapePressed',function(self) self:ClearFocus() end); f.input:SetScript('OnTabPressed',function() WIM_ToggleWindow_Toggle() end); f.input:SetScript('OnEditFocusGained',function(self) focused=self end); f.input:SetScript('OnEditFocusLost',function(self) if focused==self then focused=nil end end)
 local sb=W.button(f,'Send',54,function() send(f) end); sb:SetPoint('BOTTOMRIGHT',-14,9)
 f.shortcuts=CreateFrame('Frame',nil,f); f.shortcuts:SetPoint('BOTTOMLEFT',11,35); f.shortcuts:SetPoint('BOTTOMRIGHT',-10,35); f.shortcuts:SetHeight(23)
 local buttons={{'Invite','/invite '},{'Target','/targetexact '},{'Trade','/trade '},{'Inspect','/inspect '},{'Ignore','/ignore '}}
 for i,b in ipairs(buttons) do local label,cmd=b[1],b[2]; local btn=W.button(f.shortcuts,label,49,function() openBlizzard(cmd..f.user) end); btn:SetPoint('LEFT',(i-1)*51,0) end
 local hist=W.button(f,'H',24,function() W.showHistory(f.user) end); hist:SetPoint('TOPRIGHT',-32,-7)
 local grip=CreateFrame('Button',nil,f); grip:SetSize(14,14); grip:SetPoint('BOTTOMRIGHT',-1,1); local gt=grip:CreateTexture(nil,'ARTWORK'); gt:SetAllPoints(); gt:SetTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up'); grip:SetScript('OnMouseDown',function() f:StartSizing('BOTTOMRIGHT') end); grip:SetScript('OnMouseUp',function() f:StopMovingOrSizing(); d.winSize.width=f:GetWidth(); d.winSize.height=f:GetHeight() end)
 f:SetScript('OnShow',function() markRead(f); if d.autoFocus and not InCombatLockdown() then f.input:SetFocus() end end); f:SetScript('OnHide',function() f.input:ClearFocus() end)
 windows[key(name)]=f; recent[#recent+1]=f; applyFrame(f); if d.enableHistory and d.historySettings.popWin.enabled then W.renderHistory(f.messages,name,d.historySettings.popWin.count) end; return f
end
function W.open(name,show)
 name=normalizeName(name); if not name then return end
 local f=windows[key(name)] or newWindow(name); if show then f:Show(); f:Raise(); f.input:SetFocus(); markRead(f); last=f end; return f
end
function W.close(f) f:Hide(); windows[key(f.user)]=nil; for i=#recent,1,-1 do if recent[i]==f then table.remove(recent,i) end end; if last==f then last=nil end; W.escape(f,false); updateBadge(); if W.refreshConversations then W.refreshConversations() end end
function WIM_ShowNewMessages() for _,f in pairs(windows) do if f.unread>0 then f:Show() end end end
function WIM_ShowAll() for _,f in pairs(windows) do f:Show() end end
function WIM_HideAll() for _,f in pairs(windows) do f:Hide() end end
function WIM_ToggleWindow_Toggle() if #recent==0 then return end; local idx=0; for i,f in ipairs(recent) do if f==last then idx=i end end; local f=recent[idx%#recent+1]; W.open(f.user,true) end
function WIM_Bindings_EnableWIM() WIM_Data.enableWIM=not WIM_Data.enableWIM; if not WIM_Data.enableWIM then WIM_HideAll() end; updateBadge(); W.say(WIM_Data.enableWIM and 'Enabled' or 'Disabled') end
local function receive(event,msg,name,_,_,_,flags)
 if not ready or not WIM_Data.enableWIM or not stringOK(msg) or not stringOK(name) then return end
 local kind=events[event]; if not kind or (kind==3 and not WIM_Data.showAFK) or W.filter(msg) then return end
 local id=key(name); if not id then return end; local old=windows[id]; local f=old or W.open(name,false); if not f then return end; last=f; local gm=plain(flags) and flags=='GM'; if gm then f.gm=true; updateInfo(f) end
 local from=kind==2 and UnitName('player') or name; if not stringOK(from) then from='You' end
 if kind==3 then msg=(event=='CHAT_MSG_AFK' and '<AFK> ' or '<DND> ')..msg end
 render(f.messages,msg,from,kind,nil,gm and kind==1,false); if kind==1 or kind==2 then record(f.user,from,msg,kind,gm and kind==1) end
 local d=WIM_Data; local show=(kind==2 and d.popOnSend) or (kind~=2 and ((not old and d.popNew) or (old and d.popUpdate)))
 if show and not (d.popCombat and InCombatLockdown()) then f:Show() end
 if not f:IsShown() and kind~=2 then f.unread=f.unread+1 end
 if kind==1 and d.playSoundWisp then W.call(PlaySoundFile,'Interface\\AddOns\\WIM\\Sounds\\wisp.wav','Master') end
 updateBadge(); if W.refreshConversations then W.refreshConversations() end; if W.history and W.history:IsShown() then W.history.refresh(); if W.key(W.history.selected)==W.key(f.user) then W.history.select(f.user) end end
end
local function filter(_,event,msg,name)
 -- Never suppress a protected whisper: the default chat must remain the fallback.
 if not ready or not WIM_Data.enableWIM or not stringOK(msg) or not key(name) then return false end
 if events[event]==3 and not WIM_Data.showAFK then return false end
 local action=W.filter(msg); if action=='Ignore' then return false elseif action=='Block' then return true end
 return WIM_Data.supressWisps and true or false
end
function W.positionIcon()
 local f=W.icon; if not f then return end; f:ClearAllPoints(); local pos=WIM_Data.miniFreeMoving; if pos.enabled and pos.left~=0 then f:SetPoint('CENTER',UIParent,'BOTTOMLEFT',pos.left,pos.top) else local a=math.rad(WIM_Data.iconPosition); f:SetPoint('CENTER',Minimap,'CENTER',math.cos(a)*(Minimap:GetWidth()/2+4),math.sin(a)*(Minimap:GetHeight()/2+4)) end
end
local function createIcon()
 local f=CreateFrame('Button','WIMForeverMinimap',Minimap); f:SetSize(30,30); f:SetFrameStrata('MEDIUM'); f:EnableMouse(true); f:RegisterForClicks('LeftButtonUp','RightButtonUp'); f:RegisterForDrag('LeftButton'); f.tex=f:CreateTexture(nil,'ARTWORK'); f.tex:SetAllPoints(); f.badge=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall'); f.badge:SetPoint('BOTTOMRIGHT',1,-1); f:SetHighlightTexture('Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight'); W.icon=f
 f:SetScript('OnClick',function(_,button) if button=='RightButton' then W.showOptions() else W.showConversations() end end)
 f:SetScript('OnEnter',function(self) if not WIM_Data.showToolTips then return end; GameTooltip:SetOwner(self,'ANCHOR_LEFT'); GameTooltip:SetText('WIM'); GameTooltip:AddLine('Left-click: conversations'); GameTooltip:AddLine('Right-click: options'); GameTooltip:Show() end); f:SetScript('OnLeave',function() GameTooltip:Hide() end)
 f:SetScript('OnDragStart',function(self) self:SetScript('OnUpdate',function() local x,y=GetCursorPosition(); local s=UIParent:GetEffectiveScale(); x,y=x/s,y/s; local p=WIM_Data.miniFreeMoving; if p.enabled then p.left,p.top=x,y else local mx,my=Minimap:GetCenter(); local ms=Minimap:GetEffectiveScale()/s; WIM_Data.iconPosition=math.deg((math.atan2 or math.atan)(y-my*ms,x-mx*ms)) end; W.positionIcon() end) end); f:SetScript('OnDragStop',function(self) self:SetScript('OnUpdate',nil) end); W.positionIcon(); f:SetShown(WIM_Data.showMiniMap); updateBadge()
end
local function setupHooks()
 local add=ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
 if add then for e in pairs(events) do W.call(add,e,filter) end else W.say('Default chat filtering unavailable; whispers remain in default chat.') end
 if hooksecurefunc and ChatFrameUtil then
  if ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil,'InsertLink',function(text) if focused and focused:HasFocus() and stringOK(text) then focused:Insert(text) end end) end
  -- Observe native whisper actions, never replace protected Blizzard functions.
  if ChatFrameUtil.SendTell then hooksecurefunc(ChatFrameUtil,'SendTell',function(name) if ready and WIM_Data.enableWIM and WIM_Data.hookWispParse and stringOK(name) and not InCombatLockdown() then local f=W.open(name,false); if f then f:Show() end end end) end
 end
end
local eventFrame=CreateFrame('Frame'); eventFrame:RegisterEvent('ADDON_LOADED'); eventFrame:RegisterEvent('PLAYER_LOGIN'); for e in pairs(events) do eventFrame:RegisterEvent(e) end
for _,e in ipairs({'FRIENDLIST_UPDATE','GUILD_ROSTER_UPDATE'}) do W.call(eventFrame.RegisterEvent,eventFrame,e) end
eventFrame:SetScript('OnEvent',function(_,event,...)
 if event=='ADDON_LOADED' then if (...)~=addon then return end; WIM_Data=type(WIM_Data)=='table' and WIM_Data or {}; W.merge(WIM_Data,WIM_Data_DEFAULTS); WIM_Alias=type(WIM_Alias)=='table' and WIM_Alias or {}; WIM_History=type(WIM_History)=='table' and WIM_History or {}; if type(WIM_Filters)~='table' then W.resetFilters() end; WIM_Data.versionLastLoaded=WIM_VERSION; ready=true
 elseif event=='PLAYER_LOGIN' and ready then mergeHistory(); W.purge(); createIcon(); setupHooks(); if C_FriendList and C_FriendList.ShowFriends then W.call(C_FriendList.ShowFriends) end; if C_GuildInfo and C_GuildInfo.GuildRoster and IsInGuild() then W.call(C_GuildInfo.GuildRoster) end
 elseif events[event] then receive(event,...)
 elseif ready then for _,f in pairs(windows) do updateInfo(f) end end
end)
SLASH_WIM1='/wim'; SlashCmdList.WIM=function(msg) msg=msg:match('^%s*(.-)%s*$'); local cmd,rest=msg:match('^(%S+)%s*(.*)$'); if not cmd then W.showOptions() elseif cmd=='history' then W.showHistory(rest~='' and rest or nil) elseif cmd=='open' or cmd=='tell' then if rest~='' then W.open(rest,true) else W.say('/wim open Character Name') end elseif cmd=='reply' then if last then W.open(last.user,true) end elseif cmd=='show' then WIM_ShowAll() elseif cmd=='hide' then WIM_HideAll() elseif cmd=='conversations' then W.showConversations() elseif cmd=='toggle' then WIM_ToggleWindow_Toggle() elseif cmd=='reset' and rest=='filters' then W.resetFilters(); if W.options then W.options:Hide(); W.escape(W.options,false); W.options=nil end; W.say('Filters reset') elseif cmd=='reset' then local function reset(t,d) for k,v in pairs(d) do if type(v)=='table' and type(t[k])=='table' then reset(t[k],v) else t[k]=type(v)=='table' and W.copy(v) or v end end end; reset(WIM_Data,WIM_Data_DEFAULTS); WIM_Data.foreverLocation=nil; if W.options then W.options:Hide(); W.escape(W.options,false); W.options=nil end; W.apply(); W.say('Settings reset; history preserved') elseif cmd=='clear' and rest=='history' then WIM_History={}; W.say('Saved history cleared') elseif cmd=='enable' or cmd=='disable' then if WIM_Data.enableWIM~=(cmd=='enable') then WIM_Bindings_EnableWIM() end else W.say('/wim, /wim open NAME, /wim reply, /wim history, /wim conversations, /wim show, /wim hide, /wim reset, /wim reset filters, /wim clear history') end end
SLASH_WIMDEBUG1='/wimdebug'; SlashCmdList.WIMDEBUG=function() W.say('Version '..WIM_VERSION..'; '..#recent..' conversations; interface '..tostring(select(4,GetBuildInfo()))) end
