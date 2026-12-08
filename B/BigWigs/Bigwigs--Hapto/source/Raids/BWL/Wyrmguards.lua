
local module, L = BigWigs:ModuleDeclaration("Death Talon Wyrmguard", "Blackwing Lair")

module.revision = 20041
module.enabletrigger = {module.translatedName, "Death Talon Overseer"} -- Overseers carry the same vulnerability buffs
module.toggleoptions = {"vulnerability", "warstomp"}
module.trashMod = true

L:RegisterTranslations("enUS", function() return {
	cmd = "Wyrmguard",
	
	warstomp_cmd = "warstomp",
	warstomp_name = "War Stomp Alert",
	warstomp_desc = "Warn for War Stomp",
	
	vulnerability_cmd = "vulnerability",
	vulnerability_name = "Vulnerability",
	vulnerability_desc = "Warn for Vulnerability changes.",
	
	hit = "hits",
	crit = "crits",
	vuln_bar = "%s Vulnerability",
	
	warstomp_trigger = "Death Talon Wyrmguard's War Stomp",
	warstomp_bar = "War Stomp CD",
	
	vulnerability_direct_test = "^[%w]+[%s's]* ([%w%s:]+) ([%w]+) Death Talon Wyrmguard for ([%d]+) ([%w]+) damage%.[%s%(]*([%d]*)",
	vulnerability_dots_test = "^Death Talon Wyrmguard suffers ([%d]+) ([%w]+) damage from [%w]+[%s's]* ([%w%s:]+)%.[%s%(]*([%d]*)",
	vulnerability_message = "Vulnerability: %s!",
	
	fire = "Fire",
	frost = "Frost",
	shadow = "Shadow",
	nature = "Nature",
	arcane = "Arcane",
	
	curseofdoom = "Curse of Doom",
	ignite = "Ignite",
	starfire = "Starfire",
	thunderfury = "Thunderfury",
} end )

local timer = {
	warstomp = {8.5, 12.5},
	vulnerability = 599,
}

local icon = {
	warstomp = "Ability_WarStomp",
	vulnerability = "Spell_Shadow_BlackPlague",
	shadow = "spell_shadow_shadowbolt",
	fire = "Spell_Fire_Fire",
	frost = "Spell_Frost_ChillingBlast",
	nature = "spell_nature_healingtouch",
	arcane = "spell_nature_starfall",
}

local syncName = {
	warstomp = "WyrmguardWarstomp"..module.revision,
	vuln = "WyrmguardVuln"..module.revision, -- followed by the mob GUID: one throttle per mob
}

-- SuperWoW: the vulnerability is a buff on the mob (confirmed from Chronicle logs on
-- Death Talon Wyrmguard, Death Talon Overseer and Chromaggus); UnitBuff returns its spell id
local vulnSpells = {
	[22277] = "Fire",
	[22278] = "Frost",
	[22279] = "Shadow",
	[22280] = "Nature",
	[22281] = "Arcane",
}
local vulnMobs = {
	["Death Talon Wyrmguard"] = true,
	["Death Talon Overseer"] = true,
}
local vulnColor = {
	Nature = "green",
	Frost = "blue",
	Fire = "red",
	Arcane = "pink",
	Shadow = "black",
}
local trackedVulns = {} -- guid -> { school = , text = }
local schoolCount = {}  -- school -> number of bars already using that school

local raidMarkNames = {
	[1] = "Star",
	[2] = "Circle",
	[3] = "Diamond",
	[4] = "Triangle",
	[5] = "Moon",
	[6] = "Square",
	[7] = "Cross",
	[8] = "Skull",
}

local vulnerability = nil
local stompNumber = 1
local deathCount = 0

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE")
	self:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE", "PlayerDamageEvents")
	self:RegisterEvent("CHAT_MSG_SPELL_PET_DAMAGE", "PlayerDamageEvents")
	self:RegisterEvent("CHAT_MSG_SPELL_PARTY_DAMAGE", "PlayerDamageEvents")
	self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE", "PlayerDamageEvents")
	self:ThrottleSync(0.5, syncName.warstomp)
	self:StartVulnScan()
end

function module:StartVulnScan()
	if SUPERWOW_VERSION and self.db.profile.vulnerability then
		self:ScheduleRepeatingEvent("WyrmguardVulnScan", self.VulnScan, 0.5, self)
	end
end

local function ScanUnit(self, unit)
	if not UnitExists(unit) or not vulnMobs[UnitName(unit)] or UnitIsDead(unit) then return end
	local _, guid = UnitExists(unit)
	if not guid or trackedVulns[guid] then return end
	for i = 1, 32 do
		local texture, _, id = UnitBuff(unit, i)
		if not texture then break end
		if vulnSpells[id] then
			self:Sync(syncName.vuln .. guid .. " " .. vulnSpells[id] .. " " .. (GetRaidTargetIndex(unit) or 0))
			return
		end
	end
end

function module:VulnScan()
	ScanUnit(self, "target")
	ScanUnit(self, "mouseover")
	for i = 1, GetNumRaidMembers() do
		ScanUnit(self, "raid" .. i .. "target")
	end
	-- drop the bar of a mob once it's seen dead
	for guid, info in pairs(trackedVulns) do
		if not info.dead and UnitExists(guid) and UnitIsDead(guid) then
			info.dead = true
			self:RemoveBar(info.text)
		end
	end
end

function module:GuidVulnerability(guid, school, mark)
	if trackedVulns[guid] or not vulnColor[school] then return end
	schoolCount[school] = (schoolCount[school] or 0) + 1
	local text = format(L["vuln_bar"], school)
	if schoolCount[school] > 1 then
		text = text .. " " .. schoolCount[school]
	end
	trackedVulns[guid] = { school = school, text = text }

	-- the chat-damage guess would add a duplicate bar for this school
	if school == "Nature" then bwWyrmguardsNatureBar = true
	elseif school == "Frost" then bwWyrmguardsFrostBar = true
	elseif school == "Fire" then bwWyrmguardsFireBar = true
	elseif school == "Arcane" then bwWyrmguardsArcaneBar = true
	elseif school == "Shadow" then bwWyrmguardsShadowBar = true
	end

	-- click the bar to target that exact mob (needs SuperWoW on the clicker's side)
	local target = SUPERWOW_VERSION and guid or nil
	self:ClickBar(text, timer.vulnerability, icon[string.lower(school)], target, nil, true, vulnColor[school])
	-- live raid mark for SuperWoW users, mark at detection time for the others
	self:TriggerEvent("BigWigs_SetBarRaidMark", self, text, SUPERWOW_VERSION and guid or nil, mark)
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
	stompNumber = 1
	deathCount = 0
end

function module:OnEngage()
	bwWyrmguardsNatureBar = false
	bwWyrmguardsFrostBar = false
	bwWyrmguardsFireBar = false
	bwWyrmguardsArcaneBar = false
	bwWyrmguardsShadowBar = false

	vulnerability = nil
	trackedVulns = {}
	schoolCount = {}
	self:StartVulnScan() -- Disengage cancels scheduled events
end

function module:OnDisengage()
end

function module:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	if msg == string.format(UNITDIESOTHER, module.translatedName) then
		deathCount = deathCount + 1
		if deathCount >= 3 then
			BigWigs:CheckForBossDeath(msg, self)
		end
	end
end

function module:CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE(msg)
	if self.db.profile.vulnerability then
		local _, _, dmg, school, userspell, partial = string.find(msg, L["vulnerability_dots_test"])
		if dmg and school and userspell then
			if school == L["arcane"] then
				if partial and partial ~= "" then
					if tonumber(dmg)+tonumber(partial) >= 250 then
						self:IdentifyVulnerability(school)
					end
				else
					if tonumber(dmg) >= 250 then
						self:IdentifyVulnerability(school)
					end
				end
			elseif school == L["fire"] and not string.find(userspell, L["ignite"]) then
				if partial and partial ~= "" then
					if tonumber(dmg)+tonumber(partial) >= 400 then
						self:IdentifyVulnerability(school)
					end
				else
					if tonumber(dmg) >= 400 then
						self:IdentifyVulnerability(school)
					end
				end
			elseif school == L["nature"] then
				if partial and partial ~= "" then
					if tonumber(dmg)+tonumber(partial) >= 300 then
						self:IdentifyVulnerability(school)
					end
				else
					if tonumber(dmg) >= 300 then
						self:IdentifyVulnerability(school)
					end
				end
			elseif school == L["shadow"] then
				if string.find(userspell, L["curseofdoom"]) then
					if partial and partial ~= "" then
						if tonumber(dmg)+tonumber(partial) >= 3000 then
							self:IdentifyVulnerability(school)
						end
					else
						if tonumber(dmg) >= 3000 then
							self:IdentifyVulnerability(school)
						end
					end
				else
					if partial and partial ~= "" then
						if tonumber(dmg)+tonumber(partial) >= 500 then
							self:IdentifyVulnerability(school)
						end
					else
						if tonumber(dmg) >= 500 then
							self:IdentifyVulnerability(school)
						end
					end
				end
			end
		end
	end
end

function module:PlayerDamageEvents(msg)
	if self.db.profile.vulnerability then
		local _, _, userspell, stype, dmg, school, partial = string.find(msg, L["vulnerability_direct_test"])
		if stype and dmg and school then
			if school == L["arcane"] then
				if string.find(userspell, L["starfire"]) then
					if partial and partial ~= "" then
						if (tonumber(dmg)+tonumber(partial) >= 800 and stype == L["hit"]) or (tonumber(dmg)+tonumber(partial) >= 1200 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					else
						if (tonumber(dmg) >= 800 and stype == L["hit"]) or (tonumber(dmg) >= 1200 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					end
				else
					if partial and partial ~= "" then
						if (tonumber(dmg)+tonumber(partial) >= 600 and stype == L["hit"]) or (tonumber(dmg)+tonumber(partial) >= 1200 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					else
						if (tonumber(dmg) >= 600 and stype == L["hit"]) or (tonumber(dmg) >= 1200 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					end
				end
			elseif school == L["fire"] then
				if partial and partial ~= "" then
					if (tonumber(dmg)+tonumber(partial) >= 1300 and stype == L["hit"]) or (tonumber(dmg)+tonumber(partial) >= 2600 and stype == L["crit"]) then
						self:IdentifyVulnerability(school)
					end
				else
					if (tonumber(dmg) >= 1300 and stype == L["hit"]) or (tonumber(dmg) >= 2600 and stype == L["crit"]) then
						self:IdentifyVulnerability(school)
					end
				end
			elseif school == L["frost"] then
				if partial and partial ~= "" then
					if (tonumber(dmg)+tonumber(partial) >= 800 and stype == L["hit"])	or (tonumber(dmg)+tonumber(partial) >= 1600 and stype == L["crit"]) then
						self:IdentifyVulnerability(school)
					end
				else
					if (tonumber(dmg) >= 800 and stype == L["hit"]) or (tonumber(dmg) >= 1600 and stype == L["crit"]) then
						self:IdentifyVulnerability(school)
					end
				end
			elseif school == L["nature"] then
				if string.find(userspell, L["thunderfury"]) then
					if partial and partial ~= "" then
						if (tonumber(dmg)+tonumber(partial) >= 800 and stype == L["hit"]) or (tonumber(dmg)+tonumber(partial) >= 1200 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					else
						if (tonumber(dmg) >= 800 and stype == L["hit"]) or (tonumber(dmg) >= 1200 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					end
				else
					if partial and partial ~= "" then
						if (tonumber(dmg)+tonumber(partial) >= 900 and stype == L["hit"]) or (tonumber(dmg)+tonumber(partial) >= 1800 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					else
						if (tonumber(dmg) >= 900 and stype == L["hit"]) or (tonumber(dmg)>= 1800 and stype == L["crit"]) then
							self:IdentifyVulnerability(school)
						end
					end
				end
			elseif school == L["shadow"] then
				if partial and partial ~= "" then
					if (tonumber(dmg)+tonumber(partial) >= 1700 and stype == L["hit"]) or (tonumber(dmg)+tonumber(partial) >= 3400 and stype == L["crit"]) then
						self:IdentifyVulnerability(school)
					end
				else
					if (tonumber(dmg) >= 1700 and stype == L["hit"]) or (tonumber(dmg) >= 3400 and stype == L["crit"]) then
						self:IdentifyVulnerability(school)
					end
				end
			end
		end
	end
end

function module:Event(msg)
	if string.find(msg, L["warstomp_trigger"]) then
		self:Sync(syncName.warstomp)
	end
end

function module:BigWigs_RecvSync( sync, rest, nick )
	local _, _, vulnGuid = string.find(sync, "^" .. syncName.vuln .. "(0x%x+)$")
	if vulnGuid then
		if rest and self.db.profile.vulnerability then
			local _, _, school, mark = string.find(rest, "^(%a+)%s*(%d*)")
			mark = tonumber(mark)
			if mark == 0 then mark = nil end
			if school then
				self:GuidVulnerability(vulnGuid, school, mark)
			end
		end
		return
	end

	if sync == syncName.warstomp and self.db.profile.warstomp then
		self:WarStomp(stompNumber)
		stompNumber = stompNumber + 1
		if stompNumber >= 4 then
			stompNumber = 1
		end
	end
end
			
function module:WarStomp(number)
	self:IntervalBar(L["warstomp_bar"]..number, timer.warstomp[1], timer.warstomp[2], icon.warstomp)
end

function module:IdentifyVulnerability(school)
	if not self.db.profile.vulnerability or type(school) ~= "string" then return end
	-- SuperWoW reads the buff directly (VulnScan): skip the damage guess
	if SUPERWOW_VERSION then return end
	vulnerability = school

	local markIndex = GetRaidTargetIndex("Target")
	local markName = raidMarkNames[markIndex] or "No Icon"

	if vulnerability == "Nature" and bwWyrmguardsNatureBar == false then
		self:Bar(markName .. " " .. format(L["vuln_bar"], school), timer.vulnerability, icon.nature, true, "green")
		bwWyrmguardsNatureBar = true
	end
	if vulnerability == "Frost" and bwWyrmguardsFrostBar == false then
		self:Bar(markName .. " " .. format(L["vuln_bar"], school), timer.vulnerability, icon.frost, true, "blue")
		bwWyrmguardsFrostBar = true
	end
	if vulnerability == "Fire" and bwWyrmguardsFireBar == false then
		self:Bar(markName .. " " .. format(L["vuln_bar"], school), timer.vulnerability, icon.fire, true, "red")
		bwWyrmguardsFireBar = true
	end
	if vulnerability == "Arcane" and bwWyrmguardsArcaneBar == false then
		self:Bar(markName .. " " .. format(L["vuln_bar"], school), timer.vulnerability, icon.arcane, true, "pink")
		bwWyrmguardsArcaneBar = true
	end
	if vulnerability == "Shadow" and bwWyrmguardsShadowBar == false then
		self:Bar(markName .. " " .. format(L["vuln_bar"], school), timer.vulnerability, icon.shadow, true, "black")
		bwWyrmguardsShadowBar = true
	end
end

