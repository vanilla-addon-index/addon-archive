--[[
OctoFaDF: target armor, resistances and chosen debuffs, for the OctoWoW Forever client.
Inspired by aDF (Armor and Debuff Frame) by Atreyyo, later versions by Zebouski, Goffauxs and Autignem.
Idea from aDF (armor and Debuff Frame) by Atreyyo; all code here is new.

In combat this client hides debuff data from addons, so the icons, stacks and timers are drawn by
Blizzard's own aura container (CustomAuraContainerTemplate). We only tell it which spell IDs go in
which box. The addon itself cannot see which debuffs are on the target in combat. Drop alerts work from what it can
see: the target's armor number, your and your group's casts, and misses (see "Drop alerts").
]]
local ADDON, ns = ...
local ICON, GAP, PAD, MAX = 32, 4, 6, 40
local LAST_VANILLA_ID, LAST_SCAN_ID = 33392, 65535
local QMARK = "Interface\\Icons\\INV_Misc_QuestionMark"

local DEFAULT_TRACKED = { "Sunder Armor", "Armor Shatter", "Faerie Fire", "Curse of Recklessness",
	"Curse of the Elements", "Curse of Shadow", "Spell Vulnerability", "Fire Vulnerability" }
local RAID = {}
for _, n in ipairs({ "Sunder Armor", "Expose Armor", "Armor Shatter", "Faerie Fire", "Curse of Recklessness",
	"Curse of the Elements", "Curse of Shadow", "Spell Vulnerability", "Fire Vulnerability", "Ignite", "Winter's Chill",
	"Shadow Weaving", "Shadow Vulnerability", "Flame Buffet", "Thunderfury", "Gift of Arthas", "Demoralizing Shout",
	"Demoralizing Roar", "Thunder Clap", "Judgement of Light", "Judgement of Wisdom", "Judgement of the Crusader",
	"Hunter's Mark", "Insect Swarm", "Scorpid Sting", "Crystal Yield", "Puncture Armor", "Stormstrike" }) do RAID[n] = true end
local CATS = { "Tracked", "Raid", "All", "Warrior", "Rogue", "Hunter", "Mage", "Warlock", "Priest", "Druid",
	"Paladin", "Shaman", "Items/Other", "Seen" }
local DEFAULTS = { scale = 1, perRow = 8, armor = true, resist = true, locked = false, hideNoTarget = false, alert = "OFF" }

-- same debuff icon under another name: one entry in the list, whichever name was ticked or is on the target
local ALIAS = { ["Demoralize"] = "Demoralizing Shout", ["Incapacitating Shout"] = "Demoralizing Shout",
	["Faerie Fire (Feral)"] = "Faerie Fire", ["Stun"] = "Seal of Justice Stun",
	["Polymorph: Cow"] = "Polymorph", ["Polymorph: Turtle"] = "Polymorph", ["Polymorph: Pig"] = "Polymorph",
	["Deadly Poison II"] = "Deadly Poison", ["Deadly Poison III"] = "Deadly Poison",
	["Deadly Poison IV"] = "Deadly Poison", ["Deadly Poison V"] = "Deadly Poison",
	["Mind-numbing Poison II"] = "Mind-numbing Poison", ["Mind-numbing Poison III"] = "Mind-numbing Poison" }

local db
local list, byName, known = {}, {}, {}   -- entries { name, cat, ids }, lookup by name, IDs already placed
local function msg(t) print("|cffff9933OctoFaDF:|r " .. t) end
local function AddEntry(name, cat, ids)
	local e = { name = name, cat = cat, ids = ids }
	list[#list + 1] = e
	byName[name] = e
	return e
end
for _, d in ipairs(ns.DATA) do
	AddEntry(d[1], d[2], d[3])
	for _, id in ipairs(d[3]) do known[id] = true end
end
ns.DATA = nil

local function IconOf(e)
	for _, id in ipairs(e.ids) do
		local ok, tex = pcall(C_Spell.GetSpellTexture, id)
		if ok and tex then return tex end
	end
	return QMARK
end

----------------------------------------------------------------
-- Main frame
----------------------------------------------------------------
local ui = CreateFrame("Frame", "OctoFaDFFrame", UIParent, "BackdropTemplate")
ui:SetSize(150, 80)
ui:SetPoint("CENTER", 0, 180)
ui:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
ui:SetBackdropColor(0, 0, 0, 0.6)
ui:SetBackdropBorderColor(0, 0, 0, 1)
ui:SetMovable(true)
ui:SetClampedToScreen(true)
ui:EnableMouse(true)
ui:RegisterForDrag("LeftButton")
local function SavePos()
	local p, _, rp, x, y = ui:GetPoint(1)
	db.pos = { p, rp, x, y }
end
ui:SetScript("OnDragStart", function(self) if IsShiftKeyDown() and not db.locked then self:StartMoving() end end)
ui:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePos() end)
local armorText = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
local resText = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")

local box                 -- Blizzard's container
local trackedIds = {}     -- spell ID -> tracked name, for casts
local cells = {}          -- our boxes; Blizzard's icon sits on top of the dim one
local pending             -- a change waiting for combat to end

local function Busy()
	if InCombatLockdown() then return true end
	if C_Secrets and C_Secrets.ShouldAurasBeSecret then
		local ok, v = pcall(C_Secrets.ShouldAurasBeSecret)
		if ok and v == true then return true end
	end
	return false
end

local function Dress(btn, cell)
	btn:SetAllPoints(cell)
	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	btn:SetIcon(icon)
	local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	count:SetPoint("TOPRIGHT", 1, 1)
	btn:SetApplicationCount(count)
	local dur = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	dur:SetPoint("BOTTOMLEFT", 0, 1)
	btn:SetDurationText(dur)
	-- let clicks reach our frame so drag and right-click work on lit icons too
	pcall(btn.SetMouseClickEnabled, btn, false)
end

local function IdSet(e)
	local t = {}
	for _, id in ipairs(e.ids) do t[id] = true end
	for _, extra in ipairs({ db.scan and db.scan.ranks[e.name] or {}, db.learned[e.name] or {} }) do
		for _, id in ipairs(extra) do t[id] = true end
	end
	return t
end

local warned
local function Warn(err)
	if warned then return end
	warned = true
	msg("icon setup failed: " .. tostring(err))
end

local function GetCell(i)
	local c = cells[i]
	if c then return c end
	c = CreateFrame("Frame", nil, ui)
	c:SetSize(ICON, ICON)
	c.dim = c:CreateTexture(nil, "BACKGROUND")
	c.dim:SetAllPoints()
	c.dim:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	c.dim:SetDesaturated(true)
	c.dim:SetAlpha(0.3)
	c:SetScript("OnEnter", function(self)
		if not self.name then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.name)
		GameTooltip:Show()
	end)
	c:SetScript("OnLeave", function() GameTooltip:Hide() end)
	c:SetMouseClickEnabled(false)
	cells[i] = c
	if box then
		c.key = "slot" .. i
		local ok, err = pcall(box.AddAuraSlot, box, c.key, "HARMFUL", {
			candidateFilters = { includeSpellIDs = {} },
			initializeFrame = function(btn)
				local good, e = pcall(Dress, btn, c)
				if not good then Warn(e) end
			end,
		})
		if not ok then c.key = nil Warn(err) end
	end
	return c
end

-- Size the frame to exactly what is tracked and shown.
local function Layout()
	local n = #db.tracked
	local cols = math.max(1, math.min(n, db.perRow))
	local rows = math.ceil(n / math.max(1, db.perRow))
	local top = PAD
	armorText:SetShown(db.armor)
	resText:SetShown(db.resist)
	if db.armor then armorText:ClearAllPoints() armorText:SetPoint("TOP", 0, -top) top = top + 20 end
	if db.resist then resText:ClearAllPoints() resText:SetPoint("TOP", 0, -top) top = top + 15 end
	local grid = cols * ICON + (cols - 1) * GAP
	local width = grid + PAD * 2
	if db.resist then width = math.max(width, 150) elseif db.armor then width = math.max(width, 80) end
	local left = (width - grid) / 2
	for i = 1, #cells do
		local c = cells[i]
		if i <= n then
			local col, row = (i - 1) % db.perRow, math.floor((i - 1) / db.perRow)
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", left + col * (ICON + GAP), -(top + row * (ICON + GAP)))
			c:Show()
		else
			c:Hide()
		end
	end
	local height = top + (rows > 0 and rows * ICON + (rows - 1) * GAP or 0) + PAD
	ui:SetSize(width, math.max(height, 20))
	ui:SetScale(db.scale)
end

-- Tell Blizzard's container what goes in each box. Out of combat only.
local function Apply()
	if Busy() then
		if not pending then msg("in combat, the change will apply when combat ends.") end
		pending = true
		return
	end
	pending = nil
	wipe(trackedIds)
	for i, name in ipairs(db.tracked) do
		local e, c = byName[name], GetCell(i)
		for id in pairs(e and IdSet(e) or {}) do trackedIds[id] = name end
		c.name = name
		c.dim:SetTexture(e and IconOf(e) or QMARK)
		if c.key then
			local ok, err = pcall(function()
				box:SetAuraSlotCandidateFilters(c.key, { includeSpellIDs = e and IdSet(e) or {} })
				box:SetAuraSlotEnabled(c.key, true)
			end)
			if not ok then Warn(err) end
		end
	end
	for i = #db.tracked + 1, #cells do
		if cells[i].key then pcall(box.SetAuraSlotEnabled, box, cells[i].key, false) end
	end
	Layout()
end

local function UpdateNumbers()
	local has = UnitExists("target")
	ui:SetShown(has or not db.hideNoTarget or (ns.opt and ns.opt:IsShown()) or false)
	if not has then
		armorText:SetText("no target")
		resText:SetText("")
		return
	end
	-- straight into the text widget: a hidden number can be shown but not read
	if db.armor and not pcall(function() armorText:SetText((select(3, UnitResistance("target", 0)))) end) then armorText:SetText("?") end
	if db.resist and not pcall(function()
		resText:SetFormattedText("|cffff5533F %s|r  |cff33dd33N %s|r  |cff66bbffFr %s|r  |cffbb77ffS %s|r",
			(select(3, UnitResistance("target", 2))), (select(3, UnitResistance("target", 3))),
			(select(3, UnitResistance("target", 4))), (select(3, UnitResistance("target", 5))))
	end) then resText:SetText("") end
end

----------------------------------------------------------------
-- Tracking
----------------------------------------------------------------
local function IndexOf(name)
	for i, n in ipairs(db.tracked) do if n == name then return i end end
end
local function Toggle(name)
	local i = IndexOf(name)
	if i then
		table.remove(db.tracked, i)
	elseif #db.tracked >= MAX then
		msg("limit is " .. MAX .. " debuffs.")
		return
	else
		db.tracked[#db.tracked + 1] = name
	end
	Apply()
end
local function Move(name, by)
	local i = IndexOf(name)
	local j = i and i + by
	if not j or j < 1 or j > #db.tracked then return end
	db.tracked[i], db.tracked[j] = db.tracked[j], db.tracked[i]
	Apply()
end

----------------------------------------------------------------
-- One-time scan of the client's spell names above the vanilla range: Octo's extra ranks of listed class debuffs
----------------------------------------------------------------
local function Scan(done)
	local id, ranks = LAST_VANILLA_ID + 1, {}
	local s = CreateFrame("Frame")
	s:SetScript("OnUpdate", function(self)
		for _ = 1, 800 do
			if id > LAST_SCAN_ID then
				self:SetScript("OnUpdate", nil)
				db.scan = { build = (select(2, GetBuildInfo())), ranks = ranks }
				done()
				return
			end
			if not known[id] then
				local ok, name = pcall(C_Spell.GetSpellName, id)
				local e = ok and type(name) == "string" and byName[ALIAS[name] or name]
				if e and e.cat ~= "Items/Other" and e.cat ~= "Seen" then
					ranks[e.name] = ranks[e.name] or {}
					table.insert(ranks[e.name], id)
				end
			end
			id = id + 1
		end
	end)
end

----------------------------------------------------------------
-- Out of combat debuffs can be read, so learn the real IDs of player debuffs on the target.
----------------------------------------------------------------
local function Hide(v) return issecretvalue and issecretvalue(v) or false end
local function Learn()
	if Busy() or not UnitExists("target") or not UnitCanAttack("player", "target") then return end
	local ok, auras = pcall(C_UnitAuras.GetUnitAuras, "target", "HARMFUL")
	if not ok or type(auras) ~= "table" then return end
	local new
	for _, a in ipairs(auras) do
		local id, name = a.spellId, a.name
		-- your own durations, talents included, for the drop alerts
		if not Hide(a.sourceUnit) and a.sourceUnit == "player" and not Hide(a.duration) and not Hide(name)
			and name and (a.duration or 0) > 0 then
			db.dur[ALIAS[name] or name] = a.duration
		end
		if not (issecretvalue and (issecretvalue(id) or issecretvalue(name) or issecretvalue(a.isFromPlayerOrPlayerPet)))
			and id and name and a.isFromPlayerOrPlayerPet and not known[id] then
			name = ALIAS[name] or name
			local e = byName[name] or AddEntry(name, "Seen", { id })
			if e.cat == "Seen" and not db.learned[name] or not IdSet(e)[id] then
				db.learned[name] = db.learned[name] or {}
				table.insert(db.learned[name], id)
				new = true
			end
		end
	end
	if new then
		table.sort(list, function(x, y) return x.name < y.name end)
		Apply()
	end
end

----------------------------------------------------------------
-- Drop alerts
-- * Armor debuffs: the target's armor going up by a known amount says what fell off, whoever cast it.
-- * Everything else: a timer from the last cast by you or your group. It cannot see a dispel.
-- Only your current target is announced, and only in combat.
----------------------------------------------------------------
local ALERTS = { "OFF", "SAY", "YELL", "RAID_WARNING", "ME" }
local ALERT_TEXT = { OFF = "Off", SAY = "/say", YELL = "/yell", RAID_WARNING = "/raidwarning", ME = "Only me" }
-- seconds at max rank; your own real durations (talents) are learned out of combat
local DURATION = { ["Sunder Armor"] = 30, ["Expose Armor"] = 30, ["Faerie Fire"] = 40, ["Curse of Recklessness"] = 120,
	["Curse of the Elements"] = 300, ["Curse of Shadow"] = 300, ["Curse of Weakness"] = 120, ["Curse of Tongues"] = 30,
	["Curse of Agony"] = 24, ["Corruption"] = 18, ["Immolate"] = 15, ["Siphon Life"] = 30, ["Demoralizing Shout"] = 30,
	["Thunder Clap"] = 30, ["Rend"] = 21, ["Hamstring"] = 15, ["Disarm"] = 10, ["Mortal Strike"] = 10,
	["Demoralizing Roar"] = 30, ["Insect Swarm"] = 12, ["Moonfire"] = 12, ["Rake"] = 9, ["Shadow Word: Pain"] = 18,
	["Hunter's Mark"] = 120, ["Scorpid Sting"] = 20, ["Serpent Sting"] = 15, ["Viper Sting"] = 8 }
local FAILED = { MISS = true, DODGE = true, PARRY = true, IMMUNE = true, RESIST = true, EVADE = true, DEFLECT = true, REFLECT = true }
local ARMOR = { [505] = "Faerie Fire", [395] = "Faerie Fire", [285] = "Faerie Fire", [175] = "Faerie Fire",
	[640] = "Curse of Recklessness", [465] = "Curse of Recklessness", [290] = "Curse of Recklessness", [140] = "Curse of Recklessness",
	[1700] = "Expose Armor", [2550] = "Expose Armor", [200] = "Armor Shatter", [400] = "Armor Shatter", [600] = "Armor Shatter" }
local ARMOR_KIND = { ["Sunder Armor"] = true, ["Faerie Fire"] = true, ["Curse of Recklessness"] = true, ["Expose Armor"] = true, ["Armor Shatter"] = true }

local states, cur, epoch = {}, nil, 0       -- per target: { armor, roseAt, timers = { [name] = { exp, prev, at } } }
local lastFail, lastCast, saidAt = 0, nil, {}
local chatBlocked, chatNoted
local Hidden = Hide

-- What an armor rise means: a list of { name, stacks }, or nil if it matches nothing.
local function ReadRise(d)
	if ARMOR[d] then return { { ARMOR[d] } } end
	if d >= 90 and d <= 2250 and d % 90 == 0 then
		local n = d / 450
		return { { "Sunder Armor", n == math.floor(n) and n or nil } }
	end
	-- several gone in the same moment
	for _, other in ipairs({ { 505, "Faerie Fire" }, { 640, "Curse of Recklessness" }, { 1145, "Faerie Fire", "Curse of Recklessness" } }) do
		local left = d - other[1]
		if left == 0 or (left > 0 and left <= 2250 and left % 450 == 0) then
			local out = { { other[2] } }
			if other[3] then out[#out + 1] = { other[3] } end
			if left > 0 then out[#out + 1] = { "Sunder Armor", left / 450 } end
			return out
		end
	end
end

local function ShowMe(text)
	if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
		pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo.RAID_WARNING)
	end
	msg(text)
end
local function Say(text)
	local how = db.alert
	if how == "RAID_WARNING" then
		if not IsInGroup() then
			how = "ME"
		elseif IsInRaid() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
			how = "RAID"
		end
	end
	if how == "ME" or chatBlocked then ShowMe(text) return end
	if not pcall(SendChatMessage or C_ChatInfo.SendChatMessage, text, how) then ShowMe(text) end
end
local function Dropped(name, stacks)
	if cur then cur.timers[name] = nil end
	if db.alert == "OFF" or not IndexOf(name) or not InCombatLockdown() then return end
	if not UnitExists("target") or UnitIsDead("target") then return end
	local now = GetTime()
	if now - (saidAt[name] or -10) < 3 then return end
	saidAt[name] = now
	local text = name .. (stacks and stacks > 1 and string.format(" x%d", stacks) or "") .. " fell off"
	local who = UnitName("target")
	if who and not Hidden(who) then text = text .. " " .. who end
	Say(text .. "!")
end

-- A key that stays with one mob while you swap targets: its GUID, or its nameplate where the GUID is hidden.
local function TargetKey()
	local g = UnitGUID("target")
	if g and not Hidden(g) then return g end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
	local tok = ok and plate and plate.namePlateUnitToken
	if tok and not Hidden(tok) then return tok end
	epoch = epoch + 1
	return "target" .. epoch
end
local function NewTarget()
	cur, lastCast = nil, nil
	if not UnitExists("target") or not UnitCanAttack("player", "target") then return end
	local k = TargetKey()
	states[k] = states[k] or { timers = {} }
	cur = states[k]
	cur.armor, cur.roseAt = nil, nil
	-- whatever ran out while you were looking elsewhere is old news
	for name, st in pairs(cur.timers) do if st.exp <= GetTime() then cur.timers[name] = nil end end
end
local function ReadArmor()
	local ok, v = pcall(function() return (select(3, UnitResistance("target", 0))) end)
	if ok and not Hidden(v) and type(v) == "number" then return v end
end

local function OnCast(unit, id)
	if db.alert == "OFF" or not cur or Hidden(unit) or Hidden(id) or not id then return end
	local mine = unit == "player"
	if not mine then
		if not (unit:match("^party%d$") or unit:match("^raid%d+$")) or UnitIsUnit(unit, "player") then return end
		-- where the client hides who they target, assume it is the same mob
		local ok, same = pcall(UnitIsUnit, unit .. "target", "target")
		if ok and not Hidden(same) and not same then return end
	end
	local name = trackedIds[id]
	local dur = name and ((mine and db.dur[name]) or DURATION[name])
	if not dur then return end
	local now, old = GetTime(), cur.timers[name]
	if now - lastFail <= 0.1 then lastFail = 0 return end      -- this one missed
	lastCast = { name = name, at = now, prev = old }
	cur.timers[name] = { exp = now + dur }
end
local function OnTargetCombat(action)
	if Hidden(action) or not FAILED[action] then return end
	local now = GetTime()
	if cur and lastCast and now - lastCast.at <= 0.1 then
		cur.timers[lastCast.name] = lastCast.prev                -- put the old timer back
		lastCast = nil
	else
		lastFail = now
	end
end

local function CheckDrops()
	if db.alert == "OFF" or not cur then return end
	local now, armor = GetTime(), ReadArmor()
	if armor then
		local was = cur.armor
		cur.armor = armor
		if was and armor > was then
			local what = ReadRise(armor - was)
			if what then
				cur.roseAt = now
				for _, w in ipairs(what) do Dropped(w[1], w[2]) end
			end
		end
	end
	for name, st in pairs(cur.timers) do
		if now >= st.exp + 0.5 then
			cur.timers[name] = nil
			-- armor is the better witness: no rise means someone else kept it up
			if not (ARMOR_KIND[name] and armor and armor > 0) then Dropped(name) end
		end
	end
end

----------------------------------------------------------------
-- Options window
----------------------------------------------------------------
local ROWS, ROWH = 15, 24
local opt, rowsUI, filtered = nil, {}, {}
local cat, search = "Raid", ""
local RefreshList

local function Filter()
	wipe(filtered)
	local q = search:lower()
	if cat == "Tracked" and q == "" then
		for _, n in ipairs(db.tracked) do filtered[#filtered + 1] = byName[n] or { name = n, cat = "?", ids = {} } end
		return
	end
	for _, e in ipairs(list) do
		-- typing in the search box searches everything, whatever category is picked
		if q ~= "" then
			if e.name:lower():find(q, 1, true) then filtered[#filtered + 1] = e end
		elseif cat == "All" or e.cat == cat or (cat == "Raid" and RAID[e.name]) then
			filtered[#filtered + 1] = e
		end
	end
end

local function Button(parent, text, w, h, fn)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, h)
	b:SetText(text)
	b:SetScript("OnClick", fn)
	return b
end
local function Check(parent, text, key, y)
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetSize(24, 24)
	c:SetPoint("TOPLEFT", 12, y)
	local l = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	l:SetPoint("LEFT", c, "RIGHT", 2, 0)
	l:SetText(text)
	c:SetChecked(db[key])
	c:SetScript("OnClick", function(self)
		db[key] = self:GetChecked() and true or false
		Layout()
		UpdateNumbers()
	end)
	return c
end
local function MakeSlider(parent, vertical)
	local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
	s:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
	s:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
	s:SetBackdropColor(0.25, 0.25, 0.25, 1)
	local th = s:CreateTexture(nil, "OVERLAY")
	th:SetColorTexture(1, 0.6, 0.2, 1)
	th:SetSize(vertical and 12 or 10, vertical and 24 or 14)
	s:SetThumbTexture(th)
	s:SetObeyStepOnDrag(true)
	return s
end
local function Slider(parent, label, y, lo, hi, step, get, set, fmt)
	local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	t:SetPoint("TOPLEFT", 16, y)
	local s = MakeSlider(parent)
	s:SetSize(150, 12)
	s:SetPoint("TOPLEFT", 16, y - 16)
	s:SetMinMaxValues(lo, hi)
	s:SetValueStep(step)
	s:SetValue(get())
	local function Text() t:SetText(label .. ": " .. fmt(get())) end
	Text()
	s:SetScript("OnValueChanged", function(_, v)
		set(math.floor(v / step + 0.5) * step)
		Text()
	end)
	s:EnableMouseWheel(true)
	s:SetScript("OnMouseWheel", function(self, d) self:SetValue(get() + d * step) end)
	return s
end

local function BuildOptions()
	opt = CreateFrame("Frame", "OctoFaDFOptions", UIParent, "BackdropTemplate")
	ns.opt = opt
	opt:SetSize(620, 500)
	opt:SetPoint("CENTER")
	opt:SetFrameStrata("DIALOG")
	opt:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	opt:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
	opt:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
	opt:SetMovable(true)
	opt:SetClampedToScreen(true)
	opt:EnableMouse(true)
	opt:RegisterForDrag("LeftButton")
	opt:SetScript("OnDragStart", opt.StartMoving)
	opt:SetScript("OnDragStop", opt.StopMovingOrSizing)
	opt:SetScript("OnHide", function() UpdateNumbers() end)
	table.insert(UISpecialFrames, "OctoFaDFOptions")
	local title = opt:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -10)
	title:SetText("OctoFaDF")
	CreateFrame("Button", nil, opt, "UIPanelCloseButton"):SetPoint("TOPRIGHT", 0, 0)

	-- left: size and look
	Slider(opt, "Size", -42, 0.5, 2.5, 0.05, function() return db.scale end, function(v)
		-- keep the frame's top-left corner where it is while it grows
		local l, t, old = ui:GetLeft(), ui:GetTop(), ui:GetScale()
		db.scale = v
		ui:SetScale(v)
		if l and t then
			ui:ClearAllPoints()
			ui:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * old / v, t * old / v)
			SavePos()
		end
	end, function(v) return string.format("%.0f%%", v * 100) end)
	Slider(opt, "Icons per row", -82, 1, 20, 1, function() return db.perRow end,
		function(v) db.perRow = v Layout() end, function(v) return tostring(v) end)
	Check(opt, "Show armor", "armor", -122)
	Check(opt, "Show resistances", "resist", -146)
	Check(opt, "Hide without a target", "hideNoTarget", -170)
	Check(opt, "Lock position", "locked", -194)

	-- left: what to do when a tracked debuff falls off (click to change)
	local ab
	ab = Button(opt, "Falls off: " .. ALERT_TEXT[db.alert], 162, 22, function()
		for i, a in ipairs(ALERTS) do
			if a == db.alert then db.alert = ALERTS[i % #ALERTS + 1] break end
		end
		ab:SetText("Falls off: " .. ALERT_TEXT[db.alert])
		wipe(states)
		chatBlocked, chatNoted = nil, nil
		NewTarget()
	end)
	ab:SetPoint("TOPLEFT", 12, -224)
	opt.alert = ab

	-- left: categories, in two columns
	opt.cats = {}
	for i, name in ipairs(CATS) do
		local b = Button(opt, name, 80, 20, function() cat = name opt.search:SetText("") search = "" opt.bar:SetValue(0) RefreshList(true) end)
		b:SetPoint("TOPLEFT", 12 + ((i - 1) % 2) * 82, -262 - math.floor((i - 1) / 2) * 22)
		opt.cats[name] = b
	end
	local hint = opt:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("BOTTOMLEFT", 14, 12)
	hint:SetText("Shift-drag the frame to move it.")

	-- right: search and the list
	local sb = CreateFrame("EditBox", nil, opt, "InputBoxTemplate")
	opt.search = sb
	sb:SetSize(250, 20)
	sb:SetPoint("TOPLEFT", 252, -40)
	sb:SetAutoFocus(false)
	local sl = opt:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	sl:SetPoint("RIGHT", sb, "LEFT", -8, 0)
	sl:SetText("Search")
	sb:SetScript("OnTextChanged", function(self, user) if user then search = strtrim(self:GetText()) opt.bar:SetValue(0) RefreshList(true) end end)
	sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	opt.count = opt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	opt.count:SetPoint("LEFT", sb, "RIGHT", 10, 0)

	local area = CreateFrame("Frame", nil, opt)
	area:SetPoint("TOPLEFT", 200, -72)
	area:SetSize(390, ROWS * ROWH)
	local bar = MakeSlider(opt, true)
	opt.bar = bar
	bar:SetSize(12, ROWS * ROWH)
	bar:SetPoint("TOPLEFT", area, "TOPRIGHT", 4, 0)
	bar:SetMinMaxValues(0, 0)
	bar:SetValueStep(1)
	bar:SetValue(0)
	bar:SetScript("OnValueChanged", function() RefreshList() end)
	area:EnableMouseWheel(true)
	area:SetScript("OnMouseWheel", function(_, d) bar:SetValue(bar:GetValue() - d * 3) end)
	for i = 1, ROWS do
		local r = CreateFrame("Button", nil, area)
		r:SetSize(390, ROWH)
		r:SetPoint("TOPLEFT", 0, -(i - 1) * ROWH)
		local hl = r:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.1)
		r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
		r.check:SetSize(22, 22)
		r.check:SetPoint("LEFT", 0, 0)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(20, 20)
		r.icon:SetPoint("LEFT", 26, 0)
		r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		r.text:SetPoint("LEFT", 52, 0)
		r.kind = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		r.kind:SetPoint("RIGHT", -64, 0)
		local function click() if r.entry then Toggle(r.entry.name) RefreshList(true) end end
		r:SetScript("OnClick", click)
		r.check:SetScript("OnClick", click)
		r.up = Button(r, "<", 24, 20, function() Move(r.entry.name, -1) RefreshList(true) end)
		r.up:SetPoint("RIGHT", -28, 0)
		r.down = Button(r, ">", 24, 20, function() Move(r.entry.name, 1) RefreshList(true) end)
		r.down:SetPoint("RIGHT", -2, 0)
		r:SetScript("OnEnter", function(self)
			local id = self.entry and self.entry.ids[1]
			if not id then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetSpellByID, GameTooltip, id)
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		rowsUI[i] = r
	end
end

function RefreshList(refilter)
	if refilter then
		Filter()
		opt.bar:SetMinMaxValues(0, math.max(0, #filtered - ROWS))
	end
	local off = math.floor(opt.bar:GetValue() + 0.5)
	for i, r in ipairs(rowsUI) do
		local e = filtered[off + i]
		r.entry = e
		r:SetShown(e ~= nil)
		if e then
			local at = IndexOf(e.name)
			r.check:SetChecked(at ~= nil)
			r.icon:SetTexture(IconOf(e))
			r.text:SetText(e.name)
			r.kind:SetText(e.cat)
			r.up:SetShown(at ~= nil)
			r.down:SetShown(at ~= nil)
		end
	end
	opt.count:SetText(#db.tracked .. " tracked")
	for name, b in pairs(opt.cats) do b:SetEnabled(not (name == cat and search == "")) end
end

local function ToggleOptions()
	if not opt then
		BuildOptions()
	elseif opt:IsShown() then
		opt:Hide()
		return
	end
	opt:Show()
	RefreshList(true)
	UpdateNumbers()
end
ui:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then ToggleOptions() end end)
SLASH_OCTOFADF1 = "/dw"
SLASH_OCTOFADF2 = "/adf"
SlashCmdList.OCTOFADF = ToggleOptions

----------------------------------------------------------------
-- Events
----------------------------------------------------------------
local function Init()
	OctoFaDFDB = OctoFaDFDB or {}
	db = OctoFaDFDB
	for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
	if not db.tracked then
		db.tracked = {}
		for i, n in ipairs(DEFAULT_TRACKED) do db.tracked[i] = n end
	end
	if db.scan and db.scan.build ~= (select(2, GetBuildInfo())) then db.scan = nil end
	db.learned = db.learned or {}
	db.dur = db.dur or {}
	-- 1.0.2: creature debuffs are gone; start the scan and the learned list over
	if db.scanVersion ~= 3 then db.scan = nil db.learned = {} db.scanVersion = 3 end
	for name, ids in pairs(db.learned) do if not byName[name] then AddEntry(name, "Seen", { ids[1] }) end end
	table.sort(list, function(a, b) return a.name < b.name end)
	-- picks of a merged name move to the real entry; picks that no longer exist are dropped
	local clean, have = {}, {}
	for _, n in ipairs(db.tracked) do
		n = ALIAS[n] or n
		if byName[n] and not have[n] then have[n] = true clean[#clean + 1] = n end
	end
	db.tracked = clean
	if db.pos then ui:ClearAllPoints() ui:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4]) end
	local ok, res = pcall(CreateFrame, "AuraContainer", nil, ui, "CustomAuraContainerTemplate")
	if ok then
		box = res
		box:SetPoint("TOPLEFT")
		box:SetSize(1, 1)
		box:SetFrameLevel(ui:GetFrameLevel() + 10)
		box:SetUnit("target")
	else
		Warn(res)
	end
	Apply()
	if pending then Layout() end
	UpdateNumbers()
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterUnitEvent("UNIT_AURA", "target")
f:RegisterUnitEvent("UNIT_COMBAT", "target")
f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
f:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
f:RegisterEvent("ADDON_ACTION_BLOCKED")
f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
f:SetScript("OnEvent", function(_, event, a1, a2, a3)
	if event == "ADDON_LOADED" then
		if a1 == ADDON then Init() end
	elseif not db then
		return
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		OnCast(a1, a3)
	elseif event == "UNIT_COMBAT" then
		OnTargetCombat(a2)
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		if not Hide(a1) and states[a1] ~= cur then states[a1] = nil end
	elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
		if a1 == ADDON and tostring(a2):find("SendChatMessage") then
			chatBlocked = true
			if not chatNoted then
				chatNoted = true
				msg("the game blocked automatic " .. ALERT_TEXT[db.alert] .. " here. Drop alerts will show only to you until you zone or change the setting.")
			end
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		chatBlocked = nil
	elseif event == "PLAYER_LOGIN" then
		if not db.scan then
			Scan(function()
				Apply()
				if opt and opt:IsShown() then RefreshList(true) end
			end)
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		NewTarget()
		UpdateNumbers()
		if box then pcall(box.UpdateAllAuras, box) end
		Learn()
	elseif event == "PLAYER_REGEN_ENABLED" or event == "UNIT_AURA" then
		if event == "PLAYER_REGEN_ENABLED" then wipe(states) NewTarget() end
		Learn()
	end
end)
local t = 0
f:SetScript("OnUpdate", function(_, e)
	t = t + e
	if t < 0.25 or not db then return end
	t = 0
	UpdateNumbers()
	CheckDrops()
	if pending and not Busy() then
		Apply()
		if opt and opt:IsShown() then RefreshList(true) end
	end
end)
