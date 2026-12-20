local file=assert(io.open("curses.lua","r"))
local src=file:read("*a"); file:close()
local function part(a,b)
	local first=assert(string.find(src,a,1,true))
	local last=assert(string.find(src,b,first,true))
	return string.sub(src,first,last-1)
end
local now,sounds,target=10,0,nil
function GetTime() return now end
function PlaySoundFile() sounds=sounds+1 end
function GetAppliedCurseSpellID(id) return id end
local handlers={}
Cursive={db={profile={showfailures=true,failuresound=true}},
	core={addGuid=function(g) target=g end},InvalidateAuras=function() end}
function Cursive:RegisterEvent(key,fn) handlers[key]=fn end
curses={guids={},inFlight={},failures={},conflagrateSpellIds={},travelTimeSpellIds={[6789]=true},
	trackedCurseIds={[172]={name="corruption"},[6789]={name="coil"}}}
function curses:GetCurseDuration() return 18 end
function curses:ShouldPlayResistSound(g) self.soundGuid=g end
local pending=assert(loadstring(part("local casting","-- I think depending")..
	part("-- player spell completions",'Cursive:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER"')..
	part("function curses:ApplyCurse","function curses:UpdateCurse").." return pending"))()
local go,miss=handlers.SPELL_GO_SELF,handlers.SPELL_MISS_SELF
go(0,6789,"player","a",0,1,0)
go(0,6789,"player","b",0,1,0)
assert(pending("a","coil") and pending("b","coil"))
miss("player","a",6789,2)
assert(not pending("a","coil") and pending("b","coil"))
assert(target=="a" and curses.soundGuid=="a" and sounds==1 and curses.failures.a.label=="RESIST")
miss("player","a",6789,2)
assert(sounds==1)
local old={currentPlayer=true,spellID=172,classicConfirmed=true,start=4,duration=18}
curses.guids.b={corruption=old}
go(0,172,"player","b",0,1,0)
assert(curses.guids.b.corruption.predictedAt==now)
miss("player","b",172,1)
assert(curses.guids.b.corruption==old and curses.failures.b.label=="MISS")
for code,label in pairs({[6]="EVADE",[7]="IMMUNE",[8]="IMMUNE",[11]="REFLECT"}) do
	miss("player","b",172,code)
	assert(curses.failures.b.label==label and curses.guids.b.corruption==old)
end
handlers.SPELL_START_SELF(0,172,"player","a",0,1500)
assert(pending("a","corruption"))
handlers.SPELL_FAILED_SELF(172)
assert(not pending("a","corruption") and pending("b","coil"))
now=16
assert(not pending("b","coil"))
print("Spell failures, target isolation, failed refresh and cast timeouts passed")

file=assert(io.open("ui.lua","r"))
src=file:read("*a"); file:close()
ui={}
local show,alert=assert(loadstring(part("local failureColors","local function CreateBar(").." return ShowFailure,UpdateFailureAlert"))()
local function noop() end
local function widget()
	return {SetAlpha=function(self,v) self.alpha=v end,SetTexture=noop,SetTextColor=noop,
		SetText=function(self,v) self.label=v end,GetStringWidth=function() return 40 end,
		GetHeight=function() return 20 end,SetWidth=noop,Show=function(self) self.visible=true end,
		Hide=function(self) self.visible=false end}
end
local bar={failure=widget()}
local f=bar.failure
f.icon,f.text,f.edge=widget(),widget(),widget()
local cfg=Cursive.db.profile
cfg.failureduration,cfg.failureflash,cfg.failuretext=1.5,true,true
show(bar,"RESIST","icon",0)
assert(f.visible and f.text.label=="RESIST")
show(bar,"MISS","icon",1.4)
assert(f.alpha<1 and f.text.label=="MISS")
show(bar,"MISS","icon",1.5)
assert(not f.visible)
cfg.failuretext=false
show(bar,"IMMUNE","icon",0)
assert(f.visible and f.text.label=="")
show(bar,nil)
assert(not f.visible)
cfg.failuretext=true
ui.rootBarFrame=bar
Cursive.curses=curses
curses.failures={}
curses.lastFailureGuid=nil
now=20
miss("player","a",6789,2)
assert(curses.lastFailureGuid=="a")
miss("player","b",172,1)
assert(curses.lastFailureGuid=="b")
alert(now)
assert(f.visible and f.text.label=="MISS")
curses.failures.b=nil
alert(now)
assert(not f.visible and not curses.lastFailureGuid)
miss("player","b",172,6)
alert(now+1)
assert(f.visible and f.text.label=="EVADE")
alert(now+1.5)
assert(not f.visible and not curses.failures.a and not curses.failures.b)
print("Failure alert above the GCD bar, latest target and expiry passed")
