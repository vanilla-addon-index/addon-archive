
local module, L = BigWigs:ModuleDeclaration("Baron Geddon", "Molten Core")

module.revision = 30075
module.enabletrigger = module.translatedName
module.toggleoptions = {"bomb", "inferno", "armageddon", "ignite", "icon", "drawareas", "bosskill"}
module.zonename = {
	AceLibrary("AceLocale-2.2"):new("BigWigs")["Molten Core"],
	AceLibrary("Babble-Zone-2.2")["Molten Core"],
}

L:RegisterTranslations("enUS", function() return {
	cmd = "Baron",
	
	bomb_cmd = "bomb",
	bomb_name = "Living Bomb Alert",
	bomb_desc = "Warn for Living Bomb",
	
	inferno_cmd = "inferno",
	inferno_name = "Inferno Alert",
	inferno_desc = "Warn for Inferno",
	
	armageddon_cmd = "armageddon",
	armageddon_name = "Armageddon Alert",
	armageddon_desc = "Warn for Armageddon",

	ignite_cmd = "ignite",
	ignite_name = "Ignite Mana Alert",
	ignite_desc = "Warn for Ignite Mana",

	icon_cmd = "icon",
	icon_name = "Raid Icon on Bomb",
	icon_desc = "Put a Raid Icon on the person who's the bomb. (Requires assistant or higher)",

	drawareas_cmd = "drawareas",
	drawareas_name = "Draw Danger Areas",
	drawareas_desc = "Draw the Living Bomb explosion (18 yd) around the bomb and Inferno (20 yd) around Geddon. Needs the DucielPerf DLL; does nothing without it.",
	
	
	trigger_bombYou = "You are afflicted by Living Bomb.", --CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE
	trigger_bombOther = "(.+) is afflicted by Living Bomb.", --CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE // CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE
	trigger_bombFade = "Living Bomb fades from (.+).", --CHAT_MSG_SPELL_AURA_GONE_SELF // CHAT_MSG_SPELL_AURA_GONE_PARTY // CHAT_MSG_SPELL_AURA_GONE_OTHER
	bar_bomb = " Bomb!",
	bar_bombCd = "Next Living Bomb",
	msg_bomb = " is the Bomb!",
	
	trigger_inferno = "Baron Geddon gains Inferno.", --CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS
	trigger_infernoFade = "Inferno fades from Baron Geddon.", --CHAT_MSG_SPELL_AURA_GONE_OTHER
	bar_infernoCd = "Inferno CD",
	bar_infernoSoon = "Inferno Soon...",
	bar_infernoChannel = "Inferno!",
	
	trigger_infernoYou = "Baron Geddon's Inferno hits you for", --CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE
	msg_infernoYou = "Get out of Inferno!",
	
	trigger_armageddon = "Baron Geddon is afflicted by Armageddon.", --CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE
	bar_armageddon = "Armageddon!",
	msg_armageddon = "Armageddon - Kill Baron Geddon!",
	
	trigger_ignite = "afflicted by Ignite Mana", --CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE // CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE // CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE
	trigger_ignite2 = "Ignite Mana was resisted", --CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE // CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE
	bar_igniteCd = "Ignite Mana CD",
	msg_ignite = "Ignite Mana - Dispel! (Classes with Mana only)",
} end)

local timer = {
	bomb = 8,
	-- MC Chronicle logs (Nov 2026): the first bomb 15.5-19.5 s after the pull (11),
	-- then 11.9-14.8 s apart (21)
	bombFirstCd = {15.5,19.5},
	bombCd = {11.9,14.8},

	infernoFirstCd = 18, --{18,24}, saw 21, 23.679
	infernoFirstSoon = 6,
	infernoChannel = 8,
	infernoCd = 10, --{10,16}, saw 11.766, 13.2
	infernoSoon = 6,
	
	
	armageddon = 8,
	
	firstIgniteCd = {10,15}, --saw 12.918
	igniteCd = {20,30}, --saw 27.381
}
local icon = {
	bomb = "inv_enchant_essenceastralsmall",
	inferno = "Spell_Fire_Incinerate",
	armageddon = "Spell_Fire_SelfDestruct",
	ignite = "Spell_Fire_Incinerate",
}
local color = {
	bomb = "Cyan",
	bombCd = "Cyan",
	
	infernoCd = "Black",
	infernoSoon = "Orange",
	infernoChannel = "Red",
	
	armageddon = "White",
	ignite = "Blue",
}
local syncName = {
	bomb = "GeddonBomb"..module.revision,
	bombFade = "GeddonBombStop"..module.revision,
	
	inferno = "GeddonInferno"..module.revision,
	infernoFade = "GeddonInfernoFade"..module.revision,
	
	armageddon = "Geddonarmageddon"..module.revision,
	ignite = "Geddonignite"..module.revision,
}

function module:OnEnable()
	--self:RegisterEvent("CHAT_MSG_SAY", "Event") --Debug
		
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event") --trigger_bombYou, trigger_ignite
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event") --trigger_bombOther, trigger_ignite
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event") --trigger_bombOther, trigger_ignite
	
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS", "Event") --trigger_inferno
	
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF", "Event") --trigger_bombFade
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_PARTY", "Event") --trigger_bombFade
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER", "Event") --trigger_bombFade, trigger_infernoFade

	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event") --trigger_infernoYou
	
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE", "Event") --trigger_armageddon
	
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event") --trigger_ignite2
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event") --trigger_ignite2


	self:ThrottleSync(5, syncName.bomb)
	self:ThrottleSync(3, syncName.bombFade)
	
	self:ThrottleSync(5, syncName.inferno)
	self:ThrottleSync(5, syncName.infernoFade)
	
	self:ThrottleSync(4, syncName.armageddon)
	self:ThrottleSync(4, syncName.ignite)
end

function module:OnSetup()
	self.started = nil
end

function module:OnEngage()
	if self.db.profile.inferno then
		self:Bar(L["bar_infernoCd"], timer.infernoFirstCd, icon.inferno, true, color.infernoCd)
		self:DelayedBar(timer.infernoFirstCd, L["bar_infernoSoon"], timer.infernoFirstSoon, icon.inferno, true, color.infernoSoon)
	end
	self:ScheduleInfernoSoonArea(timer.infernoFirstCd, timer.infernoFirstSoon)

	if self.db.profile.ignite then
		self:IntervalBar(L["bar_igniteCd"], timer.firstIgniteCd[1], timer.firstIgniteCd[2], icon.ignite, true, color.ignite)
	end

	if self.db.profile.bomb then
		self:IntervalBar(L["bar_bombCd"], timer.bombFirstCd[1], timer.bombFirstCd[2], icon.bomb, true, color.bombCd)
	end
end

function module:OnDisengage()
end

function module:Event(msg)
	if msg == L["trigger_bombYou"] then
		self:Sync(syncName.bomb .. " " .. UnitName("Player"))
	
	elseif string.find(msg, L["trigger_bombOther"]) then
		local _,_, bombPlayer,_ = string.find(msg, L["trigger_bombOther"])
		self:Sync(syncName.bomb .. " " .. bombPlayer)
		
	elseif string.find(msg, L["trigger_bombFade"]) then
		local _,_, bombFadePlayer,_ = string.find(msg, L["trigger_bombFade"])
		if bombFadePlayer == "you" then bombFadePlayer = UnitName("Player") end
		self:Sync(syncName.bombFade .. " " .. bombFadePlayer)
		
		
	elseif msg == L["trigger_inferno"] then
		self:Sync(syncName.inferno)
	
	elseif msg == L["trigger_infernoFade"] then
		self:Sync(syncName.infernoFade)
	
	elseif string.find(msg, L["trigger_infernoYou"]) and self.db.profile.inferno then
		self:InfernoYou()
		
	elseif msg == L["trigger_armageddon"] then
		self:Sync(syncName.armageddon)
		
	elseif string.find(msg, L["trigger_ignite"]) or string.find(msg, L["trigger_ignite2"]) then
		self:Sync(syncName.ignite)
	end
end


function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.bomb and rest and self.db.profile.bomb then
		self:Bomb(rest)
	elseif sync == syncName.bombFade and rest and self.db.profile.bomb then
		self:BombFade(rest)
	
	elseif sync == syncName.inferno and self.db.profile.inferno then
		self:Inferno()
	elseif sync == syncName.infernoFade and self.db.profile.inferno then
		self:InfernoFade()
	
	elseif sync == syncName.armageddon and self.db.profile.armageddon then
		self:Armageddon()
	
	elseif sync == syncName.ignite and self.db.profile.ignite then
		self:Ignite()
	end
end


-- Spell.dbc: Explosion (20476) radius 18 yd; Inferno damage (19698) radius 20 yd
local area = {
	-- aura: kept on the bomb until it goes off, also when Geddon dies first
	bomb = { shape = "circle", radius = 18, r = 1, g = 0.1, b = 0, fill = 0.15, edge = 0.9, aura = "Living Bomb" },
	inferno = { shape = "circle", radius = 20, r = 1, g = 0.45, b = 0, fill = 0.2, edge = 0.9 },
	-- the same range, faded, from "Inferno Soon" until it starts, to get out in time
	infernoSoon = { shape = "circle", radius = 20, r = 1, g = 0.45, b = 0, fill = 0.06, edge = 0.4 },
}

-- after `delay` s, the faded Inferno range for the "soon" window (+2 s margin;
-- removed when Inferno starts)
function module:ScheduleInfernoSoonArea(delay, window)
	self:CancelScheduledEvent("GeddonInfernoSoonArea")
	self:ScheduleEvent("GeddonInfernoSoonArea", function()
		self:DrawArea("infernoSoon", module.translatedName, area.infernoSoon, window + 2)
	end, delay)
end

function module:Bomb(rest)
	self:DrawArea("bomb" .. rest, rest, area.bomb, timer.bomb + 1)
	if self.db.profile.bomb then
		self:IntervalBar(L["bar_bombCd"], timer.bombCd[1], timer.bombCd[2], icon.bomb, true, color.bombCd)
	end
	self:Bar(rest..L["bar_bomb"], timer.bomb, icon.bomb, true, color.bomb)
	self:Message(rest..L["msg_bomb"], "Urgent", false, nil, false)
	
	if rest == UnitName("Player") then
		SendChatMessage(UnitName("Player").." is the Bomb!","SAY")
		self:WarningSign(icon.bomb, timer.bomb)
		self:Sound("RunAway")
	end
	
	if self.db.profile.icon and (IsRaidLeader() or IsRaidOfficer()) then
		for i=1,GetNumRaidMembers() do
			if UnitName("raid"..i) == rest then
				SetRaidTarget("raid"..i, 8)
			end
		end
	end
end

function module:BombFade(rest)
	self:RemoveArea("bomb" .. rest)
	self:RemoveBar(rest..L["bar_bomb"])
	
	if self.db.profile.icon and (IsRaidLeader() or IsRaidOfficer()) then
		for i=1,GetNumRaidMembers() do
			if UnitName("raid"..i) == rest then
				SetRaidTarget("raid"..i, 0)
			end
		end
	end
end

function module:Inferno()
	self:RemoveBar(L["bar_infernoCd"])
	self:CancelDelayedBar(L["bar_infernoSoon"])
	self:RemoveBar(L["bar_infernoSoon"])
	
	self:Bar(L["bar_infernoChannel"], timer.infernoChannel, icon.inferno, true, color.infernoChannel)
	self:CancelScheduledEvent("GeddonInfernoSoonArea")
	self:RemoveArea("infernoSoon")
	self:DrawArea("inferno", module.translatedName, area.inferno, timer.infernoChannel + 1)
end

function module:InfernoFade()
	self:RemoveArea("inferno")
	self:RemoveBar(L["bar_infernoChannel"])

	self:Bar(L["bar_infernoCd"], timer.infernoCd, icon.inferno, true, color.infernoCd)
	self:DelayedBar(timer.infernoCd, L["bar_infernoSoon"], timer.infernoSoon, icon.inferno, true, color.infernoSoon)
	self:ScheduleInfernoSoonArea(timer.infernoCd, timer.infernoSoon)
end

function module:InfernoYou()
	if UnitName("Target") == "Baron Geddon" and UnitName("TargetTarget") == UnitName("Player") then return end
	
	self:Message(L["msg_infernoYou"], "Personal", false, nil, false)
	self:Sound("Info")
	self:WarningSign(icon.inferno, 0.7)
end

function module:Armageddon()
	self:RemoveBar(L["bar_infernoCd"])
	self:CancelDelayedBar(L["bar_infernoSoon"])
	self:RemoveBar(L["bar_infernoSoon"])
	self:RemoveBar(L["bar_infernoChannel"])
	self:CancelScheduledEvent("GeddonInfernoSoonArea")
	self:RemoveArea("infernoSoon")
	self:RemoveArea("inferno")
	self:RemoveBar(L["bar_igniteCd"])
	
	self:Bar(L["bar_armageddon"], timer.armageddon, icon.armageddon, true, color.armageddon)
	self:Message(L["msg_armageddon"], "Important", false, nil, false)
	self:Sound("Beware")
end

function module:Ignite()
	self:IntervalBar(L["bar_igniteCd"], timer.igniteCd[1], timer.igniteCd[2], icon.ignite, true, color.ignite)

	if UnitClass("Player") == "Paladin" or UnitClass("Player") == "Priest" then
		self:WarningSign(icon.ignite, 0.7)
		self:Sound("Info")
		self:Message(L["msg_ignite"], "Important", false, nil, false)
	end
end
