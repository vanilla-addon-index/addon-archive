local reads, writes, loaded, enabled
local version, values
function GetNampowerVersion() return unpack(version) end
function GetCVar(name)
	reads = reads + 1
	if values[name] == nil then error("Unknown CVar " .. name) end
	return values[name]
end
function SetCVar(name, value)
	assert(values[name] ~= nil)
	writes = writes + 1
	values[name] = value
end
DEFAULT_CHAT_FRAME = {AddMessage=function() end}
function AceLibrary(name)
	if name == "AceLocale-2.2" then
		return {new=function() return {} end}
	end
	return {new=function()
		return {
			db={profile={enabled=true}},
			curses={LoadCurses=function() loaded=true end},
			core={enable=function() enabled=true end},
		}
	end}
end

local function startup(major, minor, cvars)
	version = {major, minor, 0}
	values = cvars
	reads, writes, loaded, enabled = 0, 0, false, false
	dofile("global.lua")
	Cursive:OnEnable()
	assert(loaded and enabled)
end

startup(4, 5, {})
assert(reads == 0 and writes == 0)
startup(4, 40, {})
assert(reads == 0 and writes == 0)
startup(2, 40, {NP_EnableSpellStartEvents="0", NP_EnableSpellGoEvents="0"})
assert(reads == 2 and writes == 2)
startup(3, 0, {NP_EnableSpellGoEvents="0"})
assert(reads == 2 and writes == 1 and values.NP_EnableSpellGoEvents == "1")
print("Nampower startup tests passed")
