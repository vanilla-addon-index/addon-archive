local registered = {}
local supportsFlags = true
local units = {
	mob = {attackable=true},
	idle = {attackable=true},
	friendly = {combat=true},
	dead = {combat=true, attackable=true, dead=true},
	playerEnemy = {combat=true, attackable=true, player=true},
}
local now = 1

Cursive = {nampower=true}
function CreateFrame()
	return {
		RegisterEvent=function(self, name)
			if name == "UNIT_FLAGS_GUID" and not supportsFlags then error("Unknown event") end
			registered[name] = true
		end,
		UnregisterAllEvents=function() registered = {} end,
		SetScript=function(self, name, fn) self[name] = fn end,
	}
end
function UnitExists(unit) return units[unit] ~= nil end
function UnitIsDead(unit) return units[unit].dead end
function UnitIsPlayer(unit) return units[unit].player end
function UnitAffectingCombat(unit) return units[unit].combat end
function UnitCanAttack(player, unit) return units[unit].attackable end
function GetTime() return now end

dofile("core.lua")
local core = Cursive.core
core.enable()
assert(registered.UNIT_FLAGS_GUID)

local function fire(name, guid)
	assert(registered[name])
	event, arg1, this = name, guid, core
	this.OnEvent()
end

fire("UNIT_FLAGS_GUID", "mob")
assert(core.guids.mob == nil)
units.mob.combat = true
fire("UNIT_FLAGS_GUID", "mob")
assert(core.guids.mob == 1)
now = 2
fire("UNIT_FLAGS_GUID", "mob")
assert(core.guids.mob == 1)
for _, guid in ipairs({"idle", "friendly", "dead", "playerEnemy", "missing"}) do
	fire("UNIT_FLAGS_GUID", guid)
	assert(core.guids[guid] == nil, guid)
end
core.disable()
assert(next(core.guids) == nil and next(registered) == nil)
supportsFlags = false
core.enable()
assert(not registered.UNIT_FLAGS_GUID)
fire("UNIT_COMBAT_GUID", "mob")
assert(core.guids.mob == 2)
print("Combat discovery tests passed")
