for _, path in ipairs({"commands.lua","curses.lua","ui.lua","settings.lua","core.lua","tests/combat_discovery.lua"}) do
	assert(loadfile(path))
end
local file = assert(io.open("commands.lua","r"))
local source = file:read("*a")
file:close()
L = {banish="banish"}
local unit = {}
Cursive = {curses={guids={mob=unit},banishWatch={}}}
local auras,dead
function UnitIsDead() return dead end
function GetUnitField() return auras end
Cursive.AuraFields = GetUnitField
local first = assert(string.find(source,"local crowdControlledSpellIds",1,true))
local last = assert(string.find(source,"local function isMobCrowdControlled",first,true))
assert(loadstring(string.sub(source,first,last-1)))()
local function check(time,list,id,pulse)
	auras=list
	local result,flash=Cursive.ControlWarning("mob",time)
	assert(result==id and flash==pulse)
end
check(0,{118},118)
check(1,{6358},6358)
check(2,{118,710},710)
check(22,{})
local own={spellID=18647,currentPlayer=true,start=30,duration=30}
unit.banish=own
check(31,{18647},18647)
unit.banish=nil
check(60,{},18647,true)
check(62,{},18647,true)
check(63,{})
unit.banish=own
check(31,{18647},18647)
check(42,{})
check(60,{})
check(59,{18647},18647)
check(60,{118},118)
check(61,{})
check(59,{18647},18647)
dead=true
check(60,{})
print("CC checks passed")
dead=false
local snapshot={count=0,rows={},expires={}}
local function observe(time,list)
	auras=list
	return Cursive.ControlWarning("mob",time,snapshot)
end
assert(observe(80,{6358})==6358)
assert(observe(80.1,{118,6358})==6358)
assert(observe(80.2,{6358,118})==6358)
assert(observe(80.3,nil)==6358)
assert(observe(80.4,{6358})==6358)
assert(not observe(80.7,{}))
snapshot.count=1
snapshot.rows[1]={id=118,expiration=83}
snapshot.expires[118]=83
assert(observe(81,nil)==118 and observe(82.95,{})==118)
assert(not observe(83,{}))
assert(observe(84,{118,710})==710)
dead=true
assert(not observe(84.05,{710}))
dead=false
assert(not observe(84.1,{}))
file=assert(io.open("ui.lua","r"))
source=file:read("*a"); file:close()
first=assert(string.find(source,"local ccTextures",1,true))
last=assert(string.find(source,"local function RenderAuras",first,true))
local show=assert(loadstring(string.sub(source,first,last-1).." return ShowControl"))()
local writes,shows,hides=0,0,0
local function noop() end
function GetSpellRecField(id) return id end
function GetSpellIconTexture(id) return id end
local marker={timer={SetText=noop,SetTextColor=noop,Show=noop,Hide=noop},
	icon={SetTexture=function() writes=writes+1 end},edge={SetTexture=noop},
	Show=function() shows=shows+1 end,Hide=function() hides=hides+1 end,SetAlpha=noop}
for i=1,100 do show(marker,118,nil,11-i/10) end
assert(writes==1 and shows==1 and hides==0)
show(marker,nil)
assert(hides==1)
print("CC dropout, ordering, expiry, death and stable texture tests passed")
