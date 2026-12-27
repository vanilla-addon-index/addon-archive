local root=(arg[1] or '.')..'/'
local function Check(mode,player,target,classHealth,playerTarget,borderOverride)
 local mods,frames,hooks={},{},{}
 local methods={}
 local function obj() return setmetatable({height=12},{__index=methods}) end
 function methods:SetTexture(v) self.texture=v end
 function methods:SetHeight(v) self.height=v end
 function methods:SetPoint() end
 function methods:SetVertexColor(r,g,b,a) self.vertexColor={r,g,b,a} end
 function methods:GetVertexColor() return .2,.5,.8,0 end -- suppressed native name background
 function methods:GetTexCoord() return 0,0,0,1,1,0,1,1 end
 function methods:GetWidth() return 256 end
 function methods:SetWidth() end
 function methods:SetTexCoord() end
 function methods:Hide() self.hidden=true end
 function methods:SetScript(k,v) self[k]=v end
 function methods:RegisterEvent() end
 function methods:UnregisterAllEvents() end
 function methods:SetStatusBarColor(r,g,b,a) self.color={r,g,b,a} end
 for _,name in ipairs({'PlayerFrameTexture','PlayerStatusTexture','PlayerFrameHealthBar','PlayerFrameNameBackground','TargetFrameTexture','TargetFrameHealthBar','TargetFrameNameBackground'}) do _G[name]=obj() end
 ShaguTweaks={T=setmetatable({},{__index=function(t,k) return k end}),UITint={r=.5,g=.5,b=.5,a=1}}
 ShaguTweaks.UIBorderOverride=borderOverride
 if borderOverride then
  PlayerFrameTexture:SetVertexColor(.96,.55,.73,1)
  TargetFrameTexture:SetVertexColor(.96,.55,.73,1)
 end
 function ShaguTweaks:register(m) mods[m.title]=m;return m end
 hooksecurefunc=function(object,key,fn)
  if type(object)=='string' then hooks[object]=key
  else local original=object[key];object[key]=function(self,...) original(self,unpack(arg));fn(self,unpack(arg)) end end
 end
 GetAddOnInfo=function() return nil end
 IsResting=function() return false end
 UnitClassification=function() return 'elite' end
 UnitIsPlayer=function(unit) return unit=='target' and playerTarget end
 TargetFrame_CheckFaction=function() end
 CreateFrame=function() local f=obj();table.insert(frames,f);return f end
 dofile(root..'mods/unitframes-bighealth.lua')
 assert(not mods['Unit Frame Big Health for Player'] and not mods['Unit Frame Big Health for Target'])
 ShaguTweaks_config={unitFrameBigHealth=mode,unitFrameClassColors=classHealth and 'health'}
 mods['Unit Frame Big Health']:enable()
 assert(table.getn(frames)==((player or target) and 2 or 0))
 for _,f in ipairs(frames) do if f.OnUpdate then this=f;f.OnUpdate() end end
 assert(PlayerFrameHealthBar.height==(player and 30 or 12))
 assert(TargetFrameHealthBar.height==(target and 30 or 12))
 assert((PlayerFrameNameBackground.hidden or false)==player)
 assert((TargetFrameNameBackground.hidden or false)==target)
 assert((hooks.PlayerFrame_UpdateStatus~=nil)==player)
 assert((hooks.TargetFrame_CheckClassification~=nil)==target)
 if borderOverride then
  assert(PlayerFrameTexture.vertexColor[2]==.55 and TargetFrameTexture.vertexColor[2]==.55)
  assert(PlayerStatusTexture.vertexColor[2]==.5)
 end
 if player then
  PlayerFrameHealthBar:SetStatusBarColor(1,0,0,1) -- health loss triggers native recoloring
  assert(PlayerFrameHealthBar.color[1]==(classHealth and 1 or .2) and PlayerFrameHealthBar.color[4]==1)
 end
 if target then
  TargetFrameHealthBar:SetStatusBarColor(0,1,0,1)
  assert(TargetFrameHealthBar.color[2]==((classHealth and playerTarget) and 1 or .5) and TargetFrameHealthBar.color[4]==1)
 end
end
Check('disabled',false,false);Check('player',true,false);Check('target',false,true);Check('both',true,true)
Check('both',true,true,true,true);Check('both',true,true,true,false)
Check('both',true,true,true,false,{r=.96,g=.55,b=.73,a=1})
local env=dofile(root..'tests/fixtures/module_mock.lua')()
env.SlashCmdList={}
env.GetLocale=function() return 'enUS' end
env.ShaguTweaks_locale={enUS={}}
env.ShaguTweaks_translation={enUS={}}
env.Load(root..'main.lua')
local addon=env.ShaguTweaks
addon.API={IsSupportedRuntime=function() return true end}
addon.GetExpansion=function() return 'vanilla' end
local runs=0
addon:register({
 title='Unit Frame Big Health', enabled=true, expansions={vanilla=true},
 values={'disabled','target','player','both'},
 key='unitFrameBigHealth', default='disabled',
 enable=function() runs=runs+1 end,
})
local oldTitle, playerKey, targetKey='Unit Frame Big Health','Unit Frame Big Health for Player','Unit Frame Big Health for Target'
local function CheckMigration(config,expected)
 env.ShaguTweaks_config=config
 local before=runs
 env.Invoke(addon,'OnEvent','VARIABLES_LOADED')
 assert(config.unitFrameBigHealth==expected and runs==before+1)
 assert(config[oldTitle]==nil)
 assert(config[playerKey]==nil and config[targetKey]==nil)
end
CheckMigration({},'disabled')
CheckMigration({[oldTitle]=0},'disabled')
CheckMigration({[oldTitle]=1},'both')
CheckMigration({[oldTitle]=1,[playerKey]=0},'target')
CheckMigration({[playerKey]=1,[targetKey]=0},'player')
CheckMigration({[playerKey]=0,[targetKey]=1},'target')
CheckMigration({[playerKey]=1,[targetKey]=1},'both')
CheckMigration({[playerKey]=0,[targetKey]=0},'disabled')
CheckMigration({[playerKey]=1,[targetKey]=1,unitFrameBigHealth='target'},'target')
CheckMigration({[oldTitle]=0,unitFrameBigHealth='both'},'both')
CheckMigration({unitFrameBigHealth='invalid'},'disabled')
print('Big Health: all four option combinations, independent artwork/hooks and old-setting migration passed')
