local root=(arg[1] or '.')..'/'
local now,auras,calls,env,frames,vcb,keys,shift,ctrl,cursorX,cursorY,enchants,over,cancels,unbuffed

local function Values(a,last,first)
 first=first or 1
 if first<=last then return a[first],Values(a,last,first+1)end
end

local function Aura(id,name,options)
 local a={name,name..'Icon',1,nil,60,160,'player',false,nil,id and id+1000,false,nil,nil,nil,nil,id}
 for key,value in pairs(options or {})do a[key]=value end
 return a
end

local function New(before)
 now,auras,calls,frames,vcb,keys,shift,ctrl,cursorX,cursorY=100,{HELPFUL={},HARMFUL={}},{slots=0,instances=0},{},false,false,false,false,100,200
 enchants,over,cancels,unbuffed={},nil,{},{}
 env=setmetatable({},{__index=getfenv(0)});env._G=env
 local M={}
 local function object(kind,name,parent)
  local f=setmetatable({kind=kind,name=name,parent=parent,scripts={},events={},shown=true,width=30,height=30,level=1,points={},alpha=1},
   {__index=function(_,key)return M[key] or (string.find(key,'^[A-Z]%l+[A-Z]?') and key~='ShaguTweaks_border' and function()end or nil)end})
  table.insert(frames,f);if name then env[name]=f end;return f
 end
 function M:SetScript(k,v)self.scripts[k]=v end
 function M:GetScript(k)return self.scripts[k]end
 function M:RegisterEvent(k)self.events[k]=true end
 function M:UnregisterAllEvents()self.events={}end
 function M:Show()self.shown=true end
 function M:Hide()self.shown=false end
 function M:IsShown()return self.shown end
 function M:ClearAllPoints()self.points={}end
 function M:SetPoint(p,rel,rp,x,y)self.anchors=(self.anchors or 0)+1;table.insert(self.points,{p,rel,rp,x or 0,y or 0})end
 function M:SetWidth(v)self.width=v end
 function M:SetHeight(v)self.height=v end
 function M:GetWidth()return self.width end
 function M:GetScale()return self.scale or 1 end
 function M:GetEffectiveScale()return 1 end
 function M:GetFrameLevel()return self.level end
 function M:SetFrameLevel(v)self.level=v end
 function M:SetDesaturated(v)self.gray=v end
 function M:SetAlpha(v)self.alpha=v end
 function M:SetText(v)self.text=v end
 function M:GetText()return self.text or '' end
 function M:GetParent()return self.parent end
 function M:Enable()self.enabled=true end
 function M:Disable()self.enabled=false end
 function M:SetTexture(v)self.texture=v end
 function M:SetFont(_,v)self.font=v end
 function M:SetTextColor(r,g,b)self.color={r,g,b}end
 function M:SetVertexColor(r,g,b)self.color={r,g,b}end
 function M:SetBackdropBorderColor(r,g,b)self.color={r,g,b}end
 function M:CreateTexture(name)return object('Texture',name)end
 function M:CreateFontString()return object('FontString')end
 function M:SetCooldown(start,duration)self.start,self.duration=start,duration;self:Show()end
 function M:Clear()self:Hide()end
 function M:SetOwner(v)self.owner=v;self:Show()end
 function M:IsOwned(v)return self.owner==v end
 function M:ClearLines()self.lines={}end
 function M:AddLine(v)table.insert(self.lines,v)end
 function M:SetUnitAura(_,index,filter)self.tip={index,filter}end
 function M:SetUnitAuraByAuraInstanceID(_,id,filter)self.tip={id,filter,true}end
 function M:SetInventoryItem(_,slot)self.tip={slot}end
 env.CreateFrame=function(kind,name,parent)return object(kind,name,parent)end
 for _,name in ipairs({'UIParent','GameTooltip','BuffFrame','TemporaryEnchantFrame','MinimapCluster','BuffButton0','BuffButton1'})do
  object('Frame',name).events.PLAYER_AURAS_CHANGED=true
 end
 env.MinimapCluster.width=192
 env.GetTime=function()return now end
 env.IsAddOnLoaded=function(name)return vcb and name=='VCB'end
 env.MouseIsOver=function(frame)return over==frame end
 env.UnitName=function(unit)return env.units[unit] and env.units[unit][1] or ({player='Me',party1='Priest',party2='Mage',party3='Faraway'})[unit]end
 env.units,env.book={},{}
 env.UnitClass=function(unit)return 'Class',env.units[unit] and env.units[unit][2] or 'PRIEST'end
 env.UnitLevel=function(unit)return env.units[unit] and env.units[unit][3] or 60 end
 env.UnitIsUnit=function(a,b)return env.UnitName(a)==env.UnitName(b)end
 env.UnitInParty=function(unit)return unit=='raid2'end
 env.BOOKTYPE_SPELL='spell';env.GetSpellName=function(index)return env.book[index]end
 env.RAID_CLASS_COLORS={PRIEST={r=1,g=1,b=1}}
 env.UnitIsConnected=function()return true end
 env.UnitIsVisible=function(unit)return unit~='party3'end
 env.dead,env.whispers={},{}
 env.UnitIsDeadOrGhost=function(unit)return env.dead[env.UnitName(unit)]end
 env.SendChatMessage=function(text,kind,_,name)assert((kind=='WHISPER')==(name~=nil));table.insert(env.whispers,(name or kind)..': '..text)end
 env.UnitNameFromGUID=function(guid)return guid end
 env.MenuUtil={CreateContextMenu=function(_,build)
  local menu={shown=true,items={}};function menu:IsShown()return self.shown end
  function menu:CreateTitle(text)self.title=text end
  function menu:CreateButton(text,run)self.items[text]=run;table.insert(self.items,text)end
  build(nil,menu);env.menu=menu;return menu
 end}
 env.GetNumRaidMembers=function()return env.raid or 0 end
 env.GetNumPartyMembers=function()return env.party or 0 end
 env.GetCursorPosition=function()return cursorX,cursorY end
 env.GetWeaponEnchantInfo=function()return Values(enchants,6)end
 env.GetInventoryItemTexture=function(_,slot)return 'Weapon'..slot end
 env.GetInventoryItemQuality=function(_,slot)return slot==16 and 4 or 2 end
 env.GetItemQualityColor=function(quality)return quality/10,0,0 end
 env.DebuffTypeColor={none={r=.8,g=0,b=0},Magic={r=0,g=.5,b=1}}
 env.UISpecialFrames={}
 env.FauxScrollFrame_GetOffset=function(f)return f.offset or 0 end
 env.FauxScrollFrame_Update=function(f,count,visible)f.offset=math.max(0,math.min(f.offset or 0,count-visible))end
 env.FauxScrollFrame_OnVerticalScroll=function(_,update)update()end
 env.SlashCmdList,env.messages={},{}
 env.DEFAULT_CHAT_FRAME={AddMessage=function(_,text)table.insert(env.messages,text)end}
 env.links,env.timers={},{}
 env.C_Timer={After=function(wait,run)assert(wait==3);table.insert(env.timers,run)end}
 env.C_Spell={GetSpellLink=function(id)return env.links[id]end,GetSpellTexture=function(id)return 'Spell'..id end,CancelSpellByID=function(id)table.insert(cancels,id)end}
 local slotMap={}
 env.C_UnitAuras={
  GetAuraSlots=function(unit,filter,max,_,buf)
   assert(unit=='player');calls.slots=calls.slots+1
   local n=math.min(max,table.getn(auras[filter]))
   for i=1,n do buf[i]=calls.slots*1000+i;slotMap[buf[i]]=auras[filter][i]end
   return nil,n
  end,
  UnitAuraBySlot=function(_,slot)local a=assert(slotMap[slot]);return Values(a,16)end,
  GetAuraDataByAuraInstanceID=function(_,id,buf)
   calls.instances=calls.instances+1
   for _,list in pairs(auras)do for _,a in ipairs(list)do if a[16]==id then
    buf.icon,buf.applications,buf.dispelName,buf.duration,buf.expirationTime=a[2],a[3],a[4],a[5],a[6]
    buf.sourceUnit,buf.spellId,buf.sourceGUID=a[7],a[10],a.guid
    return buf
   end end end
  end,
  GetAuraDataByIndex=function(_,index,filter)local a=auras[filter][index];return a and {sourceUnit=a[7]}end,
  GetAuraDataBySpellName=function(unit,name,filter)if filter=='HELPFUL|CANCELABLE'then return name~='Permanent' and {} or nil end;return unbuffed[unit]==name and {} or nil end,
 }
 local mods={}
 env.ShaguTweaks={mods=mods,T=setmetatable({},{__index=function(_,k)return k end}),
  API={AreMoveModifiersDown=function()return keys end,IsShiftKeyDown=function()return shift end,IsControlKeyDown=function()return ctrl end,
   RegisterUnitEvent=function(f,name,unit)f.events[name]=unit end},
  GetGlobalEnv=function()return env end,
  AddBorder=function(frame)frame.ShaguTweaks_border=frame.ShaguTweaks_border or object('Frame');return frame.ShaguTweaks_border end}
 function env.ShaguTweaks:register(m)assert(not mods[m.title],m.title);mods[m.title]=m;return m end
 for _,file in ipairs({'mods/aura-common.lua','mods/unitframes-player-auras.lua','mods/unitframes-player-auras-lists.lua','mods/unitframes-player-auras-requests.lua','mods/unitframes-player-auras-list-window.lua'})do
  local fn=assert(loadfile(root..file));setfenv(fn,env);fn()
 end
 local config={overwrites={}}
 env.ShaguTweaks_config=config
 if before then before(config)end
 for title,mod in pairs(mods)do
  if not mod.slider and not mod.state and config[title]==nil then config[title]=mod.enabled and 1 or 0 end
 end
 return config
end

local driver
local function Frame(elapsed)
 local update=driver.scripts.OnUpdate
 if update then env.arg1=elapsed or .01;update()end
end
local function Enable()
 env.ShaguTweaks.mods['Player Auras']:enable()
 for _,f in ipairs(frames)do if f.events.UNIT_AURA_DELTA then driver=f end end
 Frame()
end
local function Fire(event,a,b)assert(driver.events[event]);env.event,env.arg1,env.arg2=event,a,b;driver.scripts.OnEvent()end
local function Rescan()Fire('UNIT_AURA_DELTA','player',{isFullUpdate=true});Frame()end
local function Script(button,name,a)env.this,env.arg1=button,a;button.scripts[name]()end
local function Buff(i)return env['ShaguTweaksPlayerBuff'..i]end
local function Debuff(i)return env['ShaguTweaksPlayerDebuff'..i]end
local function Weapon(i)return env['ShaguTweaksPlayerWeapon'..i]end
local function Folded(i)return env['ShaguTweaksPlayerConsolidated'..i]end
local function At(button,x,y)local p=button.points[1];return table.getn(button.points)==1 and p[4]==x and p[5]==y end
local function GroupAt(button,x,y)return At(button.points[1][2],x,y)end
local function Set(config,key,value)config.overwrites['playerauras.'..key]=value end
local function Preview(config)env.ShaguTweaks.PreviewSettings(config);Frame()end
local function Many(list,count,prefix)for i=1,count do list[i]=Aura(i+(prefix=='D' and 100 or 0),prefix..i)end end

local config=New();Enable()
assert(not env.BuffFrame.shown and not env.TemporaryEnchantFrame.shown and not env.BuffButton1.shown)
assert(not next(env.BuffFrame.events) and not next(env.BuffButton1.events) and env.ShaguTweaks.PlayerAuras.active)
assert(not driver.scripts.OnUpdate and not Buff(1).shown and not Weapon(1).shown)

config=New();Many(auras.HELPFUL,10,'B');Many(auras.HARMFUL,2,'D');Enable()
assert(At(Buff(1),0,0) and At(Buff(2),-35,0) and At(Buff(8),-245,0) and At(Buff(9),0,-47) and not Buff(11).shown)
assert(GroupAt(Buff(1),-205,-13) and GroupAt(Debuff(1),-205,-107),'debuffs follow two rows of buffs')
assert(Buff(1).timer.text=='1m' and Buff(1).timer.color[2]==.82 and Buff(1).icon.texture=='B1Icon')
assert(Debuff(1).border.shown and Debuff(1).border.color[1]==.8 and not Buff(1).border.shown)
local writes=Buff(9).anchors;Rescan();assert(Buff(9).anchors==writes)
config['Player Auras Grow Right'],config['Player Auras Countdown Inside']=1,1
Set(config,'buffsPerRow',1);Set(config,'buffSize',20);Set(config,'spacing',2);Preview(config)
assert(At(Buff(3),0,-44) and Buff(3).points[1][1]=='TOPLEFT' and Buff(3).width==20 and Buff(3).timer.points[1][1]=='CENTER')
Set(config,'debuffsPerRow',2);Preview(config);assert(At(Debuff(2),32,0))
env.MinimapCluster.scale=1.5;Rescan();assert(GroupAt(Buff(1),-301,-13),'an enlarged minimap pushes the default position')

config=New();auras.HELPFUL={Aura(1,'A'),Aura(2,'B',{[5]=0,[6]=0})};Enable()
calls.slots=0;auras.HELPFUL[1][3],auras.HELPFUL[1][6]=3,145
Fire('UNIT_AURA_DELTA','player',{updatedAuraInstanceIDs={1}});Frame()
assert(calls.slots==0 and Buff(1).timer.text=='45' and Buff(1).count.text==3)
Fire('UNIT_AURA_DELTA','player',{updatedAuraInstanceIDs={9}});Frame();assert(calls.slots==2)
now=120;Frame(.2);assert(Buff(1).flashing and Buff(1).timer.text=='25' and Buff(1).timer.color[2]==.82)
now=120.75;Frame(.01);assert(math.abs(Buff(1).alpha-1)<.001);now=121.5;Frame(.01);assert(math.abs(Buff(1).alpha-.3)<.001)
now=136;Frame(.2);assert(Buff(1).timer.color[2]==.1)
config['Player Auras Flash']=0;Preview(config);assert(Buff(1).alpha==1 and not Buff(1).flashing)
now=146;Frame(.2);assert(not Buff(1).timer.shown and not driver.scripts.OnUpdate)
auras.HELPFUL={};Fire('UNIT_AURA_DELTA','player',{removedAuraInstanceIDs={1,2}});Frame();assert(not Buff(1).shown)

config=New();auras.HELPFUL={Aura(1,'A')};config['Player Auras Cooldown Sweeps']=1;Enable()
assert(Buff(1).sweep.start==100 and Buff(1).sweep.duration==60)
config['Player Auras Cooldown Sweeps']=0;Preview(config);assert(not Buff(1).sweep.shown)

config=New();auras.HELPFUL={Aura(1,'A',{[6]=190})};config['Player Auras Cooldown Sweeps']=1;Enable()
assert(Buff(1).sweep.start==100 and Buff(1).sweep.duration==90,'an extended aura sweeps from now')
keys=true;Script(Buff(1),'OnDragStart');cursorX=90
local moved,resolved=Buff(1).sweep,0
moved.GetParent=function()return Buff(1)end
moved.GetLeft=function()resolved=resolved+1;assert(GroupAt(Buff(1),-215,-13))end
Script(moved,'OnUpdate');assert(resolved==1,'a sweep lays out the move before it draws')
auras.HELPFUL[2]=Aura(2,'B');Rescan();assert(Buff(2).sweep.scripts.OnUpdate and moved.start==100)
Script(Buff(1),'OnDragStop');assert(not moved.scripts.OnUpdate and not Buff(2).sweep.scripts.OnUpdate)

config=New();auras.HELPFUL={Aura(1,'A')};enchants={1,90000,5,1,0,0};Enable()
assert(Weapon(1).shown and Weapon(2).shown and Weapon(1).icon.texture=='Weapon16' and Weapon(1).count.text==5)
assert(Weapon(1).timer.text=='2m' and not Weapon(2).timer.shown and Weapon(1).ShaguTweaks_border.color[1]==.4)
assert(Weapon(1).points[1][2]==Buff(1).points[1][2] and At(Weapon(2),-35,0) and At(Buff(1),-70,0))
enchants={nil,nil,nil,1,60000,0};Fire('WEAPON_ENCHANT_CHANGED');Frame()
assert(Weapon(1).icon.texture=='Weapon17' and not Weapon(2).shown and At(Buff(1),-35,0))
Script(Weapon(1),'OnEnter');assert(env.GameTooltip.tip[1]==17)
Script(Weapon(1),'OnClick');assert(table.getn(cancels)==0)
config['Player Weapon Enchants in Buff Row']=0;Set(config,'weaponSize',40);Preview(config)
assert(At(Buff(1),0,0) and Weapon(1).width==40 and GroupAt(Weapon(1),-205,-107))

New();auras.HARMFUL={Aura(1,'A',{[4]='Magic'})};Enable()
env.ShaguTweaks.AddBorder(Debuff(1));Rescan()
assert(Debuff(1).ShaguTweaks_border.color[2]==.5 and Debuff(1).ShaguTweaks_border.stPreserveRarityColor and not Debuff(1).border.shown)

New();auras.HELPFUL={Aura(1,'Mark of the Wild',{[7]='party1'}),Aura(nil,'NoID')}
env.ShaguTweaks_config['Player Buffs Consolidate']=0;Enable()
Script(Buff(1),'OnEnter');local tip=env.GameTooltip
assert(tip.tip[1]==1 and tip.tip[3] and tip.lines[1]=='Caster: Priest' and table.getn(tip.lines)==1)
env.party=3;unbuffed.party1='Gift of the Wild';shift=true;Fire('MODIFIER_STATE_CHANGED')
assert(tip.lines[2]=='Missing on:' and tip.lines[3]=='|cffffffffMage|r','group versions count and members out of sight do not')
unbuffed.party2='Mark of the Wild';Fire('MODIFIER_STATE_CHANGED');assert(table.getn(tip.lines)==1)
shift=false;Script(Buff(1),'OnLeave');assert(not tip.shown)
Script(Buff(2),'OnEnter');assert(tip.tip[1]==2 and not tip.tip[3])
auras.HELPFUL={};Rescan();assert(not tip.shown)
auras.HELPFUL={Aura(1,'A')};Rescan();Script(Buff(1),'OnClick','RightButton');assert(cancels[1]==1001)

config=New();auras.HELPFUL={Aura(1,'A',{[5]=0,[6]=0})};auras.HARMFUL={Aura(2,'B',{[5]=0,[6]=0})};enchants={1,0,0};Enable()
Script(Buff(1),'OnDragStart');assert(not driver.scripts.OnUpdate)
keys=true;Script(Weapon(1),'OnDragStart');cursorX,cursorY=90,150;Frame()
assert(GroupAt(Buff(1),-215,-63) and config.PlayerAuras.positions.buffs.x==-215)
Script(Weapon(1),'OnDragStop');Frame();assert(GroupAt(Debuff(1),-205,-60) and not driver.scripts.OnUpdate)
Script(Buff(1),'OnClick','RightButton');Frame()
assert(GroupAt(Buff(1),-205,-13) and not config.PlayerAuras.positions.buffs and table.getn(cancels)==0)

config=New();auras.HELPFUL={Aura(1,'Arcane Intellect'),Aura(2,'Other'),Aura(3,'prayer of fortitude')};enchants={1,0,0};Enable()
local icon,popup=env.ShaguTweaksPlayerConsolidatedIcon,env.ShaguTweaksPlayerConsolidatedPopup
assert(Folded(1).shown and Folded(2).shown and not Folded(3).shown and Buff(1).auraName=='Other' and not Buff(2).shown)
assert(icon.shown and icon.count.text==2 and At(icon,0,0) and At(Weapon(1),-35,0) and At(Buff(1),-70,0) and not popup.shown)
assert(At(Folded(2),-45,-10) and popup.width==85 and popup.height==62)
over=icon;Script(icon,'OnEnter');Frame(.5);assert(popup.shown)
over=popup;Frame(.5);assert(popup.shown);over=nil;Frame(.1);assert(popup.shown);Frame(.15);assert(not popup.shown)
shift=true;Script(Folded(1),'OnClick');Frame()
assert(icon.count.text==1 and Buff(1).auraName=='Arcane Intellect' and not config.PlayerAuras.consolidated['arcane intellect'])
Script(Buff(2),'OnClick');Frame();shift=false
assert(icon.count.text==2 and config.PlayerAuras.consolidated.other=='Other' and table.getn(cancels)==0)
config['Player Buffs Consolidate']=0;Preview(config);assert(not icon.shown and Buff(3).shown and At(Weapon(1),0,0))

config=New();auras.HELPFUL={Aura(1,'Arcane Intellect'),Aura(2,'Other')};enchants={1,0,0};config['Consolidated Buffs in Buff Row']=0;Enable()
icon=env.ShaguTweaksPlayerConsolidatedIcon
assert(env.ShaguTweaks.mods['Consolidated Buffs in Buff Row'].sortAfter=='Player Buffs Consolidate')
assert(icon.shown and At(icon,0,0) and GroupAt(icon,-205,-107) and At(Weapon(1),0,0) and At(Buff(1),-35,0) and GroupAt(Buff(1),-205,-13))
keys=true;Script(icon,'OnDragStart');cursorX,cursorY=90,150;Script(icon,'OnDragStop');keys=false;Frame()
assert(GroupAt(icon,-215,-157) and GroupAt(Buff(1),-205,-13) and config.PlayerAuras.positions.consolidated.x==-215)
config['Consolidated Buffs in Buff Row']=1;Preview(config);assert(GroupAt(icon,-205,-13) and At(Weapon(1),-35,0))
keys=true;Script(icon,'OnDragStart');Script(icon,'OnDragStop');keys=false;Frame();assert(config.PlayerAuras.positions.buffs)
config['Consolidated Buffs in Buff Row']=0;Preview(config);assert(GroupAt(icon,-215,-157))
env.SlashCmdList.PLAYERAURAS('resetpositions');Frame();assert(GroupAt(icon,-205,-107) and not next(config.PlayerAuras.positions))
auras.HELPFUL={};Rescan();assert(not icon.shown)

config=New();auras.HELPFUL={Aura(1,'Salvation'),Aura(2,'Other')};Enable()
assert(table.getn(cancels)==0)
ctrl=true;Script(Buff(1),'OnClick');ctrl=false;Frame()
assert(cancels[1]==1001 and config.PlayerAuras.cancelled.salvation)
Rescan();assert(table.getn(cancels)==1)
auras.HELPFUL={Aura(2,'Other')};Rescan();auras.HELPFUL[2]=Aura(3,'Salvation');Rescan();assert(table.getn(cancels)==2)
local slash=env.SlashCmdList.PLAYERAURAS
slash('autocancel Salvation');assert(not next(config.PlayerAuras.cancelled))
slash('AutoCancel other');Frame();assert(cancels[3]==1002)
slash('list');assert(string.find(env.messages[table.getn(env.messages)],'other',1,true))
config['Player Buffs Auto-Cancel']=0;Preview(config);auras.HELPFUL[2]=Aura(9,'Other');Rescan();assert(table.getn(cancels)==3)

config=New();auras.HELPFUL={Aura(1,'Salvation'),Aura(2,'Other')};Enable()
local listed=env.ShaguTweaks.mods['Player Buffs Auto-Cancel List']
assert(listed.sortAfter=='Player Buffs Auto-Cancel' and listed.section=='Auto-Cancel' and not listed.state.get() and not env.ShaguTweaksAutoCancelList)
listed.state.set(true)
local window,input=env.ShaguTweaksAutoCancelList,env.ShaguTweaksAutoCancelListInput
local listRows,add={},nil
for _,f in ipairs(frames)do
 if f.parent==window and f.remove then table.insert(listRows,f)elseif f.text=='Add'then add=f end
end
Script(window,'OnShow');assert(listed.state.get() and table.getn(listRows)==10 and not listRows[1].shown and not add.enabled)
input:SetText(' Salvation ');Script(input,'OnTextChanged');assert(add.enabled)
Script(add,'OnClick');Frame()
assert(config.PlayerAuras.cancelled.salvation=='Salvation' and listRows[1].label.text=='Salvation' and input.text=='' and cancels[1]==1001)
input:SetText('  ');Script(input,'OnEnterPressed');assert(not listRows[2].shown)
ctrl=true;Script(Buff(2),'OnClick');ctrl=false;assert(listRows[1].name=='Other' and listRows[2].name=='Salvation')
Script(listRows[1].remove,'OnClick');assert(not config.PlayerAuras.cancelled.other and listRows[1].name=='Salvation' and not listRows[2].shown)
for i=10,21 do env.SlashCmdList.PLAYERAURAS('autocancel B'..i)end
env.ShaguTweaksAutoCancelListScroll.offset=3;Script(env.ShaguTweaksAutoCancelListScroll,'OnVerticalScroll',72);Script(listRows[10].remove,'OnClick')
assert(not config.PlayerAuras.cancelled.salvation and listRows[1].name=='B12' and listRows[10].name=='B21')
listed.state.set(false);assert(not listed.state.get());env.SlashCmdList.PLAYERAURAS('autocancel B21');assert(not config.PlayerAuras.cancelled.b21)

config=New();listed=env.ShaguTweaks.mods['Player Buffs Auto-Cancel List']
listed.state.set(true);assert(env.ShaguTweaksAutoCancelList.shown and not env.ShaguTweaks.PlayerAuras.active and env.BuffFrame.shown)
vcb=true;assert(listed.unavailable());vcb=false

config=New()
local function Missing(i)return env['ShaguTweaksPlayerMissing'..i]end
local function Names(i)local names={};for _,member in ipairs(Missing(i).candidates)do table.insert(names,member.name)end;return table.concat(names,', ')end
local function Group(event,unit)Fire(event,unit);Frame()end
env.party,env.units=2,{player={'Me','PRIEST'},party1={'Priest','PRIEST',20},party2={'Mage','MAGE'}}
env.book={'Power Word: Fortitude'}
auras.HELPFUL={Aura(1,'Prayer of Fortitude')};Enable();icon=env.ShaguTweaksPlayerConsolidatedIcon
assert(Folded(1).shown and Missing(1).auraName=='Arcane Intellect' and Missing(1).icon.gray and Missing(1).icon.texture=='Spell10157' and not Missing(2).shown)
assert(Names(1)=='Mage' and icon.count.text==1 and At(Missing(1),-45,-10))
Script(Missing(1),'OnEnter');assert(env.GameTooltip.text=='Arcane Intellect' and env.GameTooltip.lines[2]=='Mage');Script(Missing(1),'OnLeave')
auras.HELPFUL[2]=Aura(2,'Arcane Brilliance');Rescan();assert(Folded(2).shown and not Missing(1).shown)
auras.HELPFUL={};Rescan();assert(icon.shown and icon.icon.gray and icon.count.text=='' and Missing(2).shown)
assert(Names(1)=='Me, Priest' and Missing(1).auraName=='Power Word: Fortitude')
Script(Missing(1),'OnClick');assert(table.getn(cancels)==0)
shift=true;Script(Missing(1),'OnClick','RightButton');shift=false;Frame()
assert(Missing(1).auraName=='Arcane Intellect' and not Missing(2).shown and not config.PlayerAuras.consolidated['prayer of fortitude'])
env.book[2]='Divine Spirit';Fire('SPELLS_CHANGED');assert(not driver.scripts.OnUpdate);env.units.party2[2]='WARRIOR'
Fire('UNIT_VISIBILITY_CHANGED','target');assert(not driver.scripts.OnUpdate)
Group('UNIT_VISIBILITY_CHANGED','party2');assert(Missing(1).auraName=='Divine Spirit' and Names(1)=='Me' and not Missing(2).shown)
local scans=calls.slots;Group('GROUP_ROSTER_UPDATE');Group('UNIT_CONNECTION','party1');assert(calls.slots==scans and not driver.scripts.OnUpdate)
env.units.party1={'Priest','PALADIN',60};env.units.party2={'Mage','PALADIN',60};env.units.player={'Me','WARRIOR'};Group('GROUP_ROSTER_UPDATE')
assert(Missing(1).auraName=='Blessing' and Names(1)=='Priest' and Names(2)=='Mage' and not Missing(3).shown)
Script(Missing(1),'OnEnter');shift=true;Script(Missing(1),'OnClick','RightButton');shift=false;assert(config.PlayerAuras.consolidated['blessing of kings']);Script(Missing(1),'OnLeave')
auras.HELPFUL={Aura(3,'Blessing of Sanctuary',{[7]='party1'})};Rescan();assert(Names(1)=='Mage' and not Missing(2).shown)
auras.HELPFUL={Aura(3,'Blessing of Kings',{[7]='party3'})};Rescan();assert(Missing(2).shown)
auras.HELPFUL={{'Blessing of Kings','K',1,nil,60,300,nil,false,nil,1003,false,nil,nil,nil,nil,3}};Rescan()
assert(Names(1)=='Priest, Mage' and not Missing(2).shown)
env.raid,env.units=3,{player={'Me','WARRIOR'},raid1={'Me','WARRIOR'},raid2={'Near','HUNTER'},raid3={'Other','HUNTER'}}
auras.HELPFUL={};Group('GROUP_ROSTER_UPDATE');assert(Missing(1).auraName=='Trueshot Aura' and Names(1)=='Near' and not Missing(2).shown)
config['Player Buffs Show Missing']=0;Preview(config);assert(not Missing(1).shown and not icon.shown)
config['Player Buffs Show Missing']=1;Preview(config);assert(Missing(1).shown)
env.raid,env.party=0,0;Group('GROUP_ROSTER_UPDATE');assert(not Missing(1).shown and not icon.shown)

config=New();env.raid=5
env.units={player={'Me','MAGE'},raid1={'Me','MAGE'},raid2={'Near','MAGE'},raid3={'Far','MAGE'},raid4={'Dead','MAGE'},raid5={'Low','WARRIOR'}}
env.UnitInParty=function(unit)return unit=='raid4' or unit=='raid3'end
env.book={'Arcane Intellect'};env.dead.Dead=true;Enable()
local function Ask(i)shift=true;Script(Missing(i),'OnClick','LeftButton');shift=false end
local function Hint(i)Script(Missing(i),'OnEnter');local lines=env.GameTooltip.lines;return lines[table.getn(lines)]end
assert(Names(1)=='Me, Near, Far, Dead' and Hint(1)=='Shift+click to ask Far.')
Script(Missing(1),'OnClick','LeftButton');assert(table.getn(env.whispers)==0)
Ask(1);assert(env.whispers[1]=='Far: Could I get Arcane Intellect, please?' and Hint(1)=='Shift+click to ask Near.')
Ask(1);assert(table.getn(env.whispers)==1 and string.find(env.messages[table.getn(env.messages)],'Wait 5 sec',1,true))
now=106;Ask(1);assert(string.find(env.whispers[2],'^Near'));now=112;env.dead.Dead=nil;Ask(1);assert(string.find(env.whispers[3],'^Dead'))
now=118;Ask(1);assert(string.find(env.whispers[4],'^Far') and Hint(1)=='Shift+click to ask Dead.')
auras.HELPFUL={Aura(1,'Arcane Brilliance')};Rescan();auras.HELPFUL={};Rescan();assert(Hint(1)=='Shift+click to ask Far.')
env.raid,env.party=0,1;env.units={player={'Me','MAGE'},party1={'Solo','WARRIOR'}};Group('GROUP_ROSTER_UPDATE');now=130
assert(Names(1)=='Me' and Hint(1)=='Me');Ask(1);assert(table.getn(env.whispers)==4)

env.party=2;env.units={player={'Me','WARRIOR'},party1={'Anna','PALADIN'},party2={'Bob','PALADIN'}}
local kings=Aura(5,'Greater Blessing of Kings',{[7]='party1'})
auras.HELPFUL={kings};Group('GROUP_ROSTER_UPDATE')
assert(Names(1)=='Bob' and not Missing(2).shown and Hint(1)=='Shift+click to choose a blessing from Bob.')
icon=env.ShaguTweaksPlayerConsolidatedIcon;popup=env.ShaguTweaksPlayerConsolidatedPopup
over=icon;Script(icon,'OnEnter');Ask(1);over=nil;Frame(.5);assert(popup.shown and env.menu.title=='Ask Bob for:')
assert(table.getn(env.menu.items)==5 and not env.menu.items['Blessing of Kings'] and env.menu.items['Blessing of Sanctuary'] and table.getn(env.whispers)==4)
env.menu.items['Blessing of Salvation']();assert(env.whispers[5]=='Bob: Could I get Blessing of Salvation, please?')
env.menu.shown=false;Frame(.5);assert(not popup.shown)
now=140;env.dead.Bob=true;env.menu.items['Blessing of Might']();assert(table.getn(env.whispers)==5);env.dead.Bob=nil
kings[7]=nil;Rescan();assert(Names(1)=='Bob' and not Missing(1).ambiguous,'the caster is remembered')
kings[6]=400;Rescan();assert(Missing(1).ambiguous and Names(1)=='Anna, Bob');Ask(1)
assert(env.menu.title=='Ask party chat for:' and string.find(Hint(1),'ask in party chat',1,true))
env.menu.items['Blessing of Might']();assert(env.whispers[6]=="PARTY: Could a Paladin who hasn't blessed me yet give me Blessing of Might, please?")
now=150;env.menu.items['Blessing of Might']();assert(table.getn(env.whispers)==6 and string.find(env.messages[table.getn(env.messages)],'Wait 5 sec',1,true))
env.raid=3;env.units.raid1,env.units.raid2,env.units.raid3=env.units.player,env.units.party1,env.units.party2;Group('GROUP_ROSTER_UPDATE');now=156
Ask(1);env.menu.items['Blessing of Light']();assert(string.find(env.whispers[7],'^RAID: ') and env.menu.title=='Ask raid chat for:')
env.dead.Anna,env.dead.Bob,env.menu=true,true,nil;Ask(1);assert(not env.menu);env.dead={};env.raid=0;Group('GROUP_ROSTER_UPDATE')
kings.guid='Gone';Rescan();assert(Missing(2).shown and Names(1)=='Anna' and Names(2)=='Bob')
kings.guid='Bob';Fire('UNIT_AURA_DELTA','player',{updatedAuraInstanceIDs={5}});Frame();assert(Names(1)=='Anna' and not Missing(2).shown)

config=New();env.party=1
local pairsOf={MAGE={{'Arcane Intellect','Arcane Brilliance'}},DRUID={{'Mark of the Wild','Gift of the Wild'}},
 PRIEST={{'Power Word: Fortitude','Prayer of Fortitude'},{'Divine Spirit','Prayer of Spirit'},{'Shadow Protection','Prayer of Shadow Protection'}},
 PALADIN={{'Blessing of Kings','Greater Blessing of Kings'},{'Blessing of Might','Greater Blessing of Might'},{'Blessing of Wisdom','Greater Blessing of Wisdom'},
  {'Blessing of Light','Greater Blessing of Light'},{'Blessing of Salvation','Greater Blessing of Salvation'},{'Blessing of Sanctuary','Greater Blessing of Sanctuary'}}}
Enable();local list=config.PlayerAuras.consolidated
local function Shown(name)for i=1,20 do if Missing(i).shown and Missing(i).auraName==name then return true end end end
local function Click(button)shift=true;Script(button,'OnClick','RightButton');shift=false;Frame()end
for class,sets in pairs(pairsOf)do
 env.units={player={'Me','WARRIOR'},party1={'Giver',class}}
 for _,set in ipairs(sets)do
  local gray=class=='PALADIN' and 'Blessing' or set[1]
  auras.HELPFUL={};Group('GROUP_ROSTER_UPDATE');Rescan();assert(Shown(gray),set[1])
  for i,name in ipairs(set)do
   local other,aura=set[3-i],Aura(1,name,{[7]='party1'})
   auras.HELPFUL={aura};Rescan();assert(not Shown(gray) and Folded(1).auraName==name,name)
   Click(Folded(1));assert(not list[string.lower(name)] and not list[string.lower(other)] and Buff(1).auraName==name,name)
   auras.HELPFUL={};Rescan();assert(gray=='Blessing' or not Shown(gray),name)
   auras.HELPFUL={aura};Rescan();Click(Buff(1));assert(list[string.lower(name)] and list[string.lower(other)],name)
   unbuffed.party1=other;Script(Folded(1),'OnEnter')
   shift=true;Fire('MODIFIER_STATE_CHANGED');assert(env.GameTooltip.lines[2]==nil,name)
   shift=false;Script(Folded(1),'OnLeave')
  end
 end
end
config['Player Buffs Auto-Cancel']=1;Preview(config);env.ShaguTweaks.PlayerAuras.lists.SetCancelled('Arcane Intellect',true)
auras.HELPFUL={Aura(1,'Arcane Brilliance')};Rescan();assert(table.getn(cancels)==0)
auras.HELPFUL={Aura(2,'Arcane Intellect')};Rescan();assert(cancels[1]==1002,'auto-cancel matches the exact name')
env.ShaguTweaks.PlayerAuras.lists.SetCancelled('Permanent',true);local printed=table.getn(env.messages)
auras.HELPFUL={Aura(3,'Permanent')};Rescan();assert(table.getn(cancels)==1 and table.getn(env.messages)==printed)

config=New();env.party=1;env.units={player={'Me','WARRIOR'},party1={'Mage','MAGE'}};Enable()
local LINK='|cff71d5ff|Hspell:10157:0|h[Arcane Intellect]|h|r'
local PLAIN='Mage: Could I get Arcane Intellect, please?'
local function Echo(kind,text,name)for _,f in ipairs(frames)do if f.events[kind]then env.this,env.arg1,env.arg2=f,text,name;f.scripts.OnEvent();return end end;error(kind)end
env.links[10157]='|cff71d5ff|Hspell:10157:0|h[Other]|h|r';Ask(1);assert(env.whispers[1]==PLAIN and not env.timers[1])
env.links[10157]=LINK;now=110;Ask(1);assert(env.whispers[2]=='Mage: Could I get '..LINK..', please?')
Echo('CHAT_MSG_WHISPER_INFORM',env.whispers[2],'Mage');env.timers[1]();assert(table.getn(env.whispers)==2)
now=120;Ask(1);Echo('CHAT_MSG_WHISPER_INFORM',env.whispers[3],'Someone');Echo('CHAT_MSG_WHISPER_INFORM','hello','Mage')
env.timers[2]();assert(env.whispers[4]==PLAIN);env.timers[2]();assert(table.getn(env.whispers)==4)
now=130;Ask(1);assert(env.whispers[5]==PLAIN and not env.timers[3],'links stay off after a rejection')

config=New();env.party,env.raid=2,2;env.units={player={'Me','WARRIOR'},raid1={'Anna','PALADIN'},raid2={'Bob','PALADIN'}}
env.links[20217]='|cff71d5ff|Hspell:20217:0|h[Blessing of Kings]|h|r'
auras.HELPFUL={{'Blessing of Light','K',1,nil,60,300,nil,false,nil,1003,false,nil,nil,nil,nil,3}};Enable()
Ask(1);env.menu.items['Blessing of Kings']();assert(string.find(env.whispers[1],'^RAID: .*|Hspell:20217:0|h'))
Echo('CHAT_MSG_RAID_LEADER',env.whispers[1],'Me');env.timers[1]();assert(table.getn(env.whispers)==1)

config=New();env.party=1;env.units={party1={'Mage','MAGE'}}
env.ShaguTweaks.mods['Player Auras Test Mode'].state.set(true)
local function Ticks()for _,f in ipairs(frames)do if f.scripts.OnUpdate then env.arg1=.01;f.scripts.OnUpdate()end end end
Ticks();assert(Missing(4).blessing and not Missing(4).ambiguous and Missing(5).ambiguous and not Missing(6).shown)
Ask(5);env.menu.items['Blessing of Kings']();assert(string.find(env.messages[table.getn(env.messages)],'not sent. To party chat',1,true))
Ask(1);Ask(1);Ask(4);env.menu.items['Blessing of Kings']();shift=true;Script(Missing(1),'OnClick','RightButton');shift=false
assert(table.getn(env.whispers)==0 and string.find(env.messages[table.getn(env.messages)],'not sent',1,true) and config.PlayerAuras.consolidated['mark of the wild'])
local function Try(change)change();env.ShaguTweaks.PreviewSettings(config);Ticks()end
local function Toggle(title,value)Try(function()config[title]=value end)end
local function Slide(key,value)Try(function()Set(config,key,value)end)end
icon=env.ShaguTweaksPlayerConsolidatedIcon;popup=env.ShaguTweaksPlayerConsolidatedPopup
assert(At(icon,0,0) and At(Weapon(1),-35,0) and At(Buff(1),-105,0) and Buff(3).timer.shown and not Buff(1).sweep)
Toggle('Player Weapon Enchants in Buff Row',0);assert(At(Buff(1),-35,0) and At(Weapon(1),0,0))
Slide('weaponSize',44);assert(Weapon(1).width==44 and icon.width==30)
Toggle('Consolidated Buffs in Buff Row',0);assert(At(Buff(1),0,0) and At(icon,0,0) and not GroupAt(icon,-205,-13))
keys=true;Script(icon,'OnDragStart');cursorX,cursorY=90,150;Script(icon,'OnDragStop');keys=false;Ticks()
assert(config.PlayerAuras.positions.consolidated and GroupAt(Buff(1),-205,-13))
Toggle('Player Buffs Show Missing',0);assert(not Missing(1).shown and Folded(5).shown)
Toggle('Player Buffs Show Missing',1);assert(Missing(3).shown)
Slide('consolidatedPerRow',2);assert(At(Folded(3),-10,-57) and At(Missing(1),-45,-104))
Toggle('Player Buffs Consolidate',0);assert(not icon.shown and not Folded(1).shown and not Missing(1).shown and Buff(32).shown)
Toggle('Player Buffs Consolidate',1);assert(icon.shown and Missing(1).shown)
Slide('buffSize',40);assert(Buff(1).width==40 and icon.width==40 and Folded(1).width==40)
Slide('debuffSize',20);assert(Debuff(1).width==20)
Slide('buffsPerRow',3);assert(At(Buff(4),0,-57));Slide('debuffsPerRow',2);assert(At(Debuff(3),0,-37))
Slide('spacing',0);assert(At(Buff(2),-40,0))
Toggle('Player Auras Grow Right',1);assert(At(Buff(2),40,0))
Toggle('Player Auras Countdown Inside',1);assert(Buff(3).timer.points[1][1]=='CENTER')
Slide('timerSize',14);assert(Buff(3).timer.font==14)
Slide('warning',120);local red;for i=1,27 do if Buff(i).timer.shown and Buff(i).timer.color[2]==.1 then red=true end end;assert(red)
local function Flashing()for i=1,27 do if Buff(i).flashing then return true end end end
assert(Flashing());Toggle('Player Auras Flash',0);assert(not Flashing())
Toggle('Player Auras Cooldown Sweeps',1);assert(Buff(1).sweep.shown and Debuff(1).sweep.shown and Folded(1).sweep.shown)
Toggle('Player Auras Countdown Text',0);assert(not Buff(3).timer.shown)
env.ShaguTweaks.mods['Player Auras Test Mode'].state.set(false);Ticks();assert(not Missing(1).shown and not env.ShaguTweaksPlayerConsolidatedIcon.shown)

config=New();local test=env.ShaguTweaks.mods['Player Auras Test Mode']
assert(test.sortAfter=='Player Auras' and not test.unavailable());vcb=true;assert(test.unavailable())
env.SlashCmdList.PLAYERAURAS('test');assert(not env.ShaguTweaksPlayerBuff1);vcb=false
auras.HELPFUL={Aura(1,'Real')}
local function Tick()for _,f in ipairs(frames)do if f.scripts.OnUpdate then env.arg1=.01;f.scripts.OnUpdate()end end end
test.state.set(true);Tick()
assert(Buff(5).shown and not env.BuffFrame.shown and env.BuffButton0.events.PLAYER_AURAS_CHANGED and not env.ShaguTweaks.PlayerAuras.active)
config['Player Auras Countdown Text']=0;env.ShaguTweaks.PreviewSettings(config);Tick();assert(not Buff(5).timer.shown)
config['Player Auras Countdown Text']=1
test.state.set(false);Tick()
assert(not Buff(1).shown and not Debuff(1).shown and env.BuffFrame.shown and env.TemporaryEnchantFrame.shown and calls.slots==0)

config=New();test=env.ShaguTweaks.mods['Player Auras Test Mode'];Enable();assert(not test.state.get())
test.state.set(true);Frame()
assert(Buff(27).shown and not Buff(28).shown and Folded(5).shown and Debuff(16).shown and Weapon(2).shown and calls.slots==2)
Script(Buff(1),'OnClick');assert(table.getn(cancels)==0)
now=111;Frame(.2);Frame();assert(Buff(1).shown)
env.SlashCmdList.PLAYERAURAS('test 7 3');Frame();assert(Buff(2).shown and not Buff(3).shown and not Debuff(4).shown)
env.SlashCmdList.PLAYERAURAS('test');Frame();assert(not Buff(1).shown and not Weapon(1).shown and not env.ShaguTweaksPlayerConsolidatedIcon.shown)

config=New(function(c)
 vcb=true;env.VCB_SAVE={BF_GENERAL_numperrow=12,DBF_GENERAL_numperrow=99,CF_BF_numperrow=4,Timer_buffSweep=true,MISC_disable_BB=true}
 env.Consolidated_Buffs={'Mark of the Wild'};env.Banned_Buffs={[1]='Salvation',[3]=' Thorns '}
 env.ShaguTweaks.MigratePlayerAuras(c)
end)
assert(config['Player Auras']==1 and config['Player Auras Cooldown Sweeps']==1 and config['Player Buffs Consolidate']==1 and config['Player Buffs Auto-Cancel']==0)
assert(config.overwrites['playerauras.buffsPerRow']==12 and config.overwrites['playerauras.debuffsPerRow']==nil and config.overwrites['playerauras.consolidatedPerRow']==4)
assert(config.PlayerAuras.cancelled.thorns=='Thorns' and env.ShaguTweaks.mods['Player Auras'].unavailable())
config.PlayerAuras.cancelled={};env.ShaguTweaks.MigratePlayerAuras(config);assert(not next(config.PlayerAuras.cancelled))
vcb=false;Enable();assert(config.PlayerAuras.consolidated['mark of the wild'] and not config.PlayerAuras.consolidated['arcane intellect'])

config=New();local seen;env.ShaguTweaks.PreviewSettings=function(c)seen=c end;Enable();Preview(config);assert(seen==config)
print('Player Auras: layout, scans, deltas, timers, weapons, tooltips, dragging, consolidation, auto-cancel, test mode and import passed')
