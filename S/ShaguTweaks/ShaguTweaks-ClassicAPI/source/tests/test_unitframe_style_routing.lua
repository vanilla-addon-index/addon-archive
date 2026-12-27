local root=(arg[1] or '.')..'/'
local env=setmetatable({},{__index=getfenv(0)});env._G=env
local modules,hooks,frames,power,queries={},{},{},{player=0,target=0,party1=0},{}
local function texture(path)
 local t={path=path,shown=true,coords={0,0,0,1,1,0,1,1},writes=0,crops=0}
 function t:GetTexture()return self.path end
 function t:SetTexture(path)self.path=path;self.writes=self.writes+1 end
 function t:GetTexCoord()return unpack(self.coords)end
 function t:SetTexCoord(l,r,top,bottom)self.coords={l,top,l,bottom,r,top,r,bottom};self.crops=self.crops+1 end
 function t:SetAllPoints()end
 function t:IsShown()return self.shown end
 function t:Show()self.shown=true end
 function t:Hide()self.shown=false end
 return t
end
local function bar(unit)
 local f={unit=unit,fill=texture('original'),color={.2,.3,.4,1},writes=0}
 function f:GetStatusBarTexture()return self.fill end
 function f:SetStatusBarTexture(path)self.fill:SetTexture(path)end
 function f:GetStatusBarColor()return unpack(self.color)end
 function f:SetStatusBarColor(r,g,b,a)self.color={r,g,b,a};self.writes=self.writes+1 end
 function f:CreateTexture()return texture()end
 return f
end
env.PlayerFrameManaBar=bar('player');env.PlayerFrameAlternatePowerBar=bar('player')
env.TargetFrameManaBar=bar('target');env.PartyMemberFrame1ManaBar=bar('party1')
env.MAX_PARTY_MEMBERS=1
env.UnitExists=function(unit)queries[unit]=(queries[unit] or 0)+1;return true end
env.UnitPowerType=function(unit)return power[unit] or 0 end
env.UnitClass=function(unit)return 'Druid','DRUID' end
env.CreateFrame=function()
 local f={scripts={}}
 function f:SetScript(k,v)self.scripts[k]=v end
 function f:RegisterEvent()end
 function f:Hide()end
 table.insert(frames,f);return f
end
env.ShaguTweaks={T=setmetatable({},{__index=function(_,k)return k end}),API={RegisterUnitEvent=function(f,e)f:RegisterEvent(e)end},GetGlobalEnv=function()return env end}
function env.ShaguTweaks:register(m)modules[m.title]=m;return m end
env.ShaguTweaks.hooksecurefunc=function(obj,name,callback)
 if type(obj)=='string' then hooks[obj]=name;return end
 local old=obj[name];obj[name]=function(self,r,g,b,a)old(self,r,g,b,a);callback(self,r,g,b,a)end
end
local function load(path)local f=assert(loadfile(root..path));setfenv(f,env);f()end
load('mods/unitframes-classcolor.lua');modules['Modern Class Colors']:enable()
local player,alt,target,party=env.PlayerFrameManaBar,env.PlayerFrameAlternatePowerBar,env.TargetFrameManaBar,env.PartyMemberFrame1ManaBar
local function reset()
 queries={}
 for _,f in ipairs({player,alt,target,party})do f.writes=0;f.fill.writes=0 end
end
reset();hooks.UnitFrame_UpdateManaType({unit='target',manabar=target})
assert(queries.target==1 and not queries.player and not queries.party1)
assert(target.fill.writes==0 and target.writes==0,'unchanged styles must not repeat texture/tint writes')
-- Native overwrites are corrected even though the cached style key is stable.
target.fill.path='native';target.color={0,0,1,1};hooks.UnitFrame_UpdateManaType({manabar=target})
assert(target.fill.writes==1 and target.writes==1 and target.color[1]==1)
reset();target:SetStatusBarColor(.5,.5,.5,1)
assert(target.writes==2 and not queries.player and not queries.party1)
reset();target.color={.999997,.999997,.999997,.999997};hooks.UnitFrame_UpdateManaType(target)
assert(target.writes==0,'packed native white should not trigger repeated corrective writes')
-- A player form change updates the primary and fixed-mana secondary bar only.
reset();power.player=3;hooks.UnitFrame_UpdateManaType({unit='player'})
assert(queries.player==2 and not queries.target and not queries.party1)
assert(string.find(player.fill.path,'ModernPowerEnergyClass',1,true))
assert(string.find(alt.fill.path,'ModernPowerManaClass',1,true))
reset();hooks.UnitFrame_UpdateManaType({unit='raid40'});assert(not next(queries))
env.this={manabar=party};hooks.UnitFrame_UpdateManaType('party1');env.this=nil
assert(queries.party1==1 and not queries.player)
power.target=7;reset();hooks.UnitFrame_UpdateManaType(target);assert(target.fill.path=='original')
hooks.UnitFrame_UpdateManaType(target);assert(target.fill.writes==1)
-- Keep the explicit full startup refresh after other modules initialize.
reset();env.this=frames[1];frames[1].scripts.OnUpdate();env.this=nil
assert(queries.player==2 and queries.target==1 and queries.party1==1)

local classQueries,players,selfTarget={}, {},false
env.GetAddOnInfo=function()return 'ShaguTweaks','ShaguTweaks' end
env.UnitClass=function(unit)classQueries[unit]=(classQueries[unit] or 0)+1;return 'Druid','DRUID' end
env.UnitIsPlayer=function(unit)return players[unit]~=false end
env.UnitIsUnit=function(a,b)return a==b or selfTarget and ((a=='player' and b=='target')or(a=='target' and b=='player'))end
env.TargetofTarget_OnUpdate=function()end
env.ShaguTweaks.API.UnitGUID=function(unit)return unit..'guid' end
env.PlayerFrame={unit='player',portrait=texture('portrait')}
env.TargetFrame={unit='target',portrait=texture('portrait')}
env.TargetofTargetFrame={unit='targettarget',portrait=texture('portrait')}
for i=1,4 do env['PartyMemberFrame'..i]={unit='party'..i,portrait=texture('portrait')}end
load('mods/unitframes-classportrait.lua')
local portraitModule=modules['Unit Frame Portrait Style']
env.ShaguTweaks_config={unitFramePortraitStyle='default'}
local frameCount=table.getn(frames)
portraitModule:enable()
assert(table.getn(frames)==frameCount and not env.ShaguTweaks.ApplyUnitFramePortrait)
env.ShaguTweaks_config.unitFramePortraitStyle='class'
portraitModule:enable()
local events=frames[table.getn(frames)]
local function emit(name,unit)
 classQueries={};env.event,env.arg1=name,unit;events.scripts.OnEvent()
end
emit('PLAYER_ENTERING_WORLD')
assert(classQueries.player==1 and classQueries.target==1 and classQueries.party4==1)
emit('UNIT_PORTRAIT_UPDATE','party2');assert(classQueries.party2==1 and not classQueries.player and not classQueries.target)
local portrait=env.PartyMemberFrame2.portrait;local writes,crops=portrait.writes,portrait.crops
emit('UNIT_PORTRAIT_UPDATE','party2');assert(portrait.writes==writes and portrait.crops==crops)
emit('UNIT_PORTRAIT_UPDATE','raid40');assert(not next(classQueries))
selfTarget=true;emit('UNIT_PORTRAIT_UPDATE','player');assert(classQueries.player==1 and classQueries.target==1)
local tf=env.TargetFrame;tf.portrait.path='native';tf.portrait.coords={0,0,0,1,1,0,1,1}
hooks.UnitFrame_Update(tf);assert(string.find(tf.portrait.path,'UI-Classes-Circles',1,true))
tf.portrait.path='native';env.this=tf;hooks.UnitFrame_Update('target');env.this=nil
assert(string.find(tf.portrait.path,'UI-Classes-Circles',1,true))
players.target=false;tf.portrait.path='npc';hooks.UnitFrame_Update(tf)
assert(tf.portrait.path=='npc' and tf.portrait.coords[1]==0 and tf.portrait.coords[5]==1)
env.TargetofTarget_OnUpdate(.3)
assert(string.find(env.TargetofTargetFrame.portrait.path,'UI-Classes-Circles',1,true))
local guidReads=0
env.ShaguTweaks.API.UnitGUID=function()guidReads=guidReads+1 end
env.ShaguTweaks.API.eventutils=true
env.C_EventUtils={IsEventValid=function(name)return name=='UNIT_TARGET'end}
env.ShaguTweaks.API.RegisterUnitEvent=function(frame,name,unit)assert(unit=='target');frame:RegisterEvent(name)end
env.UnitExists=function()return true end
env.SetPortraitTexture=function(portrait)portrait:SetTexture('native NPC')end
local nativeChanged=false
env.TargetofTarget_OnUpdate=function()
 if nativeChanged then
  env.CURRENT_TARGETTARGET='New name'
  env.TargetofTargetFrame.portrait:SetTexture('native')
 end
end
portraitModule:enable()
events=frames[table.getn(frames)]
players.targettarget=false;emit('UNIT_TARGET','target')
assert(env.TargetofTargetFrame.portrait.path=='native NPC')
players.targettarget=true;emit('UNIT_TARGET','target')
assert(string.find(env.TargetofTargetFrame.portrait.path,'UI-Classes-Circles',1,true))
nativeChanged=true;env.TargetofTarget_OnUpdate(.3)
assert(string.find(env.TargetofTargetFrame.portrait.path,'UI-Classes-Circles',1,true) and guidReads==0)

local createFrame=env.CreateFrame
local visible,connected,unitAccepted=true,true,true
local modernCamera=true
env.CreateFrame=function(kind,_,parent)
 local frame=createFrame()
 if kind=='PlayerModel' then
  frame.parent=parent
  function frame:GetParent()return self.parent end
  function frame:SetParent(holder)self.parent=holder end
  function frame:SetFrameLevel(level)self.level=level end
  function frame:ClearAllPoints()self.points={} end
  function frame:SetPoint(...)table.insert(self.points,arg) end
  function frame:EnableMouse(value)self.mouse=value end
  function frame:Show()self.shown=true end
  function frame:Hide()self.shown=false end
  function frame:SetUnit(unit)self.bound=unit;self.binds=(self.binds or 0)+1;return unitAccepted end
  function frame:SetCamera(index)self.camera=index end
  if modernCamera then
   function frame:SetPortraitZoom(level)self.zoom=level end
   function frame:SetCamDistanceScale(scale)self.cameraDistance=scale end
  end
 elseif kind=='Frame' and parent then
  frame.parent=parent
  frame.ClearAllPoints=parent.ClearAllPoints
  frame.SetPoint=parent.SetPoint
  frame.SetFrameLevel=parent.SetFrameLevel
  frame.EnableMouse=parent.EnableMouse
  frame.Show,frame.Hide=parent.Show,parent.Hide
  function frame:CreateTexture(_,layer)
   local overlay=texture()
   overlay.layer=layer
   self.texture=overlay
   function overlay:SetAllPoints(anchor)self.anchor=anchor end
   return overlay
  end
 end
 return frame
end
env.UnitIsVisible=function()return visible end
env.UnitIsConnected=function()return connected end
local guid='first'
env.ShaguTweaks.API.UnitGUID=function(unit)return unit..guid end
local function makePortrait(parent)
 local art=texture('native')
 art.parent,art.alpha,art.shown=parent,.9,true
 function art:GetWidth()return 64 end
 function art:GetHeight()return 64 end
 function art:GetParent()return self.parent end
 function art:SetParent(holder)self.parent=holder end
 function art:IsShown()return self.shown end
 function art:Hide()self.shown=false end
 function art:Show()self.shown=true end
 return art
end
local function PortraitHolder(level)
 local parent={GetFrameLevel=function()return level end}
 function parent:CreateTexture(_, layer)
  local bg=makePortrait(self)
  bg.layer=layer
  function bg:ClearAllPoints()self.anchor=nil end
  function bg:SetAllPoints(anchor)self.anchor=anchor end
  function bg:SetVertexColor(...)self.color=arg end
  return bg
 end
 return parent
end
local holder=PortraitHolder(4)
env.TargetFrame={unit='target',portrait=makePortrait(holder)}
env.TargetofTargetFrame={unit='targettarget',portrait=makePortrait(holder)}
selfTarget=false
env.ShaguTweaks_config.unitFramePortraitStyle='animated'
portraitModule:enable()
events=frames[table.getn(frames)]
local function draw(model)
 env.this=model;model.scripts.OnUpdate();env.this=nil
 assert(model.scripts.OnUpdate==nil)
end
emit('PLAYER_TARGET_CHANGED')
local model=env.TargetFrame.ShaguTweaksPortraitModel
local art=env.TargetFrame.portrait
local thirdPartyFrame={unit='target',portrait=makePortrait(holder)}
hooks.UnitFrame_Update(thirdPartyFrame)
assert(not thirdPartyFrame.ShaguTweaksPortraitModel)
assert(model.shown and not model.mouse and art.shown and not model.background.shown and not model.edgeOverlay.shown)
assert(model.points[1][2]==art and model.points[1][3]=='CENTER')
assert(math.abs(model.points[1][4] + 24) < .0001)
assert(math.abs(model.points[1][5] - 23) < .0001)
assert(math.abs(model.points[2][5] + 24) < .0001)
draw(model)
assert(model.bound=='target' and model.zoom==1 and model.cameraDistance==.98 and not art.shown and art.alpha==.9 and model.binds==1)
local bg=model.background
assert(bg.shown and bg.layer=='BACKGROUND' and bg.anchor==art)
assert(bg.path=='Interface\\CharacterFrame\\TempPortraitAlphaMask')
assert(bg.color[1]==0 and bg.color[2]==0 and bg.color[3]==0 and bg.color[4]==1)
assert(model.edgeOverlay.parent==model and model.edgeOverlay.level==model.level+1)
local edgeTop,edgeBottom=model.edgeOverlay.points[1],model.edgeOverlay.points[2]
local padding=math.abs(model.points[1][4])*.1
assert(edgeTop[2]==model and edgeTop[4]==-padding and edgeTop[5]==padding+1)
assert(edgeBottom[2]==model and edgeBottom[4]==padding and edgeBottom[5]==-padding)
local fade=model.edgeOverlay.texture
assert(model.edgeOverlay.shown and fade.layer=='OVERLAY' and fade.anchor==model.edgeOverlay)
assert(string.find(fade.path,'PortraitEdgeFade',1,true))
art:Show()
assert(not art.shown)
hooks.UnitFrame_Update(env.TargetFrame)
assert(not model.scripts.OnUpdate)
guid='same-name-replacement'
emit('PLAYER_TARGET_CHANGED')
draw(model)
assert(model.binds==2)
local detached=PortraitHolder(9)
art:SetParent(detached)
assert(model.parent==detached and model.level==9 and model.edgeOverlay.level==10 and bg.parent==detached and bg.anchor==art)
visible=false;emit('UNIT_PORTRAIT_UPDATE','target')
assert(not model.shown and not bg.shown and not model.edgeOverlay.shown and art.shown and art.alpha==.9)
visible=true;connected=false;emit('UNIT_PORTRAIT_UPDATE','target')
assert(not model.shown and not bg.shown and art.shown)
connected=true;unitAccepted=false;emit('UNIT_PORTRAIT_UPDATE','target');draw(model)
assert(not model.shown and not bg.shown and art.shown)
unitAccepted=true
modernCamera=false
local focus={unit='focus',portrait=makePortrait(holder)}
env.ShaguTweaks.ApplyUnitFramePortrait(focus)
local focusModel=focus.ShaguTweaksPortraitModel
draw(focusModel)
assert(focusModel.camera==0 and focusModel.bound=='focus' and not focus.portrait.shown)
env.ShaguTweaks.ApplyUnitFramePortrait(focus,true)
assert(not focusModel.shown and not focusModel.background.shown and focus.portrait.shown)
local factory=env.CreateFrame
local supported=true
env.CreateFrame=function(kind,name,parent)
  local f=factory(kind,name,parent)
  if kind=='PlayerModel' then
    function f:SetPortraitClip(on)
      assert(self.bound and on)
      self.clipCalls=(self.clipCalls or 0)+1
      return supported
    end
  end
  return f
end
local function bind(frame)
  env.ShaguTweaks.ApplyUnitFramePortrait(frame)
  local p=frame.ShaguTweaksPortraitModel
  draw(p)
  return p
end
env.PlayerFrame={unit='player',portrait=makePortrait(holder)}
local p=bind(env.PlayerFrame)
assert(p.points[1][4]==-28.8 and p.points[1][5]==28.8 and not p.edgeOverlay.shown)
env.ShaguTweaks.ApplyUnitFramePortrait(env.PlayerFrame,true)
assert(not p.shown and p.portrait.shown)
bind(env.PlayerFrame)
assert(p.clipCalls==1 and not p.edgeOverlay.shown)
env.TargetFrame={unit='target',portrait=makePortrait(holder)}
local target=bind(env.TargetFrame)
guid='new-target'
bind(env.TargetFrame)
assert(target.clipCalls==1 and target.points[2][4]==28.8 and not target.edgeOverlay.shown)
supported=false
env.TargetFrame={unit='target',portrait=makePortrait(holder)}
local fallback=bind(env.TargetFrame)
assert(fallback.clipCalls==1 and fallback.points[1][4]==-24 and fallback.points[1][5]==23 and fallback.edgeOverlay.shown)
print('Unit-frame styling: affected power/portrait routing, startup refreshes, fixed druid mana, stable keys/live overwrite correction, packed-white tolerance, aliases and native hook contexts passed')

-- A 15-character UTF-8 name fits unchanged. Longer names retain a whole initial.
do
  local env = dofile("tests/fixtures/module_mock.lua")()
  local initial = string.char(195, 137)
  local name = initial .. "lder Stoneward"
  env.UnitName = function() return name end
  env.TargetFrame = {name = env.CreateFrame("Frame")}
  env.ShaguTweaks.API.RegisterUnitEvent = function(frame, name) frame:RegisterEvent(name) end
  env.Load("mods/unitframes-abbrev-names.lua")
  env.module:enable()
  assert(env.TargetFrame.name:GetText() == name)
  name = name .. "s"
  env.Invoke(env.frames[2], "OnEvent", "PLAYER_TARGET_CHANGED")
  assert(env.TargetFrame.name:GetText() == initial .. ". Stonewards")
end
