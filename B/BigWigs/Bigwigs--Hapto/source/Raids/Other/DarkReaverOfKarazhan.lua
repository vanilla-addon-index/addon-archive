
local module, L = BigWigs:ModuleDeclaration("Dark Reaver of Karazhan", "Deadwind Pass")

module.revision = 30051
module.enabletrigger = module.translatedName
module.toggleoptions = {"forlornspirit", "lurkingshadow", "marklurking", "announcelurking", -1, "enrage", -1, "deterrence", "nimblereflexes", -1, "unbalancingstrike", "piercearmor", "bosskill"}
module.zonename = {
	AceLibrary("AceLocale-2.2"):new("BigWigs")["Outdoor Raid Bosses Zone"],
	AceLibrary("Babble-Zone-2.2")["Deadwind Pass"],
}

L:RegisterTranslations("enUS", function() return {
	cmd = "DarkReaverOfKarazhan",

	forlornspirit_cmd = "forlornspirit",
	forlornspirit_name = "Forlorn Spirit adds Alert",
	forlornspirit_desc = "Warn for Forlorn Spirit adds",

	lurkingshadow_cmd = "lurkingshadow",
	lurkingshadow_name = "Lurking Shadow adds Alert",
	lurkingshadow_desc = "Warn for Lurking Shadow adds",

	marklurking_cmd = "marklurking",
	marklurking_name = "Mark the Lurking Shadows",
	marklurking_desc = "Put a raid mark on each Lurking Shadow as it appears (Skull, Cross, Square... one per shadow). Done by the raid leader only, so marks don't clash. Needs SuperWoW; finds the shadow faster with the DucielPerf DLL.",

	announcelurking_cmd = "announcelurking",
	announcelurking_name = "Announce the Lurking Shadows",
	announcelurking_desc = "Announce each Lurking Shadow in raid warning with its mark and the class that can kill it, e.g. \"{skull} SHAMAN Lurking Shadow!\". Sent by the raid leader only.",
	msg_lurkingAnnounce = "%s%s Lurking Shadow!",

	enrage_cmd = "enrage",
	enrage_name = "Enrage Alert",
	enrage_desc = "Warns for Enrage",
	
	deterrence_cmd = "deterrence",
	deterrence_name = "Deterrence Alert",
	deterrence_desc = "Warns for Deterrence",
	
	nimblereflexes_cmd = "nimblereflexes",
	nimblereflexes_name = "Nimble Reflexes Alert",
	nimblereflexes_desc = "Warns for Nimble Reflexes",
	
	unbalancingstrike_cmd = "unbalancingstrike",
	unbalancingstrike_name = "Unbalancing Strike Alert",
	unbalancingstrike_desc = "Warns for Unbalancing Strike",
	
	piercearmor_cmd = "piercearmor",
	piercearmor_name = "Pierce Armor Alert",
	piercearmor_desc = "Warns for Pierce Armor",
	
	
		--4 adds, yells every 20secs, spawns 2sec * count later (1st = 2sec, 2nd = 4sec, 3rd = 6sec, 4th = 8sec... later)
	trigger_forlornSpiritSpawn = "Spirits, rise, and drive back this rabble!",--CHAT_MSG_MONSTER_YELL
	trigger_forlornSpiritSpawn2 = "Rise, spirits. Defend the Master's lands!",--CHAT_MSG_MONSTER_YELL
	bar_forlornSpiritSpawnCd = "4 Forlorn Spirit",
	msg_forlornSpiritSpawn = "4 Forlorn Spirit Spawned!",
	
		--shaman (no caps)
		--spawns a Lurking Shadow, can be killed by only THAT class
	trigger_lurkingShadowSpawn = "A (.+) shadow appears next to (.+)...",--CHAT_MSG_MONSTER_EMOTE
	bar_lurkingShadowSpawn = "Lurking Shadow",
	-- SHAMAN! --  Lurking Shadow!
	msg_lurkingShadowSpawn = " Lurking Shadow!",
	
	trigger_enrage = "Dark Reaver of Karazhan gains Furious Anger.",--CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS
	
		--25% dodge and parry, 10sec
	trigger_deterrence = "Dark Reaver of Karazhan gains Deterrence.",--CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS
	trigger_deterrenceFade = "Deterrence fades from Dark Reaver of Karazhan.",--CHAT_MSG_SPELL_AURA_GONE_OTHER
	bar_deterrence = "Deterrence 25% Dodge/Parry",
	
		--75% parry, 8sec
	trigger_nimbleReflexes = "Dark Reaver of Karazhan gains Nimble Reflexes.",--CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS
	trigger_nimbleReflexesFade = "Nimble Reflexes fades from Dark Reaver of Karazhan.",--CHAT_MSG_SPELL_AURA_GONE_OTHER
	bar_nimbleReflexes = "Reflexes 75% Parry",
	
		--6sec
	trigger_unbalancingStrike = "(.+) is afflicted by Unbalancing Strike.",--CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE // CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE
	trigger_unbalancingStrikeYou = "You are afflicted by Unbalancing Strike.",--CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE
	trigger_unbalancingStrikeFade = "Unbalancing Strike fades from (.+).",--CHAT_MSG_SPELL_AURA_GONE_SELF // CHAT_MSG_SPELL_AURA_GONE_PARTY // CHAT_MSG_SPELL_AURA_GONE_OTHER
	bar_unbalancingStrike = " Unbalancing",
	
		-- -50% or -75% armor, 20sec
	trigger_pierceArmor = "(.+) is afflicted by Pierce Armor.",--CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE // CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE
	trigger_pierceArmorYou = "You are afflicted by Pierce Armor.",--CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE
	trigger_pierceArmorFade = "Pierce Armor fades from (.+).",--CHAT_MSG_SPELL_AURA_GONE_OTHER
	bar_pierceArmor = " Pierce Armor",

	trigger_engage = "You desecrate the Master's lands with your filthy footsteps!",--CHAT_MSG_MONSTER_YELL
} end )


L:RegisterTranslations("zhCN", function() return {
	-- Wind汉化修复Turtle-WOW中文数据
	-- Last update: 2024-06-22
    cmd = "DarkReaverOfKarazhan",

    forlornspirit_cmd = "forlornspirit",
    forlornspirit_name = "弃灵警报",
    forlornspirit_desc = "弃灵增援时进行警告",

    lurkingshadow_cmd = "lurkingshadow",
    lurkingshadow_name = "潜伏暗影警报",
    lurkingshadow_desc = "潜伏暗影增援时进行警告",
    
    enrage_cmd = "enrage",
    enrage_name = "激怒警报",
    enrage_desc = "激怒出现时进行警告",
    
    deterrence_cmd = "deterrence",
    deterrence_name = "威慑警报",
    deterrence_desc = "威慑出现时进行警告",
    
    nimblereflexes_cmd = "nimblereflexes",
    nimblereflexes_name = "迅捷反射警报",
    nimblereflexes_desc = "迅捷反射出现时进行警告",
    
    unbalancingstrike_cmd = "unbalancingstrike",
    unbalancingstrike_name = "重压打击警报",
    unbalancingstrike_desc = "重压打击出现时进行警告",
    
    piercearmor_cmd = "piercearmor",
    piercearmor_name = "破甲警报",
    piercearmor_desc = "破甲出现时进行警告",
    
    
        --4 adds, yells every 20secs, spawns 2sec * count later (1st = 2sec, 2nd = 4sec, 3rd = 6sec, 4th = 8sec... later)
    trigger_forlornSpiritSpawn = "Spirits, rise, and drive back this rabble!",--CHAT_MSG_MONSTER_YELL
    trigger_forlornSpiritSpawn2 = "Rise, spirits. Defend the Master's lands!",--CHAT_MSG_MONSTER_YELL
    bar_forlornSpiritSpawnCd = "4个弃灵",
    msg_forlornSpiritSpawn = "4个弃灵已出现！",

        --shaman (no caps)
        --spawns a Lurking Shadow, can be killed by only THAT class
    trigger_lurkingShadowSpawn = "A (.+) shadow appears next to (.+)...",--CHAT_MSG_MONSTER_EMOTE
    bar_lurkingShadowSpawn = "潜伏暗影",
        -- SHAMAN! --  Lurking Shadow!
    msg_lurkingShadowSpawn = " 潜伏暗影！",
    
    trigger_enrage = "Dark Reaver of Karazhan gains Furious Anger.",--CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS

        --25% dodge and parry, 10sec
    trigger_deterrence = "Dark Reaver of Karazhan gains Deterrence.",--CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS
    trigger_deterrenceFade = "Deterrence fades from Dark Reaver of Karazhan.",--CHAT_MSG_SPELL_AURA_GONE_OTHER
    bar_deterrence = "威慑 25% 闪避/招架",
    
        --75% parry, 8sec
    trigger_nimbleReflexes = "Dark Reaver of Karazhan gains Nimble Reflexes.",--CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS
    trigger_nimbleReflexesFade = "Nimble Reflexes fades from Dark Reaver of Karazhan.",--CHAT_MSG_SPELL_AURA_GONE_OTHER
    bar_nimbleReflexes = "迅捷反射 75% 招架",

        --6sec
    trigger_unbalancingStrike = "(.+) is afflicted by Unbalancing Strike.",--CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE // CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE
    trigger_unbalancingStrikeYou = "You are afflicted by Unbalancing Strike.",--CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE
    trigger_unbalancingStrikeFade = "Unbalancing Strike fades from (.+).",--CHAT_MSG_SPELL_AURA_GONE_SELF // CHAT_MSG_SPELL_AURA_GONE_PARTY // CHAT_MSG_SPELL_AURA_GONE_OTHER
    bar_unbalancingStrike = " 重压打击",
    
        -- -50% or -75% armor, 20sec
    trigger_pierceArmor = "(.+) is afflicted by Pierce Armor.",--CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE // CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE
    trigger_pierceArmorYou = "You are afflicted by Pierce Armor.",--CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE
    trigger_pierceArmorFade = "Pierce Armor fades from (.+).",--CHAT_MSG_SPELL_AURA_GONE_OTHER
    bar_pierceArmor = " 破甲",

    trigger_engage = "You desecrate the Master's lands with your filthy footsteps!",--CHAT_MSG_MONSTER_YELL
    clickme = " >点击我！<",
    you = "you",
} end )
local timer = {
	--forlornSpiritSpawnCd = 22,
	lurkingShadowSpawn = 10,
	deterrence = 10,
	nimbleReflexes = 8,
	unbalancingStrike = 6,
	pierceArmor = 20,
}
local icon = {
	forlornSpiritSpawnCd = "spell_shadow_burningspirit",
	lurkingShadowSpawn = "ability_creature_poison_05",
	enrage = "Spell_Shadow_UnholyFrenzy",
	deterrence = "ability_whirlwind",
	nimbleReflexes = "ability_meleedamage",
	unbalancingStrike = "ability_warrior_decisivestrike",
	pierceArmor = "spell_shadow_vampiricaura",
}
local color = {
	forlornSpiritSpawnCd = "Black",
	lurkingShadowSpawn = "White",
	deterrence = "Orange",
	nimbleReflexes = "Green",
	unbalancingStrike = "Red",
	pierceArmor = "Blue",
}
local syncName = {
	forlornSpiritSpawn = "DrkForlornSpiritSpawn"..module.revision,
	lurkingShadowSpawn = "DrkLurkingShadowSpawn"..module.revision,
	enrage = "DrkEnrage"..module.revision,
	deterrence = "DrkDeterrence"..module.revision,
	deterrenceFade = "DrkDeterrenceFade"..module.revision,
	nimbleReflexes = "DrkNimbleReflexes"..module.revision,
	nimbleReflexesFade = "DrkNimbleReflexesFade"..module.revision,
	unbalancingStrike = "DrkUnbalancingStrike"..module.revision,
	unbalancingStrikeFade = "DrkUnbalancingStrikeFade"..module.revision,
	pierceArmor = "DrkPierceArmor"..module.revision,
	pierceArmorFade = "DrkPierceArmorFade"..module.revision,
}

local forlornCount = 0

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SAY", "Event")--Debug

	self:RegisterEvent("CHAT_MSG_MONSTER_YELL")--trigger_engage, trigger_addsSpawn
	self:RegisterEvent("CHAT_MSG_MONSTER_EMOTE")--trigger_lurkingShadowSpawn
	
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS", "Event")--trigger_enrage, trigger_deterrence, trigger_nimbleReflexes
	
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")--trigger_unbalancingStrikeYou, trigger_pierceArmorYou
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")--trigger_unbalancingStrike, trigger_pierceArmor
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")--trigger_unbalancingStrike, trigger_pierceArmor
	
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF", "Event")-- trigger_unbalancingStrikeFade, trigger_pierceArmorFade
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_PARTY", "Event")--trigger_unbalancingStrikeFade, trigger_pierceArmorFade
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER", "Event")--trigger_deterrenceFade, trigger_nimbleReflexesFade, trigger_unbalancingStrikeFade, trigger_pierceArmorFade
	
	self:ThrottleSync(10, syncName.forlornSpiritSpawn)
	self:ThrottleSync(1, syncName.lurkingShadowSpawn)
	self:ThrottleSync(3, syncName.enrage)
	self:ThrottleSync(3, syncName.deterrence)
	self:ThrottleSync(3, syncName.deterrenceFade)
	self:ThrottleSync(3, syncName.nimbleReflexes)
	self:ThrottleSync(3, syncName.nimbleReflexesFade)
	self:ThrottleSync(3, syncName.unbalancingStrike)
	self:ThrottleSync(3, syncName.unbalancingStrikeFade)
	self:ThrottleSync(3, syncName.pierceArmor)
	self:ThrottleSync(3, syncName.pierceArmorFade)
end

function module:OnSetup()
	self.started = nil
	self:LurkingShadowReset()
end

function module:OnEngage()
	if self.db.profile.forlornspirit then
		self:Bar(L["bar_forlornSpiritSpawnCd"], 22, icon.forlornSpiritSpawnCd, true, color.forlornSpiritSpawnCd)
	end
end

function module:OnDisengage()
end

function module:CHAT_MSG_MONSTER_YELL(msg, sender)
	if msg == L["trigger_engage"] then
		module:SendEngageSync()
	elseif msg == L["trigger_forlornSpiritSpawn"] or msg == L["trigger_forlornSpiritSpawn2"] then
		self:Sync(syncName.forlornSpiritSpawn)
	end
end

function module:CHAT_MSG_MONSTER_EMOTE(msg, sender)
	if string.find(msg, L["trigger_lurkingShadowSpawn"]) then
		local _,_, lurkingClass, lurkingPlayer = string.find(msg, L["trigger_lurkingShadowSpawn"])
		self:Sync(syncName.lurkingShadowSpawn .. " " .. lurkingClass)
		-- the raid leader marks and announces it, straight from the emote (the sync
		-- carries only the class, and every client sees the emote anyway)
		self:LurkingShadowMark(lurkingClass, lurkingPlayer)
	end
end

function module:Event(msg)
	if msg == "test" then
		module:SendEngageSync()
	elseif msg == L["trigger_forlornSpiritSpawn"] or msg == L["trigger_forlornSpiritSpawn2"] then
		self:Sync(syncName.forlornSpiritSpawn)
	end
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	if msg == L["trigger_enrage"] then
		self:Sync(syncName.enrage)
	
	elseif string.find(msg, L["trigger_deterrence"]) then
		self:Sync(syncName.deterrence)
	elseif string.find(msg, L["trigger_deterrenceFade"]) then
		self:Sync(syncName.deterrenceFade)
		
	elseif string.find(msg, L["trigger_nimbleReflexes"]) then
		self:Sync(syncName.nimbleReflexes)
	elseif string.find(msg, L["trigger_nimbleReflexesFade"]) then
		self:Sync(syncName.nimbleReflexesFade)
	
	
	
	elseif string.find(msg, L["trigger_unbalancingStrike"]) then
		local _,_, unbalTarget, _ = string.find(msg, L["trigger_unbalancingStrike"])
		self:Sync(syncName.unbalancingStrike .. " " .. unbalTarget)
		
	elseif string.find(msg, L["trigger_unbalancingStrikeYou"]) then
		self:Sync(syncName.unbalancingStrike .. " " .. UnitName("Player"))
		
	elseif string.find(msg, L["trigger_unbalancingStrikeFade"]) then
		local _,_, unbalFadeTarget, _ = string.find(msg, L["trigger_unbalancingStrikeFade"])
		if unbalFadeTarget == "you" then unbalFadeTarget = UnitName("Player") end
		self:Sync(syncName.unbalancingStrikeFade .. " " .. unbalFadeTarget)
		
		
		
	elseif string.find(msg, L["trigger_pierceArmor"]) then
		local _,_, pierceTarget, _ = string.find(msg, L["trigger_pierceArmor"])
		self:Sync(syncName.pierceArmor .. " " .. pierceTarget)
	
	elseif string.find(msg, L["trigger_pierceArmorYou"]) then
		self:Sync(syncName.pierceArmor .. " " .. UnitName("Player"))
		
	elseif string.find(msg, L["trigger_pierceArmorFade"]) then
		local _,_, pierceFadeTarget, _ = string.find(msg, L["trigger_pierceArmorFade"])
		if pierceFadeTarget == "you" then pierceFadeTarget = UnitName("Player") end
		self:Sync(syncName.pierceArmorFade .. " " .. pierceFadeTarget)
	end
end


function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.forlornSpiritSpawn and self.db.profile.forlornspirit then
		self:ForlornSpiritSpawn()
	elseif sync == syncName.lurkingShadowSpawn and rest then
		-- the leader may be out of the emote's range: the others' sync starts it too
		self:LurkingShadowMark(rest, nil)
		if self.db.profile.lurkingshadow then
			self:LurkingShadowSpawn(rest)
		end
	elseif sync == syncName.enrage and self.db.profile.enrage then
		self:Enrage()
	elseif sync == syncName.deterrence and self.db.profile.deterrence then
		self:Deterrence()
	elseif sync == syncName.deterrenceFade and self.db.profile.deterrence then
		self:DeterrenceFade()
	elseif sync == syncName.nimbleReflexes and self.db.profile.nimblereflexes then
		self:NimbleReflexes()
	elseif sync == syncName.nimbleReflexesFade and self.db.profile.nimblereflexes then
		self:NimbleReflexesFade()
	elseif sync == syncName.unbalancingStrike and rest and self.db.profile.unbalancingstrike then
		self:UnbalancingStrike(rest)
	elseif sync == syncName.unbalancingStrikeFade and rest and self.db.profile.unbalancingstrike then
		self:UnbalancingStrikeFade(rest)
	elseif sync == syncName.pierceArmor and rest and self.db.profile.piercearmor then
		self:PierceArmor(rest)
	elseif sync == syncName.pierceArmorFade and rest and self.db.profile.piercearmor then
		self:PierceArmorFade(rest)	
	end
end


function module:ForlornSpiritSpawn()
	self:RemoveBar(L["bar_forlornSpiritSpawnCd"])
	
	forlornCount = forlornCount + 1
	--on yell, 2 * forlornCount
	self:Bar(L["bar_forlornSpiritSpawnCd"], 2 * forlornCount, icon.forlornSpiritSpawnCd, true, color.forlornSpiritSpawnCd)
	
	--2s delay & 22sec total, 4-24, 6-26, 8-28
	self:DelayedBar(2 * forlornCount, L["bar_forlornSpiritSpawnCd"], 20, icon.forlornSpiritSpawnCd, true, color.forlornSpiritSpawnCd)
	self:DelayedMessage(2 * forlornCount, L["msg_forlornSpiritSpawn"], "Positive", false, nil, false)
end

function module:LurkingShadowSpawn(rest)
	self:Bar(rest.." "..L["bar_lurkingShadowSpawn"].." >Click Me!<", timer.lurkingShadowSpawn, icon.lurkingShadowSpawn, true, color.lurkingShadowSpawn)
	self:SetCandyBarOnClick("BigWigsBar "..rest.." "..L["bar_lurkingShadowSpawn"].." >Click Me!<", function(name, button, extra) TargetByName(extra, true) end, "Lurking Shadow")
	
	self:Message(rest..L["msg_lurkingShadowSpawn"], "Attention", false, nil, false)
	
	if string.lower(UnitClass("Player")) == rest then
		self:Sound("Beware")
		self:WarningSign(icon.lurkingShadowSpawn, 1)
	end
end

-- Lurking Shadows: each one can only be killed by the class named in its emote.
-- The raid leader marks each new one (SetRaidTarget on its GUID, SuperWoW) and
-- announces mark + class in raid warning. The shadow is looked for every
-- LURKING_SCAN_EVERY s for LURKING_SCAN s after the emote, among the mobs around
-- (DucielPerf), everyone's targets and the nameplates; with several unmarked, the
-- one nearest to the player it appeared next to. Not found in time: announced
-- without a mark.
local LURKING_NAME = "Lurking Shadow"
local LURKING_SCAN, LURKING_SCAN_EVERY = 6, 0.3
local LURKING_MARKS = { 8, 7, 6, 5, 4, 3, 2, 1 } -- Skull, Cross, Square, Moon, Triangle, Diamond, Circle, Star
local MARK_TEXT = { "{star}", "{circle}", "{diamond}", "{triangle}", "{moon}", "{square}", "{cross}", "{skull}" }
local shadowMarks = {}   -- shadow guid -> its mark
local lurkingRecent = {} -- class -> GetTime() it was handled (emote and syncs come together)
local lurkingCount = 0

local function alive(guid)
	local ok, exists = pcall(UnitExists, guid)
	if not (ok and exists) then return false end
	local okDead, dead = pcall(UnitIsDead, guid)
	return not (okDead and dead)
end

local function lurkingGuid(token)
	local ok, exists, guid = pcall(UnitExists, token)
	if ok and exists and guid and UnitName(token) == LURKING_NAME then return guid end
	return nil
end

-- every unmarked, living Lurking Shadow that can be seen now
local function unmarkedShadows()
	local found, seen = {}, {}
	local function add(guid)
		if guid and not seen[guid] and not shadowMarks[guid] and alive(guid) then
			seen[guid] = true
			table.insert(found, guid)
		end
	end
	if BigWigsAreas and BigWigsAreas.FindNearbyCreatures then
		for _, guid in ipairs(BigWigsAreas:FindNearbyCreatures(LURKING_NAME, 100)) do add(guid) end
	end
	add(lurkingGuid("target"))
	add(lurkingGuid("mouseover"))
	for i = 1, GetNumRaidMembers() do add(lurkingGuid("raid" .. i .. "target")) end
	-- nameplates: with SuperWoW a nameplate's GetName(1) is its unit's GUID
	if SUPERWOW_VERSION then
		local frames = { WorldFrame:GetChildren() }
		for _, frame in ipairs(frames) do
			if frame.GetName then
				local ok, guid = pcall(frame.GetName, frame, 1)
				if ok and type(guid) == "string" and string.sub(guid, 1, 2) == "0x" and UnitName(guid) == LURKING_NAME then
					add(guid)
				end
			end
		end
	end
	return found
end

-- the raid unit of the player the shadow appeared next to (the emote's name may
-- lose its last letters to the pattern's "..."), or nil
local function playerUnit(name)
	if not name or name == "" then return nil end
	if UnitName("player") == name then return "player" end
	local prefix = nil
	for i = 1, GetNumRaidMembers() do
		local n = UnitName("raid" .. i)
		if n == name then return "raid" .. i end
		if n and not prefix and string.sub(n, 1, string.len(name)) == name then prefix = "raid" .. i end
	end
	return prefix
end

-- the free mark first in LURKING_MARKS: not on a player, not on a living shadow
local function freeMark()
	local used = {}
	for guid, mark in pairs(shadowMarks) do
		if alive(guid) then used[mark] = true else shadowMarks[guid] = nil end
	end
	for i = 1, GetNumRaidMembers() do
		local m = GetRaidTargetIndex("raid" .. i)
		if m then used[m] = true end
	end
	for _, m in ipairs(LURKING_MARKS) do
		if not used[m] then return m end
	end
	return nil
end

function module:LurkingShadowAnnounce(class, mark)
	if not self.db.profile.announcelurking or not IsRaidLeader() then return end
	-- "{skull} SHAMAN Lurking Shadow!": {skull} and the like are turned into icons by
	-- the RaidIcon plugin
	SendChatMessage(string.format(L["msg_lurkingAnnounce"], mark and (MARK_TEXT[mark] .. " ") or "", string.upper(class)), "RAID_WARNING")
end

-- a new pull: no shadow marked or waiting
function module:LurkingShadowReset()
	if self.lurkingPending then
		for _, p in pairs(self.lurkingPending) do self:CancelScheduledEvent(p.id) end
	end
	self.lurkingPending = {}
	shadowMarks = {}
	lurkingRecent = {}
end

function module:LurkingShadowMark(class, playerName)
	if not class or not IsRaidLeader() then return end
	if not (self.db.profile.marklurking or self.db.profile.announcelurking) then return end
	local now = GetTime()
	if lurkingRecent[class] and now - lurkingRecent[class] < 4 then
		-- the same shadow again (the emote and the syncs): only learn whom it is next to
		if playerName and self.lurkingPending and self.lurkingPending[class] then
			self.lurkingPending[class].player = playerName
		end
		return
	end
	lurkingRecent[class] = now
	if not self.db.profile.marklurking then
		self:LurkingShadowAnnounce(class, nil)
		return
	end
	lurkingCount = lurkingCount + 1
	local id = "DrkLurkingMark" .. lurkingCount
	self.lurkingPending = self.lurkingPending or {}
	self.lurkingPending[class] = { player = playerName, id = id, ends = now + LURKING_SCAN }
	self:ScheduleRepeatingEvent(id, self.LurkingShadowScan, LURKING_SCAN_EVERY, self, class)
	self:LurkingShadowScan(class)
end

function module:LurkingShadowScan(class)
	local p = self.lurkingPending and self.lurkingPending[class]
	if not p then return end
	local candidates = unmarkedShadows()
	local pick = candidates[1]
	-- several new ones at once: the one nearest to the player it appeared next to
	local unit = playerUnit(p.player)
	if table.getn(candidates) > 1 and unit and type(DP_UnitWorldPosition) == "function" then
		local okP, px, py = pcall(DP_UnitWorldPosition, unit)
		if okP and px then
			local best = nil
			for _, guid in ipairs(candidates) do
				local ok, x, y = pcall(DP_UnitWorldPosition, guid)
				if ok and x then
					local d = (x - px) * (x - px) + (y - py) * (y - py)
					if not best or d < best then best, pick = d, guid end
				end
			end
		end
	end
	local mark = pick and freeMark()
	if pick and mark and pcall(SetRaidTarget, pick, mark) then
		shadowMarks[pick] = mark
		self:CancelScheduledEvent(p.id)
		self.lurkingPending[class] = nil
		self:LurkingShadowAnnounce(class, mark)
	elseif GetTime() >= p.ends then
		-- not found (out of sight, no SuperWoW): announce the class without a mark
		self:CancelScheduledEvent(p.id)
		self.lurkingPending[class] = nil
		self:LurkingShadowAnnounce(class, nil)
	end
end

function module:Enrage()
	self:WarningSign(icon.enrage, 0.7)
end

function module:Deterrence()
	self:Bar(L["bar_deterrence"], timer.deterrence, icon.deterrence, true, color.deterrence)
end

function module:DeterrenceFade()
	self:RemoveBar(L["bar_deterrence"])
end

function module:NimbleReflexes()
	self:Bar(L["bar_nimbleReflexes"], timer.nimbleReflexes, icon.nimbleReflexes, true, color.nimbleReflexes)
end

function module:NimbleReflexesFade()
	self:RemoveBar(L["bar_nimbleReflexes"])
end

function module:UnbalancingStrike(rest)
	self:Bar(rest..L["bar_unbalancingStrike"], timer.unbalancingStrike, icon.unbalancingStrike, true, color.unbalancingStrike)
end

function module:UnbalancingStrikeFade(rest)
	self:RemoveBar(rest..L["bar_unbalancingStrike"])
end

function module:PierceArmor(rest)
	self:Bar(rest..L["bar_pierceArmor"], timer.pierceArmor, icon.pierceArmor, true, color.pierceArmor)
end

function module:PierceArmorFade(rest)
	self:RemoveBar(rest..L["bar_pierceArmor"])
end
