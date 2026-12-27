local root=(arg[1] or '.') .. '/'
assert(loadfile(root..'mods/unitframes-classcolor.lua'))
local modules={}
ShaguTweaks={T=setmetatable({},{__index=function(t,k) return k end})}
function ShaguTweaks.GetGlobalEnv() return _G end
function ShaguTweaks:register(module) modules[module.title]=module; return module end
function ShaguTweaks.hooksecurefunc(object,name,callback)
 if type(object)=='string' then
  local original=_G[object]
  _G[object]=function(...) original(unpack(arg));name(unpack(arg)) end
  return
 end
 local original=object[name]; object[name]=function(self,a,b,c,d) original(self,a,b,c,d); callback(self,a,b,c,d) end
end
MAX_PARTY_MEMBERS=0
local deferred
function CreateFrame() return {SetScript=function(self,event,callback) if callback then deferred={frame=self,callback=callback} end end,Hide=function() end} end
function UnitClass() return 'Warlock','WARLOCK' end
function UnitExists() return true end
function TargetFrame_CheckFaction() end
local function texture()
 return {
  SetTexture=function(self,p) self.path=p end,
  SetTexCoord=function(self,...) self.coords=arg end,
  SetVertexColor=function(self,r,g,b,a) self.r=r end,
 }
end
PlayerFrameHealthBar={color={0,1,0,1}}
function PlayerFrameHealthBar:SetStatusBarTexture(path) self.path=path;self.color={1,1,1,1} end
function PlayerFrameHealthBar:GetStatusBarColor() return unpack(self.color) end
function PlayerFrameHealthBar:SetStatusBarColor(r,g,b,a) self.color={r,g,b,a} end
local expected='Interface\\AddOns\\ShaguTweaks\\img\\BlizzardRetailBar'
local function checkNameArt(mode, playerStrip, playerModern, targetModern)
 ShaguTweaks_config={unitFrameBigHealth=mode}
 PlayerFrameNameBackground=playerStrip and texture() or nil
 TargetFrameNameBackground=texture()
 TargetFrameNameBackground:SetVertexColor(.4,.7,.1,1)
 dofile(root..'mods/unitframes-classcolor.lua')
 modules['Modern Class Colors']:enable()
 assert(modules['Modern Class Colors'].category=='Interface')
 assert(string.find(modules['Modern Class Colors'].description,'tooltips',1,true))
 this=deferred.frame; deferred.callback(); this=nil
 if playerStrip then
  assert(PlayerFrameNameBackground.path==(playerModern and expected or nil))
  assert(PlayerFrameNameBackground.r==.53)
 end
 assert(TargetFrameNameBackground.path==(targetModern and expected or nil))
 if targetModern then
  assert(table.concat(TargetFrameNameBackground.coords,',')=='0,1,0,1')
 end
 assert(TargetFrameNameBackground.r==.4 and PlayerFrameHealthBar.path==expected)
 assert(PlayerFrameHealthBar.color[1]==0 and PlayerFrameHealthBar.color[2]==1)
end
checkNameArt('disabled',false,false,true)
checkNameArt('disabled',true,true,true)
checkNameArt('player',true,false,true)
checkNameArt('target',true,true,false)
checkNameArt('both',true,false,false)
print('Modern name artwork: standard name strips only, including target without player class colors')

local function healthBar()
 return { SetStatusBarColor=function(self,r,g,b) self.color={r,g,b} end }
end
local units={player='WARLOCK', pet='WARRIOR', party1='HUNTER', partypet1='WARRIOR'}
function UnitClass(unit) return units[unit],units[unit] end
local targetUnit
function UnitExists(unit) return units[unit=='target' and targetUnit or unit]~=nil end
function UnitIsUnit(first,second) return first=='target' and targetUnit==second end
function UnitIsPlayer(unit) return unit=='party1' end
function UnitIsPet(unit) return unit=='target' and targetUnit=='remotePet' end
function UnitOwnerGUID() return 'owner-guid' end
ShaguTweaks.API={UnitTokenFromGUID=function(guid) if guid=='owner-guid' then return 'party1' end end}
PetFrameHealthBar=healthBar()
PartyMemberFrame1PetFrameHealthBar=healthBar()
TargetFrameHealthBar=healthBar()
TargetFrameHealthBar:SetStatusBarColor(0,1,0)
function TargetFrameHealthBar:GetStatusBarColor() return unpack(self.color) end
MAX_PARTY_MEMBERS=1
local scripts={}
function CreateFrame() return {RegisterEvent=function() end, SetScript=function(_,k,v) scripts[k]=v end} end
modules['Pets Use Owner Class Color']:enable()
assert(PetFrameHealthBar.color[3]==.93 and PartyMemberFrame1PetFrameHealthBar.color[1]==.67)
PetFrameHealthBar:SetStatusBarColor(0,1,0)
assert(PetFrameHealthBar.color[3]==.93)
targetUnit='pet';TargetFrame_CheckFaction()
assert(TargetFrameHealthBar.color[3]==.93)
-- Big Health captures the setter and applies the faction tint through it.
local bigHealthSetter=TargetFrameHealthBar.SetStatusBarColor
bigHealthSetter(TargetFrameHealthBar,0,0,1,1)
assert(TargetFrameHealthBar.color[3]==.93)
targetUnit='partypet1';TargetFrame_CheckFaction()
assert(TargetFrameHealthBar.color[1]==.67)
units.remotePet='WARRIOR'
targetUnit='remotePet';TargetFrame_CheckFaction()
assert(TargetFrameHealthBar.color[1]==.67)
TargetFrameHealthBar:SetStatusBarColor(0,1,0)
units.npc='WARRIOR'
targetUnit='npc';TargetFrame_CheckFaction()
assert(TargetFrameHealthBar.color[2]==1 and TargetFrameHealthBar.color[3]==0)
units.party1='WARLOCK'
event,arg1='UNIT_PET','party1';scripts.OnEvent()
assert(PartyMemberFrame1PetFrameHealthBar.color[3]==.93)
units.partypet1=nil
PartyMemberFrame1PetFrameHealthBar:SetStatusBarColor(0,1,0)
assert(PartyMemberFrame1PetFrameHealthBar.color[2]==1)

function UnitReaction() return 5 end
function UnitIsPlayer() return false end
local name={GetFont=function() return 'font',12 end, SetFont=function() end}
PlayerFrame={name=name,CreateTexture=function()
 local strip=texture()
 strip.SetWidth=function() end;strip.SetHeight=function() end;strip.SetPoint=function() end
 strip.Hide=function(self) self.hidden=true end
 return strip
end}
TargetFrame={name=name}
TargetFrameNameBackground.Hide=function(self) self.hidden=true end
TargetFrameNameBackground.Show=function(self) self.hidden=false end
assert(not modules["Player's Name No Class Color"])
ShaguTweaks_config={unitFrameClassColors='name'}
modules['Unit Frame Class Colors']:enable()
assert(not PlayerFrameNameBackground.hidden and PlayerFrameNameBackground.r==.53)
assert(not TargetFrameNameBackground.hidden)
ShaguTweaks.ModernClassColors=nil
TargetFrame_CheckFaction()
assert(TargetFrameNameBackground.hidden)
print('Player name and pet options: hidden name strip keeps its class tint for Big Health, pet bars follow their owners')

-- Health Bar mode starts without the name hooks and leaves native NPC colors intact.
TargetFrame_CheckFaction=function() end
PlayerFrameNameBackground=nil
PlayerFrameHealthBar=healthBar()
TargetFrameHealthBar=healthBar()
PartyMemberFrame1HealthBar=healthBar()
for _,bar in ipairs({PlayerFrameHealthBar,TargetFrameHealthBar,PartyMemberFrame1HealthBar}) do
 function bar:GetStatusBarColor() return unpack(self.color) end
 bar:SetStatusBarColor(0,1,0)
end
units.party1='HUNTER'
function UnitClass(unit)
 local class=unit=='target' and units[targetUnit] or units[unit]
 return class,class
end
function UnitIsPlayer(unit) return unit=='party1' and units.party1~=nil or unit=='target' and targetUnit=='party1' end
RAID_CLASS_COLORS={WARLOCK={r=.5,g=.5,b=.8},HUNTER={r=.6,g=.8,b=.4}}
targetUnit='party1'
local healthColorModule=modules['Unit Frame Class Colors']
ShaguTweaks_config={unitFrameClassColors='disabled'}
healthColorModule:enable()
assert(PlayerFrameHealthBar.color[2]==1 and TargetFrameHealthBar.color[2]==1)
ShaguTweaks_config={unitFrameClassColors='health'}
healthColorModule:enable()
assert(not PlayerFrameNameBackground)
assert(PlayerFrameHealthBar.color[3]==.8 and TargetFrameHealthBar.color[1]==.6 and PartyMemberFrame1HealthBar.color[1]==.6)
TargetFrameHealthBar:SetStatusBarColor(.1,.2,.3)
assert(TargetFrameHealthBar.color[1]==.6)
targetUnit='npc';TargetFrame_CheckFaction()
assert(TargetFrameHealthBar.color[1]==.1 and TargetFrameHealthBar.color[3]==.3)
units.party1=nil;event='PARTY_MEMBERS_CHANGED';scripts.OnEvent()
assert(PartyMemberFrame1HealthBar.color[2]==1)
ShaguTweaks.ModernClassColors={WARLOCK={r=.53,g=.53,b=.93}}
event='PLAYER_ENTERING_WORLD';scripts.OnEvent()
assert(PlayerFrameHealthBar.color[3]==.93)

-- Hiding the player name never affects the grouped player frame.
dofile(root..'mods/unitframes-hide-player-name.lua')
local nameHidden=false
ShaguTweaks.PlayerFrameResourcesLayout={name={Hide=function() nameHidden=true end}}
ShaguTweaks_config={['Hide Player Frame Resources']=0}
modules['Hide Player Name']:enable();assert(not nameHidden)
ShaguTweaks_config['Hide Player Frame Resources']=1
modules['Hide Player Name']:enable();assert(nameHidden)
print('Hide Player Name: hide-resources guard passed')
-- Removed options must not be loaded or retain saved switches.
local file=assert(io.open(root..'ShaguTweaks.toc'));local toc=file:read('*a');file:close()
assert(not string.find(toc,'unitframes-hide-player-portrait.lua',1,true))
assert(not string.find(toc,'unitframes-standalone-player.lua',1,true))
file=assert(io.open(root..'main.lua'));local source=file:read('*a');file:close()
local first=assert(string.find(source,'  -- Gold numbers belong',1,true))
local last=assert(string.find(source,'  -- Recover the dropdown choice',first,true))
local retire=assert(loadstring(string.sub(source,first,last-1)))
ShaguTweaks_config={['Hide Player Portrait']=1,['Unit Frame Health Colors']=1,["Player's Name No Class Color"]=1,
 ['Hide Player Frame Resources']=1,['Personal Resource Display']=1}
retire()
assert(not ShaguTweaks_config['Hide Player Portrait'] and not ShaguTweaks_config['Unit Frame Health Colors'])
assert(not ShaguTweaks_config["Player's Name No Class Color"])
assert(ShaguTweaks_config['Hide Player Frame Resources']==1 and ShaguTweaks_config['Personal Resource Display']==1)
print('Removed player options: absent from manifest and saved toggles retired without changing current options')
