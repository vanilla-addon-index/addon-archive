
local module, L = BigWigs:ModuleDeclaration("Firelord", "Molten Core")

module.revision = 30001
module.enabletrigger = module.translatedName
module.toggleoptions = {"spawnmarks"}
module.trashMod = true
module.zonename = {
	AceLibrary("AceLocale-2.2"):new("BigWigs")["Molten Core"],
	AceLibrary("Babble-Zone-2.2")["Molten Core"],
}
module.defaultDB = {
	spawnmarks = true,
	bosskill = nil,
}

L:RegisterTranslations("enUS", function() return {
	cmd = "Firelord",

	spawnmarks_cmd = "spawnmarks",
	spawnmarks_name = "Mark Lava Spawns",
	spawnmarks_desc = "Put raid marks on the Lava Spawns the Firelords summon (kill them first): Skull, then Cross, Square, Moon, Triangle, Diamond, Circle, Star. A mark on a player or on another Lava Spawn is left alone; a mark on any other mob is taken. Raid leader or assist only; Lava Spawns are found through the DucielPerf DLL (all nearby), else through targets and nameplates (nameplates need SuperWoW).",
} end )

-- Firelords summon Lava Spawns (19392), which split (19569) and must die first.
-- While this module is enabled (someone targeted a Firelord) and you are in
-- combat, every second the raid leader or an assist marks each living, unmarked
-- Lava Spawn with the first free mark of this list. Free: not on a raid member
-- and not on another Lava Spawn; a mark on another mob (the pack's Firelord) is
-- taken, since the spawns are the kill priority.
local SPAWN_NAME = "Lava Spawn"
local spawnMarkOrder = { 8, 7, 6, 5, 4, 3, 2, 1 }
local SCAN_EVERY = 1

local function markOf(unit)
	local ok, mark = pcall(GetRaidTargetIndex, unit)
	if ok then return mark end
	return nil
end

local function addSpawn(list, token)
	local ok, exists, guid = pcall(UnitExists, token)
	if ok and exists and guid and UnitName(token) == SPAWN_NAME and not UnitIsDead(token) then
		list[guid] = true
	end
end

function module:OnEnable()
	self:ScheduleRepeatingEvent("FirelordSpawnMarks", self.MarkSpawns, SCAN_EVERY, self)
end

function module:OnSetup()
	self.started = nil
end

function module:OnEngage()
end

function module:OnDisengage()
	-- Disengage cancels every scheduled event: keep scanning (it is trash)
	self:ScheduleRepeatingEvent("FirelordSpawnMarks", self.MarkSpawns, SCAN_EVERY, self)
end

function module:CheckForWipe()
end

function module:MarkSpawns()
	if not self.db.profile.spawnmarks then return end
	if not UnitAffectingCombat("player") then return end
	if not (IsRaidLeader() or IsRaidOfficer()) then return end

	local spawns = {}
	if BigWigsAreas and BigWigsAreas.FindNearbyCreatures then
		for _, guid in ipairs(BigWigsAreas:FindNearbyCreatures(SPAWN_NAME, 100)) do
			spawns[guid] = true
		end
	end
	addSpawn(spawns, "target")
	addSpawn(spawns, "mouseover")
	for i = 1, GetNumRaidMembers() do
		addSpawn(spawns, "raid" .. i .. "target")
	end
	if SUPERWOW_VERSION then
		local frames = { WorldFrame:GetChildren() }
		for _, frame in ipairs(frames) do
			if frame.GetName then
				local ok, guid = pcall(frame.GetName, frame, 1)
				if ok and type(guid) == "string" and string.sub(guid, 1, 2) == "0x"
					and UnitName(guid) == SPAWN_NAME and not UnitIsDead(guid) then
					spawns[guid] = true
				end
			end
		end
	end
	if not next(spawns) then return end

	-- marks not to take: on raid members, and on other Lava Spawns
	local used = {}
	for i = 1, GetNumRaidMembers() do
		local m = markOf("raid" .. i)
		if m then used[m] = true end
	end
	for i = 1, GetNumPartyMembers() do
		local m = markOf("party" .. i)
		if m then used[m] = true end
	end
	local m = markOf("player")
	if m then used[m] = true end
	for guid in pairs(spawns) do
		local sm = markOf(guid)
		if sm then used[sm] = true end
	end

	for guid in pairs(spawns) do
		if not markOf(guid) then
			local mark = nil
			for _, candidate in ipairs(spawnMarkOrder) do
				if not used[candidate] then mark = candidate break end
			end
			if not mark then return end
			if pcall(SetRaidTarget, guid, mark) then used[mark] = true end
		end
	end
end
