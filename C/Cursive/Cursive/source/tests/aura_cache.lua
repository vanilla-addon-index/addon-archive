local now, scans, reads, continuation = 10, 0, 0
local data = {a={},b={}}
local function aura(id, source, expiration)
	return {id=id,source=source,expiration=expiration}
end
local callback
function CreateFrame()
	return { RegisterEvent=function() end, SetScript=function(_,_,fn) callback=fn end }
end
function UnitExists(unit)
	if unit=="player" then return true,"player-guid" end
	if unit=="target" then return true,"a" end
	if data[unit] then return true,unit end
end
function UnitIsUnit(a,b) return a==b end
function GetTime() return now end
function GetUnitField() reads=reads+1; return {118} end
function UnitDebuff(unit,i)
	if i==1 then return "Spell_Shadow_ShadowBolt" end
end
local function list(unit) return data[unit=="target" and "a" or unit] end
C_UnitAuras = {
	GetAuraSlots=function(unit,filter,unused,token,out)
		scans=scans+1
		local n=table.getn(list(unit))
		for i=1,n do out[i]=i end
		return continuation,n
	end,
	UnitAuraBySlot=function(unit,slot)
		local r=list(unit)[slot]
		return r.name or "name",r.icon or "icon",2,"Magic",18,r.expiration,r.source,false,false,r.id
	end
}
local curses={guids={},trackedCurseIds={[172]={name="corruption",rank=1}},pendingCast={}}
function curses:ApplyCurse(id,guid,start,duration,confirmed)
	assert(confirmed)
	self.guids[guid]={corruption={currentPlayer=true,spellID=id}}
	Cursive.InvalidateAuras(guid)
end
function curses:RemoveCurse(guid,name) self.guids[guid][name]=nil end
Cursive={nampower=true,curses=curses,db={profile={enabled=true,useclassicapi=true}},core={addGuid=function() end}}
dofile("classicapi.lua")
local pending=curses.pendingCast
data.a={aura(172,"party1",20),aura(172,"player",24),aura(17800,"party2",17)}
local s=Cursive.AuraSnapshot("a")
assert(s.count==3 and s.shadowEnd==17 and s.shadowStacks==2)
assert(curses.guids.a.corruption.start==6 and curses.pendingCast==pending)
assert(Cursive.HasPersonalDot(s,"corruption","icon"))
for i=1,100 do assert(Cursive.AuraSnapshot("a")==s) end
assert(scans==1)
Cursive.AuraFields("a"); Cursive.AuraFields("a")
assert(reads==1)
data.a[2].expiration=27
event,arg1="UNIT_AURA_GUID","a"
for i=1,20 do callback() end
assert(scans==1)
Cursive.FlushAuraEvents()
assert(scans==2 and curses.guids.a.corruption.start==9)
Cursive.AuraFields("a")
assert(reads==2)
data.a={aura(172,"party1",20),{}}
callback(); Cursive.FlushAuraEvents()
assert(curses.guids.a.corruption) -- incomplete slot
data.a={aura(172,"party1",20)}
continuation=42
callback(); Cursive.FlushAuraEvents()
assert(curses.guids.a.corruption)
continuation=nil
callback(); Cursive.FlushAuraEvents()
assert(not curses.guids.a.corruption and not s.shadowEnd)
assert(not Cursive.HasPersonalDot(s,"corruption","Abomination"))
data.b={aura(17800,"party1",18)}
assert(Cursive.AuraSnapshot("b").shadowEnd==18 and not s.shadowEnd)
now=12
data.b={}
assert(not Cursive.AuraSnapshot("b").shadowEnd)
data.a={{id=99999,icon="Interface\\Icons\\Spell_Shadow_ShadowBolt",expiration=19}}
Cursive.ReconcileClassicAuras("target")
assert(s.shadowMatch=="icon" and s.shadowEnd==19)
data.a={{id=99999,name="Shadow Vulnerability",expiration=21}}
Cursive.ReconcileClassicAuras("target")
assert(s.shadowMatch=="name" and s.shadowEnd==21)
data.a={}
Cursive.db.profile.notifyshadowvuln=true
C_UnitAuras.UnitAura=function(unit,i,filter)
	assert(unit=="target" and filter=="HARMFUL")
	if i==1 then return "proc","spell_shadow_shadowbolt",3,nil,9,20 end
end
Cursive.ReconcileClassicAuras("target")
assert(s.shadowMatch=="target lookup" and s.shadowEnd==20 and s.shadowStacks==3)
C_UnitAuras.UnitAura=function() end
Cursive.ReconcileClassicAuras("target")
assert(not s.shadowMatch and not s.shadowEnd)
Cursive.db.profile.useclassicapi=false
assert(Cursive.AuraSnapshot("b").shadowEnd==21)
now=13
assert(Cursive.AuraSnapshot("b").shadowEnd==21)
Cursive.DropAuras("b")
assert(Cursive.AuraSnapshot("b").shadowEnd==22)
print("Aura cache ownership, event batching, expiry and fallback tests passed")

Cursive.db.profile.useclassicapi=true
local api=C_UnitAuras
local instances={}
function api.GetAuraDataBySlot(unit,slot) return instances[slot] end
function api.GetAuraDataByAuraInstanceID(unit,id,buf) return instances[id] end
instances[1]={spellId=172,auraInstanceID=1,isHarmful=true,sourceGUID="player-guid",duration=18,expirationTime=29}
data.a={aura(172,"player",29)}
event,arg1,arg2="UNIT_AURA_DELTA","target",{isFullUpdate=true}
callback()
Cursive.AuraSnapshot("a")
local baseline=scans
assert(curses.guids.a.corruption.start==11)
instances[1].expirationTime=30
instances[2]={spellId=710,auraInstanceID=2,isHarmful=true,sourceGUID="other",duration=20,expirationTime=31}
arg2={addedAuraInstanceIDs={2},updatedAuraInstanceIDs={1}}
callback(); Cursive.FlushAuraEvents()
assert(scans==baseline and curses.guids.a.corruption.start==12 and s.banishMine==false)
arg2={removedAuraInstanceIDs={1}}
callback(); Cursive.FlushAuraEvents()
assert(scans==baseline and not curses.guids.a.corruption and s.count==1)
arg2={updatedAuraInstanceIDs={99}}
callback(); Cursive.FlushAuraEvents()
assert(scans==baseline+1)
print("Incremental aura refresh, ownership, removal and fallback passed")

local shared={}
local fields={a={0},b={0}}
function GetUnitField(guid)
	for k in pairs(shared) do shared[k]=nil end
	for k,v in pairs(fields[guid]) do shared[k]=v end
	return shared
end
now=20
fields.a={0}; fields.b={6724,0}
local ra=Cursive.AuraFields("a",true)
local rb=Cursive.AuraFields("b",true)
assert(ra[1]==0 and rb[1]==6724 and ra~=rb)
for i=1,10 do
	assert(Cursive.AuraFields("a")[1]==0)
	Cursive.AuraFields("b",true)
end
assert(Cursive.AuraFields("a",true)==ra and Cursive.AuraFields("b")==rb)
GetUnitField=function() end
assert(Cursive.AuraFields("a",true)==nil and Cursive.AuraFields("b")[1]==6724)
print("Raw aura reads stay per unit when Nampower reuses its table")

local file=assert(io.open("ui.lua","r"))
local source=file:read("*a"); file:close()
local first=assert(string.find(source,"local sortedNames,",1,true))
local last=assert(string.find(source,"local ccTextures",first,true))
local sort=assert(loadstring(string.sub(source,first,last-1).." return GetSortedCurses"))()
L=setmetatable({}, {__index=function(_,k) return k end})
local calls=0
function curses:TimeRemaining(row) calls=calls+1; return row.left end
local effects={a={start=1,left=9},b={start=2,left=4},c={start=0,left=-2}}
Cursive.db.profile.curseordering="Expiring soonest -> latest"
assert(table.concat(sort(effects))=="ba" and calls==3)
Cursive.db.profile.curseordering="Expiring latest -> soonest"
assert(table.concat(sort(effects))=="ab" and calls==6)
assert(table.getn(sort({}))==0)
print("Timer sorting and scratch reuse tests passed")
