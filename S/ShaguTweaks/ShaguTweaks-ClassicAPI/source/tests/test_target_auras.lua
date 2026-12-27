local root=(arg[1] or '.')..'/'
local now,auras,calls,env,frames,standalone,keys,cursorX,cursorY

local function Aura(id,icon,options)
 local a={icon,icon,1,'Magic',30,130,'player',false,nil,id and id+1000,false,nil,nil,nil,nil,id}
 for key,value in pairs(options or {}) do a[key]=value end
 return a
end

local function New()
 now,auras,calls,frames,standalone,keys,cursorX,cursorY=100,{HELPFUL={},HARMFUL={}},{slots=0,bySlot=0,instances=0},{},false,false,100,200
 env=setmetatable({},{__index=getfenv(0)});env._G=env
 local M={}
 local function object(kind,name,parent)
  local f=setmetatable({kind=kind,name=name,parent=parent,scripts={},events={},shown=true,width=21,height=21,level=1,points={}},
   {__index=function(_,key)return M[key] or (string.find(key,'^[A-Z]%l+[A-Z]?') and key~='ShaguTweaks_border' and function()end or nil)end})
  table.insert(frames,f);if name then env[name]=f end;return f
 end
 function M:SetScript(k,v)self.scripts[k]=v end
 function M:GetScript(k)return self.scripts[k]end
 function M:RegisterEvent(k)self.events[k]=true end
 function M:Show()self.shown=true end
 function M:Hide()self.shown=false end
 function M:IsShown()return self.shown end
 function M:ClearAllPoints()self.points={}end
 function M:SetPoint(p,rel,rp,x,y)self.anchors=(self.anchors or 0)+1;table.insert(self.points,{p,rel,rp,x or 0,y or 0})end
 function M:SetWidth(v)self.width=v end
 function M:SetHeight(v)self.height=v end
 function M:GetWidth()return self.width end
 function M:GetHeight()return self.height end
 function M:GetLeft()
  if self==env.TargetFrame then return 0 end
  local p=self.points[1];if not p then return end;local left=p[2]:GetLeft()
  if p[3]=='RIGHT' then left=left+p[2].width end
  return left+p[4]
 end
 function M:GetBottom()
  if self==env.TargetFrame then return 0 end
  local p=self.points[1];if not p then return end;local y=p[2]:GetBottom()
  if p[3]=='TOPLEFT' then y=y+p[2].height elseif p[3]=='RIGHT' then y=y+p[2].height/2 end
  if p[1]=='TOPLEFT' then y=y-self.height elseif p[1]=='LEFT' then y=y-self.height/2 end
  return y+p[5]
 end
 function M:GetCenter()return self:GetLeft()+self.width/2,self:GetBottom()+self.height/2 end
 function M:GetEffectiveScale()return 1 end
 function M:SetScale(v)self.scale=v end
 function M:GetFrameLevel()return self.level end
 function M:SetFrameLevel(v)self.level=v end
 function M:SetID(v)self.id=v end
 function M:SetText(v)self.text=v end
 function M:SetTexture(v)self.texture=v end
 function M:SetFont(_,v)self.font=v end
 function M:GetFont()return 'font',12,''end
 function M:SetTextColor(_,g)self.green=g end
 function M:SetVertexColor(r,g,b)self.color={r,g,b}end
 function M:CreateTexture()return object('Texture')end
 function M:CreateFontString()return object('FontString')end
 function M:SetCooldown(start,duration)self.start,self.duration=start,duration;self:Show()end
 function M:Clear()self:Hide()end
 function M:SetHideCountdownNumbers(v)self.hideNumbers=v end
 function M:SetOwner(v)self.owner=v end
 function M:IsOwned(v)return self.owner==v end
 function M:ClearLines()self.lines={}end
 function M:AddLine(v)table.insert(self.lines,v)end
 function M:SetUnitAura(_,id,filter)self.tip={id,filter}end
 function M:SetUnitAuraByAuraInstanceID(_,id,filter)self.tip={id,filter,true}end
 env.CreateFrame=function(kind,name,parent,template)
  local f=object(kind,name,parent)
  if template=='TargetBuffButtonTemplate' then f.created=true;object('Texture',name..'Icon')end
  return f
 end
 for _,name in ipairs({'UIParent','GameTooltip','TargetFrame','TargetofTargetFrame'})do object('Frame',name)end
 env.TargetofTargetFrame:Hide();env.TargetFrame.width,env.TargetFrame.height=232,100
 for i=1,5 do object('Button','TargetFrameBuff'..i);object('Texture','TargetFrameBuff'..i..'Icon')end
 for i=1,16 do
  object('Button','TargetFrameDebuff'..i)
  for _,suffix in ipairs({'Icon','Border','Count'})do object('Texture','TargetFrameDebuff'..i..suffix)end
 end
 env.GetTime=function()return now end
 env.IsAddOnLoaded=function(name)return standalone and name=='TargetFrameBuff'end
 env.UnitExists=function()return true end
 env.UnitIsUnit=function(a,b)return a==b end
 env.UnitName=function(unit)return unit=='player' and 'Me' or unit=='party1' and 'Priest' or nil end
 env.UnitNameFromGUID=function(guid)return guid=='0x1' and 'Druid' or nil end
 env.GetCursorPosition=function()return cursorX,cursorY end
 env.DebuffTypeColor={none={r=.8,g=0,b=0},Magic={r=0,g=.5,b=1},Poison={r=0,g=1,b=0}}
 env.SlashCmdList,env.messages={},{}
 env.DEFAULT_CHAT_FRAME={AddMessage=function(_,text)table.insert(env.messages,text)end}
 env.TargetDebuffButton_Update=function()error('stock update must be replaced')end
 local slotMap={}
 env.C_UnitAuras={
  GetAuraSlots=function(_,filter,max,_,buf)
   calls.slots=calls.slots+1
   local n=math.min(max,table.getn(auras[filter]))
   for i=1,n do buf[i]=calls.slots*1000+i;slotMap[buf[i]]=auras[filter][i]end
   return nil,n
  end,
  UnitAuraBySlot=function(_,slot)calls.bySlot=calls.bySlot+1;local a=assert(slotMap[slot])
   return a[1],a[2],a[3],a[4],a[5],a[6],a[7],a[8],a[9],a[10],a[11],a[12],a[13],a[14],a[15],a[16]
  end,
  GetAuraDataByAuraInstanceID=function(_,id,buf)
   calls.instances=calls.instances+1
   for filter,list in pairs(auras)do for _,a in ipairs(list)do if a[16]==id then
    buf.icon,buf.applications,buf.dispelName,buf.duration,buf.expirationTime=a[2],a[3],a[4],a[5],a[6]
    buf.sourceUnit,buf.isStealable,buf.spellId,buf.canApplyAura=a[7],a[8],a[10],a[11]
    buf.sourceGUID,buf.isHelpful=a.guid,filter=='HELPFUL'
    return buf
   end end end
  end,
  GetAuraDataByIndex=function(_,index,filter)local a=auras[filter][index];return a and {sourceUnit=a[7],sourceGUID=a.guid}end,
 }
 local mods={}
 env.ShaguTweaks={mods=mods,T=setmetatable({},{__index=function(_,k)return k end}),
  API={AreMoveModifiersDown=function()return keys end,RegisterUnitEvent=function(f,name,unit)f.events[name]=unit end},GetGlobalEnv=function()return env end,libcast={db={}},
  DarkenFrame=function(frame)frame.darkened=true end,
  HookScript=function()end}
 function env.ShaguTweaks:register(m)mods[m.title]=m;return m end
 env.Load=function(path)local fn=assert(loadfile(root..path));setfenv(fn,env);fn()end
 env.Load('mods/aura-common.lua');env.Load('mods/unitframes-target-auras.lua')
 local config={overwrites={}}
 for title,mod in pairs(mods)do if not mod.slider then config[title]=mod.enabled and 1 or 0 end end
 env.ShaguTweaks_config=config
 return config
end

local driver
local function Frame(elapsed)
 local update=driver.scripts.OnUpdate
 if update then env.arg1=elapsed or .01;update()end
end
local function Enable()
 env.ShaguTweaks.mods['Target Auras']:enable()
 for _,f in ipairs(frames)do if f.events.UNIT_AURA_DELTA then driver=f end end
 Frame()
end
local function Fire(event,a,b)
 local unit=assert(driver.events[event]);if unit~=true and unit~=a then return end
 env.event,env.arg1,env.arg2=event,a,b;driver.scripts.OnEvent()end
local function Script(button,name,button1)env.this,env.arg1=button,button1;button.scripts[name]()end
local function Buff(i)return env['TargetFrameBuff'..i]end
local function Debuff(i)return env['TargetFrameDebuff'..i]end
local function Set(config,key,value)config.overwrites['targetauras.'..key]=value end
local function Preview(config)env.ShaguTweaks.PreviewSettings(config);Frame()end

New();Enable()
for i=1,32 do assert(Buff(i) and (Buff(i).created and true or false)==(i>5))end
assert(Buff(6).darkened and Buff(6).id==6 and not Buff(5).darkened and not driver.scripts.OnUpdate)
assert(not Buff(1).shown and not Debuff(16).shown)

local function checkRow(get,total,starts,point,relative,y,across,vertical)
 local first=1
 for i=1,total do
  local p=get(i).points[1]
  if i==1 then assert(p[1]==point and p[2]==env.TargetFrame and p[3]==relative and p[4]==5 and p[5]==y)
  elseif starts[i] then assert(p[1]==point and p[2]==get(first) and p[4]==0 and p[5]==vertical);first=i
  else assert(p[1]=='LEFT' and p[2]==get(i-1) and p[4]==across)end
 end
end
checkRow(Buff,32,{[6]=true,[17]=true,[28]=true},'BOTTOMLEFT','TOPLEFT',-10,3,2)
checkRow(Debuff,16,{[5]=true,[9]=true},'TOPLEFT','BOTTOMLEFT',32,3,-2)
local config=env.ShaguTweaks_config
Set(config,'buffsPerRow',8);Set(config,'debuffsPerRow',6);Set(config,'spacing',5);Preview(config)
checkRow(Buff,32,{[9]=true,[17]=true,[25]=true},'BOTTOMLEFT','TOPLEFT',-10,5,5)
checkRow(Debuff,16,{[7]=true,[13]=true},'TOPLEFT','BOTTOMLEFT',32,5,-5)
local writes=Buff(9).anchors;Preview(config);assert(Buff(9).anchors==writes)

New()
for i=1,18 do auras.HARMFUL[i]=Aura(i,'D'..i,{[3]=4,[4]='Poison'})end
auras.HELPFUL={Aura(100,'Purge',{[8]=true})}
Enable()
assert(calls.slots==2 and calls.bySlot==19)
assert(Buff(1).auraTexture.texture=='Purge' and Buff(1).auraBorder.shown and Buff(1).auraBorder.color[1]==1)
assert(Debuff(1).auraTimer.text=='30' and Debuff(1).auraCount.text==4 and Debuff(1).auraBorder.color[2]==1)
assert(not env.TargetFrameDebuff1Count.shown)
assert(Buff(2).auraTexture.texture=='D17' and Buff(3).auraTexture.texture=='D18' and not Buff(4).shown)
Script(Buff(2),'OnEnter')
local tip=env.GameTooltip
assert(tip.tip[1]==17 and tip.tip[2]=='HARMFUL' and tip.tip[3] and tip.lines[1]=='Caster: Me' and calls.slots==2)
config=env.ShaguTweaks_config
Set(config,'maxDebuffs',3);config['Target Buffs Highlight Removable']=0;Preview(config)
assert(Debuff(3).shown and not Debuff(4).shown and not Buff(2).shown and not Buff(1).auraBorder.shown and not tip.shown)
Set(config,'maxDebuffs',0);Set(config,'maxBuffs',0);calls.slots=0;Preview(config)
assert(calls.slots==0 and not Buff(1).shown and not Debuff(1).shown)

New();auras.HARMFUL={Aura(1,'A'),Aura(2,'B',{[5]=0,[6]=0})};Enable()
calls={slots=0,bySlot=0,instances=0}
auras.HARMFUL[1][3],auras.HARMFUL[1][6]=3,145
local delta={updatedAuraInstanceIDs={1}}
for _=1,60 do env.TargetDebuffButton_Update();Frame()end
assert(calls.slots==0,'target of target updates do not rescan auras')
Fire('UNIT_AURA_DELTA','target',delta);Fire('UNIT_AURA_DELTA','target',delta)
delta.updatedAuraInstanceIDs[1]=99;Frame()
assert(calls.slots==0 and calls.instances==1 and Debuff(1).auraTimer.text=='45' and Debuff(1).auraCount.text==3)
Fire('UNIT_AURA_DELTA','party1',{isFullUpdate=true});Frame();assert(calls.slots==0)
now=101;Frame(.2);assert(Debuff(1).auraTimer.text=='44' and calls.slots==0 and calls.instances==1)
now=141;Frame(.2);assert(Debuff(1).auraTimer.green==.1)
now=146;Frame(.2);assert(not Debuff(1).auraTimer.shown and not driver.scripts.OnUpdate)
auras.HARMFUL[2][7]='party1';auras.HARMFUL={auras.HARMFUL[2],auras.HARMFUL[1]}
Fire('UNIT_AURA_DELTA','target',{updatedAuraInstanceIDs={2}});Frame()
assert(calls.slots==2 and Debuff(1).auraTexture.texture=='B')
Script(Debuff(1),'OnEnter');assert(tip~=env.GameTooltip and env.GameTooltip.lines[1]=='Caster: Priest')
auras.HARMFUL={};env.TargetFrame:Hide();Fire('PLAYER_TARGET_CHANGED')
assert(not env.GameTooltip.shown);Frame();assert(not Debuff(1).shown and not driver.scripts.OnUpdate)
env.TargetFrame:Show();calls.slots=0
Fire('UNIT_PET','party1');Frame();assert(calls.slots==0)
Fire('UNIT_PET','player');Frame();assert(calls.slots==2)
auras.HELPFUL={Aura(nil,'NoID',{guid='0x1',[7]=false})};Fire('UNIT_AURA_DELTA','target',{isFullUpdate=true});Frame()
Script(Buff(1),'OnEnter')
assert(env.GameTooltip.tip[1]==1 and not env.GameTooltip.tip[3] and env.GameTooltip.lines[1]=='Caster: Druid')

config=New()
auras.HARMFUL={Aura(1,'Other',{[7]='party1'}),Aura(2,'Pet',{[7]='pet'}),Aura(3,'Mine')}
auras.HELPFUL={Aura(4,'Own')}
Set(config,'debuffSize',17);Set(config,'ownDebuffSize',27);Set(config,'ownBuffSize',19)
config['Target Debuffs Resize Mine'],config['Target Auras Cooldown Sweeps'],config['Target Buffs Resize Mine']=1,1,1
auras.HELPFUL[2]=Aura(5,'Theirs',{[7]='party1'});Set(config,'buffSize',25)
Debuff(1).ShaguTweaks_border=env.CreateFrame('Frame')
Enable()
assert(Debuff(1).width==21 and Debuff(1).auraBorder.width==19 and Debuff(1).auraTexture.points[1][4]==2)
assert(Debuff(1).ShaguTweaks_border.points[1][4]==-1)
assert(Debuff(2).width==27 and Debuff(3).auraBorder.width==29 and Debuff(5).points[1][5]==-5)
assert(Buff(1).width==21 and Buff(1).auraBorder.width==21 and Buff(2).width==25 and Buff(6).points[1][5]==4)
assert(Debuff(2).sweep.start==100 and Debuff(2).sweep.duration==30 and Debuff(2).sweep.hideNumbers)
config['Target Buffs Resize Mine']=0
config['Target Debuffs Only Mine'],config['Target Auras Cooldown Sweeps'],config['Target Auras Countdown Text']=1,0,0
Preview(config)
assert(Buff(1).width==25)
assert(Debuff(1).auraTexture.texture=='Pet' and Debuff(1).auraIndex==2 and not Debuff(3).shown)
assert(not Debuff(2).sweep.shown and not Debuff(2).auraTimer.shown and not driver.scripts.OnUpdate)

config=New();config['Target Debuffs Resize Mine']=1
Set(config,'debuffSize',21);Set(config,'ownDebuffSize',27);Set(config,'debuffsPerRow',3);Set(config,'spacing',2)
auras.HELPFUL={};auras.HARMFUL={}
for i=1,12 do auras.HARMFUL[i]=Aura(i,'Debuff',{[7]=i==5 and 'player' or 'party1'})end
Enable()
local function Gap(upper,lower)return Debuff(upper):GetBottom()-Debuff(lower):GetBottom()-Debuff(lower).height end
assert(Debuff(1).points[1][5]==32 and Gap(1,4)==5 and Gap(4,7)==5 and Gap(7,10)==2,'only the line with the big icon grows')
assert(Gap(2,5)==2 and Gap(5,8)==2,'the big icon keeps the normal gap to both neighbours')
auras.HARMFUL[4][7],auras.HARMFUL[5][7]='player','party1';Fire('UNIT_AURA_DELTA','target',{isFullUpdate=true});Frame()
assert(Debuff(4).height==27 and Gap(1,4)==2 and Gap(4,7)==2,'a big first icon keeps the normal gap')
auras.HARMFUL[4][7]='party1';auras.HARMFUL[2][7]='player';Fire('UNIT_AURA_DELTA','target',{isFullUpdate=true});Frame()
assert(Debuff(1).points[1][5]==29 and Gap(2,5)==2 and Gap(4,7)==2,'the first line keeps its outer edge')

config=New();auras.HARMFUL={Aura(1,'A',{[6]=150})};config['Target Auras Cooldown Sweeps']=1;Enable()
assert(Debuff(1).sweep.start==100 and Debuff(1).sweep.duration==50,'an extended aura sweeps from now')
keys=true;Script(Debuff(1),'OnDragStart');cursorX=110
local moved,resolved=Debuff(1).sweep,0
moved.GetParent=function()return Debuff(1)end
moved.GetLeft=function()resolved=resolved+1;assert(config.TargetAuras.debuffX==10)end
Script(moved,'OnUpdate');assert(resolved==1,'a sweep lays out the move before it draws')
Fire('PLAYER_TARGET_CHANGED');assert(not moved.scripts.OnUpdate,'a target change ends the drag')
Frame();Script(Debuff(1),'OnDragStart');assert(moved.scripts.OnUpdate)
Script(Debuff(1),'OnDragStop');assert(not moved.scripts.OnUpdate)

config=New();auras.HELPFUL={Aura(1,'A',{[5]=0,[6]=0}),Aura(2,'B',{[5]=0,[6]=0})};Enable()
Script(Buff(2),'OnDragStart');assert(not driver.scripts.OnUpdate)
keys=true;Script(Buff(2),'OnDragStart');cursorX,cursorY=109,192;Frame()
assert(Buff(1).points[1][4]==14 and Buff(1).points[1][5]==-18 and config.TargetAuras.buffX==9)
Script(Buff(2),'OnDragStop');assert(not driver.scripts.OnUpdate and Debuff(1).points[1][4]==5)
Script(Buff(2),'OnDragStart');keys=false;Frame();assert(not driver.scripts.OnUpdate)
keys=true;Script(Buff(2),'OnMouseUp','RightButton')
assert(Buff(1).points[1][4]==5 and config.TargetAuras.buffX==nil)

New()
local test=env.ShaguTweaks.mods['Target Auras Test Mode']
assert(test.unavailable());Enable();assert(not test.unavailable() and not test.state.get())
test.state.set(true);Frame();assert(test.state.get() and Buff(32).shown)
test.state.set(false);Frame();assert(not Buff(1).shown)
local slash=env.SlashCmdList.TARGETAURAS
slash('test');Frame()
for i=1,32 do assert(Buff(i).shown)end;for i=1,16 do assert(Debuff(i).shown)end
Script(Buff(3),'OnEnter');assert(env.GameTooltip.text=='Test buff 3' and calls.instances==0)
slash('test 3 18');Frame();assert(Buff(5).shown and Buff(5).auraFilter=='HARMFUL' and not Buff(6).shown)
slash('test off');slash('test on');Frame();assert(Buff(5).shown and not Buff(6).shown)
slash('test off');Frame();assert(not Buff(1).shown and not driver.scripts.OnUpdate)
slash('test banana');assert(table.getn(env.messages)==1 and not driver.scripts.OnUpdate)

config=New();config={overwrites={}}
env.TargetFrameBuffDB={timers=false,highlight=true,onlymine=true,timerSize=12,maxBuffs=99,spacing=-1,buffOffsetX=7,debuffOffsetY=0/0}
env.ShaguTweaks.MigrateTargetAuras(config)
assert(config['Target Auras']==1 and config['Target Auras Countdown Text']==0 and config['Target Debuffs Only Mine']==1)
assert(config.overwrites['targetauras.timerSize']==12 and config.overwrites['targetauras.maxBuffs']==nil)
assert(config.overwrites['targetauras.spacing']==-1 and config.TargetAuras.buffX==7 and config.TargetAuras.debuffY==0)
assert(table.getn(env.messages)==1)
assert(config['Target Buffs Resize Mine']==nil)
config['Target Auras']=0;env.ShaguTweaks.MigrateTargetAuras(config)
assert(config['Target Auras']==0 and table.getn(env.messages)==1)
config.overwrites['targetauras.ownBuffSize']=24;env.ShaguTweaks.MigrateTargetAuras(config)
assert(config['Target Buffs Resize Mine']==1)
config['Target Buffs Resize Mine']=0;env.ShaguTweaks.MigrateTargetAuras(config)
assert(config['Target Buffs Resize Mine']==0)
config={overwrites={},['Target Buffs Resize Mine']=0}
env.TargetFrameBuffDB={ownBuffSize=27};env.ShaguTweaks.MigrateTargetAuras(config)
assert(config['Target Buffs Resize Mine']==1)
local module=env.ShaguTweaks.mods['Target Auras']
assert(module.conflicts=='TargetFrameBuff' and not module.unavailable());standalone=true;assert(module.unavailable())

config=New();config['Target Auras Countdown Text']=0
env.ShaguTweaks.mods['Target Auras']:enable();env.SlashCmdList.TARGETAURAS('resetpositions')
for _,f in ipairs(frames)do if f.events.UNIT_AURA_DELTA then driver=f end end
auras.HARMFUL={Aura(1,'DoT')};Frame();assert(not driver.scripts.OnUpdate)
Script(Debuff(1),'OnEnter');env.GameTooltip.tip=nil
Frame(.5);assert(env.GameTooltip.tip==nil);Frame(.6);assert(env.GameTooltip.tip[1]==1)
now=131;Frame(1);assert(not driver.scripts.OnUpdate,'an expired tooltip stops refreshing')
now=100;Script(Debuff(1),'OnEnter');assert(driver.scripts.OnUpdate)
Fire('PLAYER_TARGET_CHANGED');Frame();assert(not driver.scripts.OnUpdate,'a hidden tooltip stops refreshing')
calls.slots=0;Script(Debuff(1),'OnLeave');Frame();assert(not driver.scripts.OnUpdate)
env.ShaguTweaks.PreviewSettings(config);Frame();assert(calls.slots==0)

local stock
local function Castbar(count,size,totem,drag,percent,position,classic)
 config=New();if percent then config.overwrites['targetcastbar.scale']=percent end;config.TargetCastBarPosition=position
 config.castbarStyle=classic and 'classic' or 'tooltip'
 if size then Set(config,'debuffSize',size)end
 if drag then config.TargetAuras={debuffX=drag}end
 for i=1,count do auras.HARMFUL[i]=Aura(i,'D'..i)end
 local queue,API={},env.ShaguTweaks.API
 API.Defer=function(fn)table.insert(queue,fn)end
 API.UnitGUID=function()end
 API.GetCastInfo=function()return 'Cast','','','icon',100000,110000 end
 API.GetChannelInfo=function()end;API.GetCastDuration=function()return {}end
 env.C_Timer={NewTimer=function()return {Cancel=function()end}end}
 env.Enum={StatusBarInterpolation={},StatusBarTimerDirection={}}
 if totem then env.TargetofTargetFrame:Show()end
 if stock then stock()end
 env.Load('mods/castbar-style.lua');env.Load('mods/target-castbar.lua');env.ShaguTweaks.mods['Enemy Castbars']:enable()
 if not stock then Enable()end;for _,fn in ipairs(queue)do fn()end
 return env.ShaguTargetCastbar.positionY
end
assert(Castbar(0)==-4 and Castbar(4)==-4)
assert(Castbar(5)==-27,'the bar clears the second row from its first icon')
assert(Castbar(9)==-50 and Castbar(9,27)<-50 and Castbar(4,nil,true)==-24)
assert(Castbar(9,nil,nil,400)==-4,'rows dragged aside do not push the bar')
assert(env.ShaguTargetCastbar.rim and not env.ShaguTargetCastbar.border and env.ShaguTargetCastbar.texture.points[1][5]==0)
assert(Castbar(0,nil,nil,nil,nil,nil,true)==-6 and Castbar(8,nil,nil,nil,200,nil,true)==-46)
assert(env.ShaguTargetCastbar.border and not env.ShaguTargetCastbar.rim and env.ShaguTargetCastbar.texture.points[1][5]==2)
for percent=50,200,5 do for count=0,16 do
 for _,classic in ipairs({false,true})do
  local y,scale=Castbar(count,nil,nil,nil,percent,nil,classic),percent/100
  local low,high=y-(classic and 3 or 5)*scale,y+(classic and 17 or 15)*scale
  local left=env.TargetFrame:GetCenter()-12-95*scale
  for i=1,count do
   local b=Debuff(i);local bottom=b:GetBottom()
   assert(b:GetLeft()+b.width<=left or high<=bottom+.001 or low>=bottom+b.height-.001,'the bar overlaps a debuff')
  end
 end
end end
for _,percent in ipairs({50,150,200})do
 local scale=percent/100
 assert(Castbar(0,nil,nil,nil,percent)==11-15*scale,'the top of the bar stays in place')
 assert(Castbar(8,nil,nil,nil,percent)==-12-15*scale,'a scaled bar clears the second row')
 local bar=env.ShaguTargetCastbar
 assert(bar.scale==scale and bar.points[1][4]==-12/scale and bar.points[1][5]==bar.positionY/scale)
end
assert(Castbar(0,nil,nil,nil,5)==3.5 and env.ShaguTargetCastbar.scale==.5)
assert(Castbar(0,nil,nil,nil,900) and env.ShaguTargetCastbar.scale==2)
assert(Castbar(0,nil,nil,nil,200,{40,-60})==-60)
for _,f in ipairs(frames)do if f.events.MODIFIER_STATE_CHANGED then env.event='MODIFIER_STATE_CHANGED';keys=true;f.scripts.OnEvent()end end
keys=false
local mover=env.ShaguTweaksTargetCastBarMover
assert(mover.scale==2 and mover.points[1][4]==20 and mover.points[1][5]==-30)
local center=env.TargetFrame:GetCenter()
mover.GetEffectiveScale=function()return 2 end
mover.GetCenter=function()return (center+50)/2,0 end
mover.GetBottom=function()return -35 end
Script(mover,'OnMouseUp','LeftButton')
assert(config.TargetCastBarPosition[1]==50 and config.TargetCastBarPosition[2]==-70)
assert(mover.points[1][4]==25 and mover.points[1][5]==-35,'a dragged bar stays where it was dropped')
Castbar(4,nil,nil,nil,150,nil,true)
local pending={}
env.ShaguTweaks.API.Defer=function(fn)table.insert(pending,fn)end
for _,f in ipairs(frames)do if f.events.MODIFIER_STATE_CHANGED then env.event='MODIFIER_STATE_CHANGED';keys=true;f.scripts.OnEvent()end end
keys=false;mover=env.ShaguTweaksTargetCastBarMover
local before=mover.points[1][5]
for i=5,8 do auras.HARMFUL[i]=Aura(i,'D'..i)end
Fire('UNIT_AURA_DELTA','target',{isFullUpdate=true});Frame()
for _,fn in ipairs(pending)do fn()end
assert(mover.points[1][5]<before and mover.points[1][5]==env.ShaguTargetCastbar.positionY/1.5,'the marker follows aura changes')

stock=function()
 for i=1,5 do Buff(i):Hide()end
 for i=1,16 do Debuff(i):Hide()end
 Debuff(1):SetPoint('TOPLEFT',env.TargetFrame,'BOTTOMLEFT',5,32)
 Debuff(7):SetPoint('TOPLEFT',Debuff(1),'BOTTOMLEFT',0,-2)
 Buff(1):SetPoint('TOPLEFT',Debuff(7),'BOTTOMLEFT',0,-2);Buff(1):Show()
end
assert(Castbar(0)==-4)
assert(Castbar(0,nil,nil,nil,200)==-65,'a scaled bar clears the stock buffs')
local function Point(b)return b.points[1][4],b.points[1][5] end
config=New();env.ShaguTweaks.LiftTargetBuffs(10);Enable()
local x,y=Point(Buff(1));assert(x==5 and y==0)
x,y=Point(Debuff(1));assert(x==5 and y==32,'only the buffs make room for the threat tag')
config=New();auras.HELPFUL={Aura(1,'A')};Enable()
local layouts=0;env.ShaguTweaks.OnTargetAurasChanged=function()layouts=layouts+1 end
env.ShaguTweaks.LiftTargetBuffs(10);env.ShaguTweaks.LiftTargetBuffs(10)
x,y=Point(Buff(1));assert(y==0 and layouts==1)
keys,cursorX,cursorY=true,100,200;Script(Buff(1),'OnDragStart')
x,y=Point(Buff(1));assert(y==0,'the buffs do not jump when a drag starts')
cursorX,cursorY=103,204;Script(Buff(1),'OnDragStop')
x,y=Point(Buff(1));assert(x==8 and y==4 and config.TargetAuras.buffY==14)
Script(Buff(1),'OnMouseUp','RightButton')
x,y=Point(Buff(1));assert(x==5 and y==0);keys=false
config=New();config.TargetAuras={buffX=0,buffY=0};env.ShaguTweaks.LiftTargetBuffs(10);Enable()
x,y=Point(Buff(1));assert(y==0,'imported zero offsets still count as the default place')
config=New();config.TargetAuras={buffX=0,buffY=-20};env.ShaguTweaks.LiftTargetBuffs(10);Enable()
x,y=Point(Buff(1));assert(y==-30,'dragged buffs stay where they were dropped')
print('Target Auras: layout, scans, deltas, sizes, sweeps, tooltips, dragging, preview, import and castbar clearance passed')
