-- Actual production cost provider, display renderer and event hooks with Lua 5.0 mocks.
local f=assert(io.open('tests/test_stage1.lua','r')); local source=f:read('*a'); f:close()
local boundary=assert(string.find(source,'-- Load the entire real cache module',1,true))
local environment,loadIn,extract,run=assert(loadstring(string.sub(source,1,boundary-1)..' return environment, loadIn, extract, run'))()
local function setup(classic,nampower)
 local e=environment(false)
 e.active=classic; e.calls=0; e.scans=0; e.baseReads=0
 e.spellRankString='Rank '
 e.GetNumSpellTabs=function() return 1 end
 e.GetSpellTabInfo=function() return nil,nil,0,3 end
 local spells={{'Heal','Rank 1',101},{'Heal','Rank 2',102},{'Free','',103}}
 e.GetSpellName=function(slot) return unpack(spells[slot]) end
 e.GetSpellInfo=function(slot) local s=spells[slot]; return s[1],s[2],nil,e.infoCost or 100,e.funnel,0,0,0,0,s[3] end
 e.UnitExists=function() return true end
 e.C_Spell={GetSpellPowerCost=function(id) e.calls=e.calls+1; e.lastID=id; if e.nilCost then return nil end; return {{cost=e.cost or 80,type=e.powerType or 0}} end}
 e.IsClassicAPIActive=function(feature) return e.active and feature=='SpellCost' end
 e.HasModVersion=function() return nampower end
 e.Nampower_v3_0=3
 e.GetSpellIdForName=function(name) if name=='Unknown' then return nil end; return 101 end
 e.GetSpellRecField=function(id,field) e.baseReads=e.baseReads+1; if field=='manaCost' then return 150 end; return 1 end
 e.PowerTypeMap={[0]='mana',[1]='rage',[2]='focus',[3]='energy'}
 e.ClearTable=e.PTUtil.ClearTable
 e.ScanningTooltip={SetOwner=function() end,SetSpell=function() e.scans=e.scans+1 end}
 e._G={PTScanningTooltipTextLeft2={GetText=function() return '100 Mana' end}}
 e.ExtractResourceCost=function() return 100,'mana' end
 run(extract('libs/Util.lua','function ExtractSpellRank(', 'local resourceCostPatterns'),e)
 run(extract('libs/Util.lua','function GetSpellID(', '-- Returns the aura\'s name'),e)
 return e
end
for _, np in ipairs({false,true}) do
 local e=setup(true,np)
 assert(e.GetResourceCost('Heal(Rank 1)')==80 and e.lastID==101)
 for i=1,100 do assert(e.GetResourceCost('Heal(Rank 1)')==80) end
 assert(e.calls==1 and e.scans==0 and e.baseReads==0)
 assert(e.GetResourceCost('Heal')==80 and e.lastID==102)
 assert(e.GetResourceCost('Heal (Rank 1)')==80 and e.lastID==101)
 assert(e.GetResourceCost('Heal(Rank 9)')=='unknown')
 assert(e.GetResourceCost('Unknown')=='unknown')
 e.cost=60; e.MarkSpellCostCacheDirty(); assert(e.GetResourceCost('Heal')==60)
 e.powerType=1; e.cost=15; e.MarkSpellCostCacheDirty(); local c,r=e.GetResourceCost('Heal'); assert(c==15 and r=='rage')
 e.nilCost=true; e.infoCost=0; e.MarkSpellCostCacheDirty(); assert(e.GetResourceCost('Free')==0)
 e.infoCost=100; e.MarkSpellCostCacheDirty(); assert(e.GetResourceCost('Heal')==(np and 15 or 100))
 e.nilCost=false; e.funnel=true; e.MarkSpellCostCacheDirty(); assert(e.GetResourceCost('Heal')==(np and 15 or 100))
 e.funnel=false; e.active=false; e.MarkSpellCostCacheDirty(); assert(e.GetResourceCost('Heal')==(np and 15 or 100))
end
local e=setup(false,true); assert(e.GetResourceCost('Unknown')=='unknown')
for _, version in ipairs({0,12001,12002,12006}) do
 local e=environment(false); e.CLASSIC_API_VERSION=version; e.C_Spell={GetSpellPowerCost=function() end}; e.GetSpellInfo=function() end
 run(extract('libs/Util.lua','ClassicAPI = CLASSIC_API_VERSION', '-- Set by ApplyClassicAPIOptions'),e)
 assert((e.ClassicAPIFeatures.SpellCost and true or false)==(version>=12002))
 e.C_Spell=nil; run(extract('libs/Util.lua','ClassicAPI = CLASSIC_API_VERSION', '-- Set by ApplyClassicAPIOptions'),e)
 assert(not e.ClassicAPIFeatures.SpellCost)
end
print('PASS: ClassicAPI gate, exact/highest ranks, slot-to-ID mapping, cached calls, free/unknown and provider fallbacks')

local e=environment(false)
e.cost=40; e.resource='mana'; e.power=100; e.maxPower=100; e.powerType='mana'
e.GetResourceCost=function() return e.cost,e.resource end
e.UnitMana=function() return e.power end; e.UnitManaMax=function() return e.maxPower end
e.util={GetPowerType=function() return e.powerType end,StripColors=function(s) return s end,RoundNumber=function(v) return v end}
e.colorize=function(s) return tostring(s) end
e.PTOptions.SpellsTooltip={ShowManaCost=true,ShowManaPercentCost=true,HideCastsAbove=10,CriticalCastsLevel=1}
e.BindTypeTooltipColors={SPELL={1,1,1}}
e.tooltipPowerColors={mana={},rage={},energy={}}; e.tooltipCastsColors={Normal={},Critical={},Zero={}}; e.normalFontColor={}
run(extract('core/SpellsTooltip.lua','function _UpdateBindingDisplay(', 'function ApplySpellsTooltip('),e)
local binding={Type='SPELL',Data='Heal'}; local entry={}
e._UpdateBindingDisplay(binding,entry); assert(entry.Casts==2 and string.find(entry.Normal,'40',1,true))
e.cost=45; e._UpdateBindingDisplay(binding,entry); assert(entry.Casts==2 and string.find(entry.Normal,'45',1,true))
e.maxPower=200; e._UpdateBindingDisplay(binding,entry); assert(string.find(entry.Normal,'22.5%',1,true))
e.cost=0; e._UpdateBindingDisplay(binding,entry); assert(entry.Casts==-1 and entry.Normal=='Heal')
e.cost='unknown'; e._UpdateBindingDisplay(binding,entry); assert(string.find(entry.Normal,'Unknown',1,true))
e.cost=45; e._UpdateBindingDisplay(binding,entry); assert(entry.Casts==2 and not string.find(entry.Normal,'Unknown',1,true))
e.resource='rage'; e._UpdateBindingDisplay(binding,entry); assert(entry.Casts==0)
e.powerType='rage'; e._UpdateBindingDisplay(binding,entry); assert(entry.Casts==2)
print('PASS: cost/resource/max-power display changes, same casts-left, free/unknown transitions and form resources')

local e=environment(false); local p=e.Puppeteer
local dirty,redraw=0,0
e.PTUtil.MarkSpellCostCacheDirty=function() dirty=dirty+1 end
p.ReapplySpellsTooltip=function() redraw=redraw+1 end
p.IsRelevantUnit=function() return true end
p.UnitFrames=function() return function() end end
p.UnitFrameGroups={}
e.PuppeteerSettings={UpdateTrackedDebuffTypes=function() end}
e.PTUnit={Get=function() return {UpdateAuras=function() end} end}
loadIn('core/EventHandler.lua',e)
local function fire(frame,event,unit) e.event=event; e.arg1=unit; e.frames['PTEventHandler_'..frame]:GetScript('OnEvent')() end
fire('UNIT_MANA','UNIT_MANA','player'); assert(dirty==0)
fire('UNIT_MANA','UNIT_MAXMANA','player'); assert(dirty==1)
fire('UNIT_MANA','UNIT_DISPLAYPOWER','player'); assert(dirty==2)
fire('UNIT_INVENTORY_CHANGED','UNIT_INVENTORY_CHANGED','party1'); assert(dirty==2)
fire('UNIT_INVENTORY_CHANGED','UNIT_INVENTORY_CHANGED','player'); assert(dirty==3)
fire('SPELLS_CHANGED','SPELLS_CHANGED'); assert(dirty==4)
fire('CHARACTER_POINTS_CHANGED','PLAYER_LEVEL_UP'); assert(dirty==5)
fire('CHARACTER_POINTS_CHANGED','CHARACTER_POINTS_CHANGED'); assert(dirty==6)
fire('CHARACTER_POINTS_CHANGED','UPDATE_SHAPESHIFT_FORM'); assert(dirty==7)
fire('UNIT_AURA','UNIT_AURA','player'); assert(dirty==8)
assert(redraw>0)
print('PASS: actual cost invalidation events; ordinary mana ticks and other-player equipment do not invalidate')
