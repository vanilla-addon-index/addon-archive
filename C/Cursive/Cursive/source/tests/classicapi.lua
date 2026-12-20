local callbacks = {}
local auras = {}
local removed = 0
local pending = {}
Cursive = { nampower = true, db = {profile = {enabled=true,useclassicapi=true}},
	core = {addGuid=function() end},
	curses = {trackedCurseIds={[172]={name="corruption",rank=1}},guids={},pendingCast=pending} }
function Cursive.curses:ApplyCurse(id,guid,start,duration,confirmed)
	assert(confirmed)
	self.guids[guid] = self.guids[guid] or {}
	self.guids[guid].corruption = {currentPlayer=true,start=start,duration=duration}
end
function Cursive.curses:RemoveCurse(guid,name) self.guids[guid][name]=nil; removed=removed+1 end
local registered = {}
local supportsGuid = true
function CreateFrame()
	return {
		RegisterEvent=function(self, name)
			if name == "UNIT_AURA_GUID" and not supportsGuid then error("Unknown event") end
			registered[name] = true
		end,
		SetScript=function(self,key,fn) callbacks[key]=fn end,
	}
end
function UnitExists(unit) return true,"mob" end
function UnitIsUnit(a,b) return a==b end
function GetTime() return 100 end
function UnitDebuff() end
C_UnitAuras = {
	GetAuraSlots=function(unit,filter,a,b,out) for i=1,table.getn(auras) do out[i]=i end; return nil,table.getn(auras) end,
	UnitAuraBySlot=function(unit,slot) return unpack(auras[slot]) end,
	GetAuraDataByAuraInstanceID=function() end,
}
dofile("classicapi.lua")
auras[1]={"Corruption","icon",1,"Magic",18,118,"player",false,false,172}
assert(registered.UNIT_AURA_GUID and not registered.UNIT_AURA)
event, arg1 = "UNIT_AURA_GUID", "mob"
callbacks.OnEvent()
assert(Cursive.curses.guids.mob.corruption.start==100)
auras[1][6]=125
Cursive.ReconcileClassicAuras("target")
assert(Cursive.curses.guids.mob.corruption.start==107)
auras={}
Cursive.ReconcileClassicAuras("target")
assert(removed==1)
Cursive.curses.guids.mob.corruption={currentPlayer=true}
Cursive.ReconcileClassicAuras("target")
assert(Cursive.curses.guids.mob.corruption)
auras[1]={"Corruption","icon",1,"Magic",18,118,"party1",false,false,172}
Cursive.ReconcileClassicAuras("target")
assert(not Cursive.curses.guids.mob.corruption.classicConfirmed)
auras[1]={"Polymorph","icon",1,"Magic",20,115,"party1",false,false,118}
Cursive.InvalidateAuras("mob")
assert(Cursive.ControlExpiration("mob",118,100)==115)
assert(not Cursive.ControlExpiration("mob",118,116))
assert(not Cursive.ControlExpiration("mob",710,100))
C_UnitAuras=nil
Cursive.curses.guids.mob.banish={currentPlayer=true,spellID=710,start=98,duration=20}
assert(Cursive.ControlExpiration("mob",710,100)==118)
assert(not Cursive.ControlExpiration("other",710,100))
Cursive.ReconcileClassicAuras("target")
registered, supportsGuid = {}, false
dofile("classicapi.lua")
assert(registered.UNIT_AURA and not registered.UNIT_AURA_GUID)
print("ClassicAPI reconciliation tests passed")
