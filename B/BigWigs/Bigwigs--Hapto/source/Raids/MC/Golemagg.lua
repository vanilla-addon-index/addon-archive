
local module, L = BigWigs:ModuleDeclaration("Golemagg the Incinerator", "Molten Core")

module.revision = 30075
module.enabletrigger = module.translatedName
module.toggleoptions = {"ragers", "ragermarks", "enrage", "earthquake", "magma", "bosskill"}
module.wipemobs = {"Core Rager"}

L:RegisterTranslations("enUS", function() return {
	cmd = "Golemagg",

	enrage_cmd = "enrage",
	enrage_name = "Enrage Alert",
	enrage_desc = "Warn for Enrage",

	earthquake_cmd = "earthquake",
	earthquake_name = "Earthquake Alert",
	earthquake_desc = "Warn for Earthquake",
	
	ragers_cmd = "ragers",
	ragers_name = "Ragers Unchained Alert",
	ragers_desc = "Warn for Ragers Unchained (60%) and the Core Ragers' threat drops every 6 seconds",

	ragermarks_cmd = "ragermarks",
	ragermarks_name = "Mark the Core Ragers' targets",
	ragermarks_desc = "Once the Core Ragers are unchained, give each one a raid mark (Square, Moon, Triangle or Diamond, whichever is free) that follows the player it targets, so that player sees it. Raid leader or assist only; needs the DucielPerf DLL (or someone targeting the dogs). Cleared at the end of the fight.",

	magma_cmd = "magma",
	magma_name = "Magma Splash Alert",
	magma_desc = "Warn for Magma Splash",
	
	
	trigger_enrage = "Golemagg the Incinerator gains Enrage.", --CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS
	msg_enrage = "Golemagg is Enraged - Casting Earthquakes!",
	msg_enrageSoon = "Enrage Soon (at 25%) - Earthquake Soon",

	trigger_ragersUnchained = "Ragers Unchained",
	msg_ragersSoon = "Ragers Unchained Soon (at 60%)",
	msg_ragersUnchained = "Ragers Unchained - Core Ragers drop threat every 6 sec!",
	bar_threatDrop = "Core Rager threat drop",
	
	trigger_earthquake = "Golemagg the Incinerator's Earthquake", --CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE // CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE // CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE
	bar_earthquake = "Earthquake",
	
	trigger_magmaSplash = "You are afflicted by Magma Splash %((.+)%).", --CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE
	msg_magmaSplash = "Warning - High Magma Splash Stacks: ",
} end)

local timer = {
	earthquake = 3,
	threatDropFirst = 6.2, --public logs: first drop ~6s after Ragers Unchained
	threatDrop = 6, --public logs: drops every 6.0s, in step with the Unchained cast (65 kills)
}
local health = {
	ragersSoon = 65,
	ragers = 60, --Ragers Unchained at 59.2 - 60.2% Golemagg health (66 kills)
	enrageSoon = 30,
	enrage = 25, --OctoWoW: Enrage at 24.7 - 25.3% (66 kills); server script says 10%
}
local icon = {
	enrage = "spell_shadow_unholyfrenzy",
	earthquake = "spell_nature_earthquake",
	ragers = "ability_racial_bloodrage",
	threatDrop = "spell_nature_invisibilty",
	magmaSplash = "spell_fire_immolation",
}
local color = {
	earthquake = "Orange",
	threatDrop = "Red",
}
local syncName = {
	enrageSoon = "GolemaggEnrageSoon"..module.revision,
	enrage = "GolemaggEnrage"..module.revision,
	earthquake = "GolemaggEarthquake"..module.revision,
	ragersSoon = "GolemaggRagersSoon"..module.revision,
	ragers = "GolemaggRagersUnchained"..module.revision,
}

local enrageSoon = nil
local ragersSoon = nil
local ragersUnchained = nil

function module:OnEnable()
	--self:RegisterEvent("CHAT_MSG_SAY", "Event") --Debug
	
	self:RegisterEvent("UNIT_HEALTH")
	
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS", "Event") --trigger_enrage, trigger_ragersUnchained
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_BUFF", "Event") --trigger_ragersUnchained
	
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event") --trigger_earthquake
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event") --trigger_earthquake
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event") --trigger_earthquake
	
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event") --trigger_magmaSplash
	
	
	self:ThrottleSync(10, syncName.enrageSoon)
	self:ThrottleSync(10, syncName.enrage)
	self:ThrottleSync(1, syncName.earthquake)
	self:ThrottleSync(10, syncName.ragersSoon)
	self:ThrottleSync(30, syncName.ragers)
end

function module:OnSetup()
	self.started = nil
end

function module:OnEngage()
	enrageSoon = nil
	ragersSoon = nil
	ragersUnchained = nil
end

function module:OnDisengage()
	self:CancelScheduledEvent("GolemaggThreatDropStart")
	self:CancelScheduledEvent("GolemaggThreatDrop")
	self:StopRagerMarks()
end

-- Core Rager target marks. Once unchained, the dogs drop threat every 6 s and pick
-- new targets (logs: a new target every 1-5 s). Each dog gets one free mark that
-- the raid leader or an assist moves onto whichever player it targets (a mark is
-- on one unit at a time, so it leaves the previous target by itself).
local RAGER_NAME = "Core Rager"
local ragerMarkOrder = { 6, 5, 4, 3 } -- Square, Moon, Triangle, Diamond
local RAGER_SCAN = 0.3
local ragerMark = {}    -- dog guid -> its mark
local ragerTarget = {}  -- dog guid -> guid of the player marked for it
local ragerDogs = {}    -- dog guids, refreshed every few scans
local ragerScans = 0

local function markOf(unit)
	local ok, mark = pcall(GetRaidTargetIndex, unit)
	if ok then return mark end
	return nil
end

local function isPlayerGuid(guid)
	return type(guid) == "string" and string.sub(guid, 1, 6) == "0x0000"
end

-- the dog's target: DucielPerf reads any unit's target; else a raid member
-- targeting the dog gives it through raidNtargettarget
local function ragerTargetOf(dog)
	if type(DP_UnitTarget) == "function" then
		local ok, t = pcall(DP_UnitTarget, dog)
		if ok and type(t) == "string" and t ~= "" and t ~= "0x0000000000000000" then return t end
		if ok then return nil end
	end
	for i = 1, GetNumRaidMembers() do
		local ok, exists, g = pcall(UnitExists, "raid" .. i .. "target")
		if ok and exists and g == dog then
			local ok2, exists2, t = pcall(UnitExists, "raid" .. i .. "targettarget")
			if ok2 and exists2 then return t end
			return nil
		end
	end
	return nil
end

function module:StartRagerMarks()
	if not self.db.profile.ragermarks then return end
	if not (IsRaidLeader() or IsRaidOfficer()) then return end
	ragerMark, ragerTarget, ragerDogs, ragerScans = {}, {}, {}, 0
	self:ScheduleRepeatingEvent("GolemaggRagerMarks", self.UpdateRagerMarks, RAGER_SCAN, self)
	self:UpdateRagerMarks()
end

function module:StopRagerMarks()
	self:CancelScheduledEvent("GolemaggRagerMarks")
	if IsRaidLeader() or IsRaidOfficer() then
		for dog, target in pairs(ragerTarget) do
			if ragerMark[dog] and markOf(target) == ragerMark[dog] then pcall(SetRaidTarget, target, 0) end
		end
	end
	ragerMark, ragerTarget, ragerDogs = {}, {}, {}
end

function module:UpdateRagerMarks()
	-- the dogs: from DucielPerf every 3rd scan (about a second), else raid targets
	ragerScans = ragerScans + 1
	if math.mod(ragerScans, 3) == 1 then
		ragerDogs = {}
		if BigWigsAreas and BigWigsAreas.FindNearbyCreatures then
			ragerDogs = BigWigsAreas:FindNearbyCreatures(RAGER_NAME, 100)
		end
		if table.getn(ragerDogs) == 0 then
			local seen = {}
			for i = 1, GetNumRaidMembers() do
				local ok, exists, g = pcall(UnitExists, "raid" .. i .. "target")
				if ok and exists and g and not seen[g] and UnitName("raid" .. i .. "target") == RAGER_NAME
					and not UnitIsDead("raid" .. i .. "target") then
					seen[g] = true
					table.insert(ragerDogs, g)
				end
			end
		end
	end

	for _, dog in ipairs(ragerDogs) do
		local target = ragerTargetOf(dog)
		if isPlayerGuid(target) and target ~= ragerTarget[dog] then
			local mark = ragerMark[dog]
			if not mark then
				-- a mark free now: not on a raid member, Golemagg or a dog
				local used = {}
				for i = 1, GetNumRaidMembers() do
					local m = markOf("raid" .. i)
					if m then used[m] = true end
					m = markOf("raid" .. i .. "target") -- Golemagg, the dogs...
					if m then used[m] = true end
				end
				for _, other in pairs(ragerMark) do used[other] = true end
				for _, d in ipairs(ragerDogs) do
					local m = markOf(d)
					if m then used[m] = true end
				end
				for _, candidate in ipairs(ragerMarkOrder) do
					if not used[candidate] then mark = candidate break end
				end
			end
			if mark and pcall(SetRaidTarget, target, mark) then
				ragerMark[dog] = mark
				ragerTarget[dog] = target
			end
		end
	end
end

function module:UNIT_HEALTH(msg)
	if UnitName(msg) == module.translatedName then
		local healthPct = UnitHealth(msg) * 100 / UnitHealthMax(msg)
		if healthPct > health.enrage and healthPct <= health.enrageSoon and enrageSoon == nil and self.db.profile.enrage then
			self:Sync(syncName.enrageSoon)
		elseif healthPct > health.enrageSoon + 1 and enrageSoon == true then
			enrageSoon = nil
		elseif healthPct <= health.enrage and enrageSoon == nil then
			enrageSoon = true
		end

		if healthPct <= health.ragers and not ragersUnchained then
			self:Sync(syncName.ragers)
		elseif healthPct > health.ragers and healthPct <= health.ragersSoon and not ragersSoon then
			self:Sync(syncName.ragersSoon)
		end
	end
end

function module:Event(msg)
	if msg == L["trigger_enrage"] then
		self:Sync(syncName.enrage)

	elseif string.find(msg, L["trigger_ragersUnchained"]) then
		self:Sync(syncName.ragers)
	
	elseif string.find(msg, L["trigger_earthquake"]) then
		self:Sync(syncName.earthquake)
	
	elseif string.find(msg, L["trigger_magmaSplash"]) then
		local _,_, stacks, _ = string.find(msg, L["trigger_magmaSplash"])
		local stacksNum = tonumber(stacks)
		if stacksNum >= 12 then
			self:MagmaSplash(stacksNum)
		end
	end
end


function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.enrageSoon and self.db.profile.enrage then
		self:EnrageSoon()
	elseif sync == syncName.enrage and self.db.profile.enrage then
		self:Enrage()
	
	elseif sync == syncName.earthquake and self.db.profile.earthquake then
		self:Earthquake()

	elseif sync == syncName.ragersSoon then
		self:RagersSoon()
	elseif sync == syncName.ragers then
		self:RagersUnchained()
	end
end


function module:EnrageSoon()
	enrageSoon = true
	
	if UnitClass("Player") == "Warrior" or UnitClass("Player") == "Rogue" or UnitClass("Player") == "Paladin" or UnitClass("Player") == "Shaman" or UnitClass("Player") == "Druid" then
		self:Message(L["msg_enrageSoon"], "Attention", false, nil, false)
	end
end

function module:Enrage()
	enrageSoon = true
	
	self:WarningSign(icon.enrage, 1)
	self:Message(L["msg_enrage"], "Urgent", false, nil, false)
	self:Sound("Beware")
	self:Earthquake()
end

function module:Earthquake()
	self:Bar(L["bar_earthquake"], timer.earthquake, icon.earthquake, true, color.earthquake)
end

function module:RagersSoon()
	ragersSoon = true
	if self.db.profile.ragers and not ragersUnchained then
		self:Message(L["msg_ragersSoon"], "Attention", false, nil, false)
	end
end

function module:RagersUnchained()
	if ragersUnchained then return end
	ragersUnchained = true
	ragersSoon = true
	self:StartRagerMarks()

	if not self.db.profile.ragers then return end
	self:Message(L["msg_ragersUnchained"], "Important", false, nil, false)
	self:WarningSign(icon.ragers, 1)
	self:Sound("Alarm")

	-- threat drops are in step with the Unchained cast: ~6s after it, then every 6s
	self:Bar(L["bar_threatDrop"], timer.threatDropFirst, icon.threatDrop, true, color.threatDrop)
	self:ScheduleEvent("GolemaggThreatDropStart", function()
		self:ThreatDrop()
		self:ScheduleRepeatingEvent("GolemaggThreatDrop", self.ThreatDrop, timer.threatDrop, self)
	end, timer.threatDropFirst)
end

function module:ThreatDrop()
	self:Bar(L["bar_threatDrop"], timer.threatDrop, icon.threatDrop, true, color.threatDrop)
end

function module:MagmaSplash(rest)
	self:Message(L["msg_magmaSplash"]..rest)
	self:WarningSign(icon.magmaSplash, 0.7)
end
