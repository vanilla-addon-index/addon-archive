local module, L = BigWigs:ModuleDeclaration("Incindis", "Molten Core")

module.revision = 30001
module.enabletrigger = module.translatedName
module.toggleoptions = {"firenova", "drawareas", "bosskill"}
module.zonename = {
	AceLibrary("AceLocale-2.2"):new("BigWigs")["Molten Core"],
	AceLibrary("Babble-Zone-2.2")["Molten Core"],
}

L:RegisterTranslations("enUS", function() return {
	cmd = "Incindis",

	firenova_cmd = "firenova",
	firenova_name = "Fire Nova Alert",
	firenova_desc = "Warn for incoming Fire Nova after Quaking Stomp",

	drawareas_cmd = "drawareas",
	drawareas_name = "Draw Danger Areas",
	drawareas_desc = "Draw the Fire Nova range (15 yd) around Incindis while it charges. Needs the DucielPerf DLL; does nothing without it.",

	trigger_quakingStomp = "Incindis's Quaking Stomp hits (.+) for",
	bar_stompCd = "Next Stomp + Fire Nova",
	bar_fireNova = "Fire Nova!",
	msg_fireNova = "FIRE NOVA - RUN AWAY!",
} end)

local timer = {
	fireNova = 5.5,
	-- MC Chronicle logs (Nov 2026): Quaking Stomp, then the 4.5 s Fire Nova cast ~1 s
	-- later. First stomp 23.9-29.4 s after the pull in 7 of 9 fights (38.6 and 56.6 in
	-- the other two), then 24.9-29.1 s apart (only 4 seen: check in game)
	stompFirstCd = {24,30},
	stompCd = {25,29.5},
}
local icon = {
	fireNova = "spell_fire_selfdestruct",
}
local color = {
	fireNova = "Red",
	stompCd = "Orange",
}
local syncName = {
	quakingStomp = "IncindisQuakingStomp"..module.revision,
}
local spellId = {
	fireNova = 42037, -- logs: 4.5s cast by Incindis; Spell.dbc damage radius 15 yd
}
-- Fire Nova damage radius from Spell.dbc
local area = {
	fireNova = { shape = "circle", radius = 15, r = 1, g = 0.25, b = 0, fill = 0.2, edge = 0.9 },
}

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")

	self:ThrottleSync(1, syncName.quakingStomp)

	-- SuperWoW: draw the nova exactly for its cast
	if SUPERWOW_VERSION or SetAutoloot then
		self:RegisterEvent("UNIT_CASTEVENT")
	end
end

function module:UNIT_CASTEVENT(caster, target, action, spell, castTime)
	if spell ~= spellId.fireNova then return end
	if action == "START" then
		self:DrawArea("fireNova", caster, area.fireNova, (castTime or 4500) / 1000 + 0.5)
	elseif action == "CAST" or action == "FAIL" then
		self:RemoveArea("fireNova")
	end
end

function module:OnSetup()
	self.started = nil
end

function module:OnEngage()
	if self.db.profile.firenova then
		self:IntervalBar(L["bar_stompCd"], timer.stompFirstCd[1], timer.stompFirstCd[2], icon.fireNova, true, color.stompCd)
	end
end

function module:OnDisengage()
end

function module:Event(msg)
	if string.find(msg, L["trigger_quakingStomp"]) then
		self:Sync(syncName.quakingStomp)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.quakingStomp and self.db.profile.firenova then
		self:QuakingStomp()
	end
end

function module:QuakingStomp()
	self:RemoveBar(L["bar_fireNova"])
	self:IntervalBar(L["bar_stompCd"], timer.stompCd[1], timer.stompCd[2], icon.fireNova, true, color.stompCd)

	self:Message(L["msg_fireNova"], "Urgent", false, nil, false)
	self:Bar(L["bar_fireNova"], timer.fireNova, icon.fireNova, true, color.fireNova)
	-- without SuperWoW cast events: draw from the stomp until the nova should have gone off
	if not (SUPERWOW_VERSION or SetAutoloot) then
		self:DrawArea("fireNova", module.translatedName, area.fireNova, timer.fireNova)
	end
	self:Sound("RunAway")
	self:WarningSign(icon.fireNova, timer.fireNova)
end

function module:Test()
	BigWigs:ToggleActive(true)
	BigWigs:EnableModule(self:ToString())
	self:TriggerEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Incindis's Quaking Stomp hits Pookers for 975.")
end
-- /run BigWigs:GetModule("Incindis"):Test()