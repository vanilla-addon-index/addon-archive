-- TargetFrameBuff: up to 32 buffs above and 16 debuffs below the default target
-- frame. With ClassicAPI it also adds countdowns, stack counts, removable-buff
-- highlights and optional cooldown sweeps. Version and author live in the .toc.

local lOriginal_TargetDebuffButton_Update = nil;
local TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS = 16;
local TARGETFRAMEBUFF_MAX_TARGET_BUFFS = 32;
local TARGETFRAMEBUFF_AURA_SIZE = 21;

-- Follow the client font so localized clients keep readable glyphs.
local TARGETFRAMEBUFF_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF";

-- How often the countdowns refresh, in seconds.
local TARGETFRAMEBUFF_TIMER_INTERVAL = 0.2;

local lBuffButtons = {};
local lDebuffButtons = {};
local lBuffRow = {buttons = lBuffButtons, point = "BOTTOMLEFT", relativePoint = "TOPLEFT",
	x = 5, y = -10, xKey = "buffOffsetX", yKey = "buffOffsetY", perRowKey = "buffsPerRow",
	starts = {1, 6, 17, 28}, direction = 1};
local lDebuffRow = {buttons = lDebuffButtons, point = "TOPLEFT", relativePoint = "BOTTOMLEFT",
	x = 5, y = 32, xKey = "debuffOffsetX", yKey = "debuffOffsetY", perRowKey = "debuffsPerRow",
	starts = {1, 5, 9}, direction = -1};
local lDragButton;
local lDragCursorX, lDragCursorY, lDragOffsetX, lDragOffsetY;
local lTimerElapsed = 0;
local lAuraElapsed = 0;
local lHasAuraDelta = false;
local lClassicAPI = false;
local lActiveTimers = {};
local lActiveTimerCount = 0;
local TargetFrameBuff_UpdateTimer;
local TargetFrameBuff_RefreshDriver;
local lDriverRunning = false;
local lStockRefresh = false;
local lFullRefresh = false;
local lChangedAuras = {};
local lAuraButtons = {};
local lAuraData = {};
local lAllAurasHaveIDs = false;
local lHoveredButton;
-- Catch refreshes that change timing without a UNIT_AURA event.
local TARGETFRAMEBUFF_AURA_INTERVAL = 0.5;
local lHelpfulSlots = {};
local lHarmfulSlots = {};
local lRemovableColor = {r = 1, g = 0.82, b = 0};

-- Test mode (/tfb test): fake auras on whatever you are targeting, for checking
-- layout, timers, stacks and borders. Lasts until turned off or /reload.
local lTestMode = false;
local lTestBuffs = 32;
local lTestDebuffs = 16;
local lTestStart = 0;
local lTestElapsed = 0;
local TEST_ICONS = {
	"Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Nature_Regeneration",
	"Interface\\Icons\\Spell_Shadow_ShadowWordPain", "Interface\\Icons\\Spell_Fire_FlameBolt",
	"Interface\\Icons\\Spell_Frost_FrostArmor02", "Interface\\Icons\\Spell_Nature_Slow",
	"Interface\\Icons\\Ability_Rogue_Rupture", "Interface\\Icons\\Spell_Holy_PowerWordShield"
};
local TEST_TYPES = {"Magic", "Curse", "Disease", "Poison"};
-- Mixed lengths so seconds, minutes, hours and the red warning all appear.
local TEST_DURATIONS = {10, 18, 45, 90, 300, 900, 1800, 3600, 7200};

-- Lua 5.0 has no % operator.
local function TargetFrameBuff_Mod(a, b)
	return a - b * math.floor(a / b);
end

-- Same values as UnitAura: name, icon, count, dispelType, duration, expiration,
-- source, removable. Each aura restarts when its time runs out.
local function TargetFrameBuff_TestAura(pass, index)
	local duration = TEST_DURATIONS[TargetFrameBuff_Mod(index * 2, table.getn(TEST_DURATIONS)) + 1];
	local expiration = lTestStart + duration * (math.floor((GetTime() - lTestStart) / duration) + 1);
	local count = 1;
	if (TargetFrameBuff_Mod(index, 4) == 0) then count = TargetFrameBuff_Mod(index, 7) + 2; end
	local dispelType = nil;
	if (pass == 2) then dispelType = TEST_TYPES[TargetFrameBuff_Mod(index, 5) + 1]; end
	local icon = TEST_ICONS[TargetFrameBuff_Mod(index, table.getn(TEST_ICONS)) + 1];
	local source = TargetFrameBuff_Mod(index, 2) == 0 and "party1" or "player";
	return "Test aura "..index, icon, count, dispelType, duration, expiration, source,
		(pass == 1 and TargetFrameBuff_Mod(index, 5) == 0);
end

local function TargetFrameBuff_Setting(key)
	if (TargetFrameBuffDB and TargetFrameBuffDB[key] ~= nil) then
		return TargetFrameBuffDB[key];
	end
	return TargetFrameBuffDefaults[key];
end

local function TargetFrameBuff_PositionRow(row)
	local x = TargetFrameBuff_Setting(row.xKey);
	local y = TargetFrameBuff_Setting(row.yKey) + row.direction * (row.growth or 0) / 2;
	if (row.appliedX == x and row.appliedY == y) then return; end
	row.appliedX, row.appliedY = x, y;
	local anchor = row.buttons[1];
	anchor:ClearAllPoints();
	anchor:SetPoint(row.point, TargetFrame, row.relativePoint, row.x + x, row.y + y);
end

local function TargetFrameBuff_SpaceRows(row, growth)
	local perRow = TargetFrameBuff_Setting(row.perRowKey);
	local spacing = TargetFrameBuff_Setting("spacing");
	local changed = row.perRow ~= perRow or row.spacing ~= spacing;
	if (changed or row.growth ~= growth) then
		row.perRow, row.spacing, row.growth = perRow, spacing, growth;
		local across = spacing == -1 and 3 or spacing;
		local vertical = row.direction * ((spacing == -1 and 2 or spacing) + growth);
		local first, line = 1, 1;
		for i = 2, table.getn(row.buttons) do
			local button = row.buttons[i];
			local nextStart = perRow == 0 and row.starts[line + 1] or first + perRow;
			if (i == nextStart) then
				button:ClearAllPoints();
				button:SetPoint(row.point, row.buttons[first], row.relativePoint, 0, vertical);
				first, line = i, line + 1;
			elseif (changed) then
				button:ClearAllPoints();
				button:SetPoint("LEFT", row.buttons[i - 1], "RIGHT", across, 0);
			end
		end
	end
	TargetFrameBuff_PositionRow(row);
end

local function TargetFrameBuff_DragModifiersDown()
	return IsControlKeyDown() and IsShiftKeyDown() and IsAltKeyDown();
end

local function TargetFrameBuff_MoveDrag()
	local row = lDragButton.auraRow;
	local x, y = GetCursorPosition();
	local scale = row.buttons[1]:GetEffectiveScale();
	TargetFrameBuffDB[row.xKey] = lDragOffsetX + (x - lDragCursorX) / scale;
	TargetFrameBuffDB[row.yKey] = lDragOffsetY + (y - lDragCursorY) / scale;
	TargetFrameBuff_PositionRow(row);
end

local function TargetFrameBuff_DragStart()
	if (lDragButton or not TargetFrameBuffDB or not TargetFrameBuff_DragModifiersDown()) then return; end
	lDragButton = this;
	local row = this.auraRow;
	lDragCursorX, lDragCursorY = GetCursorPosition();
	lDragOffsetX = TargetFrameBuff_Setting(row.xKey);
	lDragOffsetY = TargetFrameBuff_Setting(row.yKey);
	if (GameTooltip:IsOwned(this)) then GameTooltip:Hide(); end
	TargetFrameBuff_RefreshDriver();
end

local function TargetFrameBuff_DragStop()
	if (lDragButton ~= this) then return; end
	if (TargetFrame:IsShown() and this:IsShown()) then TargetFrameBuff_MoveDrag(); end
	lDragButton = nil;
	TargetFrameBuff_RefreshDriver();
end

local function TargetFrameBuff_AuraMouseUp()
	if (arg1 == "RightButton" and TargetFrameBuffDB and TargetFrameBuff_DragModifiersDown()) then
		local row = this.auraRow;
		if (lDragButton and lDragButton.auraRow == row) then lDragButton = nil; end
		TargetFrameBuffDB[row.xKey], TargetFrameBuffDB[row.yKey] = 0, 0;
		TargetFrameBuff_PositionRow(row);
		TargetFrameBuff_RefreshDriver();
	elseif (this.auraOriginalMouseUp) then
		this.auraOriginalMouseUp();
	end
end

local function TargetFrameBuff_EnableDrag(button, row)
	button.auraRow = row;
	button.auraOriginalMouseUp = button:GetScript("OnMouseUp");
	button:RegisterForDrag("LeftButton");
	button:SetScript("OnDragStart", TargetFrameBuff_DragStart);
	button:SetScript("OnDragStop", TargetFrameBuff_DragStop);
	button:SetScript("OnMouseUp", TargetFrameBuff_AuraMouseUp);
end


-- ClassicAPI (a 1.12 client DLL) backports C_UnitAuras, which reports when
-- each aura on the target expires. Without it, the addon works as before,
-- just without countdowns.
local function TargetFrameBuff_HasClassicAPI()
	return C_UnitAuras and C_UnitAuras.UnitAura and GameTooltip.SetUnitAura and true;
end

local function TargetFrameBuff_ClearRequests()
	lStockRefresh = false;
	lFullRefresh = false;
	for id in pairs(lChangedAuras) do lChangedAuras[id] = nil; end
end

local function TargetFrameBuff_QueueStock()
	lStockRefresh = true;
	TargetFrameBuff_RefreshDriver();
end

local function TargetFrameBuff_OnEvent()
	if (event == "UNIT_AURA_DELTA" and arg1 == "target") then
		local delta = arg2;
		if (not lAllAurasHaveIDs or not delta or delta.isFullUpdate or delta.addedAuraInstanceIDs
			or delta.removedAuraInstanceIDs or not delta.updatedAuraInstanceIDs) then
			lFullRefresh = true;
		elseif (not lFullRefresh) then
			-- ClassicAPI reuses the payload and its lists. Keep only the IDs.
			for _, id in ipairs(delta.updatedAuraInstanceIDs) do lChangedAuras[id] = true; end
		end
	elseif (event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD"
		or event == "SPELLS_CHANGED" or (event == "UNIT_PET" and arg1 == "player")) then
		lFullRefresh = true;
		if (event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD") then
			lDragButton = nil;
			if (lHoveredButton and GameTooltip:IsOwned(lHoveredButton)) then GameTooltip:Hide(); end
		end
	elseif (not lHasAuraDelta and event == "UNIT_AURA" and arg1 == "target") then
		lFullRefresh = true;
	else
		return;
	end
	TargetFrameBuff_RefreshDriver();
end

local function TargetFrameBuff_AddCaster(button, aura)
	local source = button.auraSourceUnit;
	if (aura) then source = aura.sourceUnit; end
	local caster = source and UnitName(source);
	if ((not caster or caster == "" or caster == UNKNOWNOBJECT) and UnitNameFromGUID) then
		-- Older ClassicAPI builds may have a GUID even when there is no unit
		-- token or instance ID. Read the indexed table only for this tooltip.
		if (not aura) then
			if (button.auraInstanceID and C_UnitAuras.GetAuraDataByAuraInstanceID) then
				aura = C_UnitAuras.GetAuraDataByAuraInstanceID("target", button.auraInstanceID, lAuraData);
			elseif (C_UnitAuras.GetAuraDataByIndex) then
				aura = C_UnitAuras.GetAuraDataByIndex("target", button.auraIndex, button.auraFilter);
			end
		end
		caster = aura and aura.sourceGUID and UnitNameFromGUID(aura.sourceGUID);
	end
	if (caster and caster ~= "" and caster ~= UNKNOWNOBJECT) then
		GameTooltip:AddLine("Caster: "..caster, 1, 0.82, 0);
	end
end

local function TargetFrameBuff_SetTooltip(button, aura)
	GameTooltip:ClearLines();
	if (lTestMode) then
		GameTooltip:SetText("Test "..(button.auraFilter == "HARMFUL" and "debuff " or "buff ")..button.auraIndex);
	elseif (button.auraInstanceID and GameTooltip.SetUnitAuraByAuraInstanceID) then
		GameTooltip:SetUnitAuraByAuraInstanceID("target", button.auraInstanceID, button.auraFilter);
	else
		GameTooltip:SetUnitAura("target", button.auraIndex, button.auraFilter);
	end
	if (not lTestMode) then
		TargetFrameBuff_AddCaster(button, aura);
	end
	GameTooltip:Show();
end

local function TargetFrameBuff_AuraOnEnter()
	if (lDragButton) then return; end
	local button = this;
	local aura;
	local lookup = button.auraInstanceID and GameTooltip.SetUnitAuraByAuraInstanceID
		and C_UnitAuras.GetAuraDataByAuraInstanceID;
	if (lFullRefresh or (not lTestMode and not lookup)) then
		TargetFrameBuff_Update();
	elseif (not lTestMode) then
		aura = lookup("target", button.auraInstanceID, lAuraData);
		if (not aura) then
			GameTooltip:Hide();
			lFullRefresh = true;
			TargetFrameBuff_RefreshDriver();
			return;
		end
	end
	if (not button.auraIndex) then GameTooltip:Hide(); return; end
	lHoveredButton = button;
	GameTooltip:SetOwner(button, "ANCHOR_BOTTOMRIGHT", 15, -25);
	TargetFrameBuff_SetTooltip(button, aura);
end

local function TargetFrameBuff_AuraOnLeave()
	lHoveredButton = nil;
	GameTooltip:Hide();
end

-- Add a countdown label to a button. It sits on its own child frame, one level
-- above the button, so it draws over the icon and the debuff border.
local function TargetFrameBuff_AddTimer(button, buffRow)
	local holder = CreateFrame("Frame", nil, button);
	holder:SetAllPoints(button);
	holder:SetFrameLevel(button:GetFrameLevel() + 2);

	local timer = holder:CreateFontString(nil, "OVERLAY");
	timer:SetFont(TARGETFRAMEBUFF_FONT, 9, "OUTLINE");
	timer:SetPoint("CENTER", button, "CENTER", 0, 0);
	timer:Hide();

	button.auraCount = holder:CreateFontString(nil, "OVERLAY");
	button.auraCount:SetFont(TARGETFRAMEBUFF_FONT, 9, "OUTLINE");
	button.auraCount:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, -1);
	button.auraCount:Hide();
	if (button.stockCount) then button.stockCount:Hide(); end
	if (buffRow) then
		button.auraBorder = holder:CreateTexture(nil, "OVERLAY");
		button.auraBorder:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays");
		button.auraBorder:SetTexCoord(0.296875, 0.5703125, 0, 0.515625);
		button.auraBorder:SetPoint("CENTER", button, "CENTER", 0, 0);
		button.auraBorder:SetWidth(TARGETFRAMEBUFF_AURA_SIZE + 2);
		button.auraBorder:SetHeight(TARGETFRAMEBUFF_AURA_SIZE + 2);
		button.auraBorder:Hide();
	end
	button.timer = timer;
	button.timerText = nil;
	button.expiration = 0;
end


-- hook original update-function
function TargetFrameBuff_OnLoad()
	local i, button;
	lClassicAPI = TargetFrameBuff_HasClassicAPI();
	for i=1, TARGETFRAMEBUFF_MAX_TARGET_BUFFS do
		lBuffButtons[i] = getglobal("TargetFrameBuff"..i);
		button = lBuffButtons[i];
		button.iconRegion = getglobal("TargetFrameBuff"..i.."Icon");
		TargetFrameBuff_EnableDrag(button, lBuffRow);
	end
	for i=1, TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS do
		button = getglobal("TargetFrameDebuff"..i);
		lDebuffButtons[i] = button;
		button.iconRegion = getglobal("TargetFrameDebuff"..i.."Icon");
		button.stockBorder = getglobal("TargetFrameDebuff"..i.."Border");
		button.stockCount = getglobal("TargetFrameDebuff"..i.."Count");
		TargetFrameBuff_EnableDrag(button, lDebuffRow);
	end

	if (lClassicAPI) then
		for i=1, TARGETFRAMEBUFF_MAX_TARGET_BUFFS do
			button = lBuffButtons[i];
			TargetFrameBuff_AddTimer(button, true);
			button:SetScript("OnEnter", TargetFrameBuff_AuraOnEnter);
			button:SetScript("OnLeave", TargetFrameBuff_AuraOnLeave);
			button:SetScript("OnUpdate", nil);
		end
		for i=1, TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS do
			button = lDebuffButtons[i];
			TargetFrameBuff_AddTimer(button);
			button:SetScript("OnEnter", TargetFrameBuff_AuraOnEnter);
			button:SetScript("OnLeave", TargetFrameBuff_AuraOnLeave);
			button:SetScript("OnUpdate", nil);
		end
	end

	-- The instance lookup was introduced alongside UNIT_AURA_DELTA. Gate the
	-- custom registration so older clients never register an unknown event.
	lHasAuraDelta = lClassicAPI and C_UnitAuras.GetAuraDataByAuraInstanceID and true or false;
	if (lHasAuraDelta and C_EventUtils and C_EventUtils.IsEventValid) then
		lHasAuraDelta = C_EventUtils.IsEventValid("UNIT_AURA_DELTA");
	end
	if (lHasAuraDelta) then TargetFrameBuffFrame:RegisterEvent("UNIT_AURA_DELTA"); end
	if (not lHasAuraDelta) then TargetFrameBuffFrame:RegisterEvent("UNIT_AURA"); end
	TargetFrameBuffFrame:RegisterEvent("SPELLS_CHANGED");
	TargetFrameBuffFrame:RegisterEvent("UNIT_PET");
	TargetFrameBuffFrame:RegisterEvent("PLAYER_TARGET_CHANGED");
	TargetFrameBuffFrame:RegisterEvent("PLAYER_ENTERING_WORLD");
	TargetFrameBuffFrame:SetScript("OnEvent", TargetFrameBuff_OnEvent);

	lOriginal_TargetDebuffButton_Update = TargetDebuffButton_Update;
	TargetDebuffButton_Update = TargetFrameBuff_QueueStock;

	lOriginal_TargetDebuffButton_Update();
	TargetFrameBuff_Restore();
end


-- ShaguTweaks "Debuff Timer" wraps TargetDebuffButton_Update and adds its own
-- cooldown (button.cd), timer text and stack count to every debuff button. On
-- top of ours that doubles the timers, sweeps and stack numbers. Its field is
-- named cd (ours is cooldown), so seeing it is a locale-proof way to notice.
local lWarnedShagu = false;
local function TargetFrameBuff_CheckShagu()
	if (lDebuffButtons[1] and lDebuffButtons[1].cd and lDebuffButtons[1].timer) then
		lWarnedShagu = true;
		DEFAULT_CHAT_FRAME:AddMessage("|cffffd100TargetFrameBuff:|r ShaguTweaks Debuff Timer is also drawing on target debuffs. Disable it under ShaguTweaks > Unit Frames to stop the overlap.");
	end
end

-- use extended update-function (original code from FrameXML/TargetFrame.lua)
function TargetFrameBuff_Update()
	TargetFrameBuff_ClearRequests();
	if (lClassicAPI) then
		TargetFrameBuff_UpdateClassicAPI();
	else
		TargetFrameBuff_UpdateNative();
	end
	if (not lWarnedShagu) then TargetFrameBuff_CheckShagu(); end
	TargetFrameBuff_RefreshDriver();
end


-- Color a debuff border by debuff type (Magic, Curse, Disease, Poison).
-- Without this, a border keeps the color of whatever debuff last used that
-- slot, so debuffs show the wrong category.
local function TargetFrameBuff_ColorBorder(i, debuffType)
	local debuffBorder = lDebuffButtons[i].stockBorder;
	if (debuffBorder and DebuffTypeColor) then
		local color = DebuffTypeColor[debuffType or "none"] or DebuffTypeColor["none"];
		if (color) then
			debuffBorder:SetVertexColor(color.r, color.g, color.b);
		end
	end
end


local function TargetFrameBuff_SetCount(i, count)
	local debuffCount = lDebuffButtons[i].stockCount;
	if (count and count > 1) then
		debuffCount:SetText(count);
		debuffCount:Show();
	else
		debuffCount:Hide();
	end
end


local function TargetFrameBuff_AnchorAuraRegion(region, button)
	local inset = button.auraInset;
	region:ClearAllPoints();
	if (inset and inset > 0) then
		region:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset);
		region:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset);
	else
		region:SetAllPoints(button);
	end
end

local function TargetFrameBuff_SizeAura(button, size)
	local inset;
	if (size ~= TARGETFRAMEBUFF_AURA_SIZE) then inset = (TARGETFRAMEBUFF_AURA_SIZE - size) / 2; end
	if (button.auraInset == inset) then return; end
	local oldInset = button.auraInset or 0;
	button.auraInset = inset;
	inset = inset or 0;
	-- Smaller icons keep their slot. Larger icons get a full-size hover
	-- target and push the next button along the row through its existing anchor.
	if (inset < 0 or oldInset < 0) then
		local slotSize = math.max(TARGETFRAMEBUFF_AURA_SIZE, size);
		button:SetWidth(slotSize);
		button:SetHeight(slotSize);
	end
	TargetFrameBuff_AnchorAuraRegion(button.iconRegion, button);
	if (button.cooldown) then TargetFrameBuff_AnchorAuraRegion(button.cooldown, button); end
	local count = button.auraCount or button.stockCount;
	if (count) then
		local countInset = math.max(inset, 0);
		count:ClearAllPoints();
		count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1 - countInset, countInset - 1);
	end
	local border = button.auraBorder or button.stockBorder;
	if (border) then
		border:SetWidth(size + 2);
		border:SetHeight(size + 2);
	end
end

local function TargetFrameBuff_DebuffSizes()
	local base = TargetFrameBuff_Setting("debuffSize");
	local own = TargetFrameBuff_Setting("bigdebuffs") and TargetFrameBuff_Setting("ownDebuffSize") or base;
	return base, own;
end

-- Stock 1.12 path: UnitBuff/UnitDebuff, no timing data.
function TargetFrameBuff_UpdateNative()
	local button, buff, i, size;
	local maxBuffs = TargetFrameBuff_Setting("maxBuffs");
	local maxDebuffs = TargetFrameBuff_Setting("maxDebuffs");
	local baseSize, ownSize = TargetFrameBuff_DebuffSizes();
	local ownBuffSize = TargetFrameBuff_Setting("ownBuffSize");
	local onlyMine = lTestMode and TargetFrameBuff_Setting("onlymine");
	local buffGrowth, debuffGrowth = 0, 0;
	for i=1, TARGETFRAMEBUFF_MAX_TARGET_BUFFS do
		buff = nil;
		if (i <= maxBuffs) then
			if (lTestMode) then
				if (i <= lTestBuffs) then buff = TEST_ICONS[TargetFrameBuff_Mod(i, table.getn(TEST_ICONS)) + 1]; end
			else
				buff = UnitBuff("target", i);
			end
		end
		button = lBuffButtons[i];
		if (buff) then
			size = lTestMode and TargetFrameBuff_Mod(i, 2) == 1 and ownBuffSize or TARGETFRAMEBUFF_AURA_SIZE;
			TargetFrameBuff_SizeAura(button, size);
			buffGrowth = math.max(buffGrowth, size - TARGETFRAMEBUFF_AURA_SIZE);
			button.iconRegion:SetTexture(buff);
			button:Show();
			button.id = i;
		else
			button:Hide();
		end
	end

	local debuff, debuffApplications, debuffType;
	for i=1, TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS do
		local index = onlyMine and 2 * i - 1 or i;
		debuff = nil;
		if (i <= maxDebuffs) then
			if (lTestMode) then
				if (index <= lTestDebuffs) then
					debuff = TEST_ICONS[TargetFrameBuff_Mod(index, table.getn(TEST_ICONS)) + 1];
					debuffApplications = TargetFrameBuff_Mod(index, 4) == 0 and 3 or 1;
					debuffType = TEST_TYPES[TargetFrameBuff_Mod(index, 5) + 1];
				end
			else
				debuff, debuffApplications, debuffType = UnitDebuff("target", i);
			end
		end
		button = lDebuffButtons[i];
		if (debuff) then
			size = lTestMode and TargetFrameBuff_Mod(index, 2) == 1 and ownSize or baseSize;
			TargetFrameBuff_SizeAura(button, size);
			debuffGrowth = math.max(debuffGrowth, size - TARGETFRAMEBUFF_AURA_SIZE);
			TargetFrameBuff_ColorBorder(i, debuffType);
			TargetFrameBuff_SetCount(i, debuffApplications);
			button.iconRegion:SetTexture(debuff);
			button:Show();
			button.id = index;
		else
			button:Hide();
		end
	end
	TargetFrameBuff_SpaceRows(lBuffRow, buffGrowth);
	TargetFrameBuff_SpaceRows(lDebuffRow, debuffGrowth);
end


local function TargetFrameBuff_ClearSweep(button)
	if (not button.sweepExpiration) then return; end
	local cd = button.cooldown;
	if (cd.Clear) then cd:Clear(); else cd:Hide(); end
	button.sweepExpiration = nil;
end

local function TargetFrameBuff_Sweep(button, duration, expiration, now)
	local enabled = TargetFrameBuff_Setting("sweeps");
	if (not enabled or not duration or duration <= 0 or expiration <= now) then
		TargetFrameBuff_ClearSweep(button);
		return;
	end
	if (not button.cooldown and not button.noCooldown) then
		local ok, cd = pcall(CreateFrame, "Cooldown", nil, button, "CooldownFrameTemplate");
		if (ok and cd and cd.SetCooldown) then
			button.cooldown = cd;
			TargetFrameBuff_AnchorAuraRegion(cd, button);
			cd:SetFrameLevel(button:GetFrameLevel() + 1);
			cd:SetReverse(true);
			cd:SetDrawEdge(true);
			if (cd.SetHideCountdownNumbers) then cd:SetHideCountdownNumbers(true); end
			if (cd.SetDrawBling) then cd:SetDrawBling(false); end
			cd:Hide();
		else
			button.noCooldown = true;
		end
	end
	local cd = button.cooldown;
	if (not cd) then return; end
	if (button.sweepExpiration ~= expiration or button.sweepDuration ~= duration) then
		cd:SetCooldown(expiration - duration, duration);
		button.sweepExpiration = expiration;
		button.sweepDuration = duration;
	end
end

local function TargetFrameBuff_StopTimer(button)
	if (lActiveTimers[button]) then
		lActiveTimers[button] = nil;
		lActiveTimerCount = lActiveTimerCount - 1;
	end
	if (button.timerText) then
		button.timerText = nil;
		button.timer:Hide();
	end
end

local function TargetFrameBuff_HideAura(button)
	if (not button.auraIndex and not button:IsShown()) then return; end
	button.expiration = 0;
	button.auraIndex = nil;
	button.auraFilter = nil;
	button.auraInstanceID = nil;
	button.auraSourceUnit = nil;
	TargetFrameBuff_StopTimer(button);
	TargetFrameBuff_ClearSweep(button);
	button.auraCount:Hide();
	button.displayedCount = nil;
	if (button.auraBorder) then button.auraBorder:Hide(); end
	button.borderColor = nil;
	if (lHoveredButton == button and GameTooltip:IsOwned(button)) then GameTooltip:Hide(); end
	button:Hide();
end

local function TargetFrameBuff_RenderAura(button, count, dispelType, duration, expiration, removable, now, aura)
	button.expiration = expiration or 0;
	local displayedCount = count and count > 1 and count or nil;
	if (button.displayedCount ~= displayedCount) then
		button.displayedCount = displayedCount;
		if (displayedCount) then
			button.auraCount:SetText(displayedCount);
			button.auraCount:Show();
		else
			button.auraCount:Hide();
		end
	end
	local color;
	if (button.auraFilter == "HARMFUL" and DebuffTypeColor) then
		color = DebuffTypeColor[dispelType or "none"] or DebuffTypeColor["none"];
	elseif (removable and TargetFrameBuff_Setting("highlight")) then
		color = lRemovableColor;
	end
	local border = button.auraBorder or button.stockBorder;
	if (border and button.borderColor ~= color) then
		button.borderColor = color;
		if (color) then
			border:SetVertexColor(color.r, color.g, color.b);
			if (button.auraBorder) then border:Show(); end
		elseif (button.auraBorder) then
			border:Hide();
		end
	end
	TargetFrameBuff_Sweep(button, duration, button.expiration, now);
	if (TargetFrameBuff_Setting("timers") and button.expiration > now) then
		if (not lActiveTimers[button]) then
			lActiveTimers[button] = true;
			lActiveTimerCount = lActiveTimerCount + 1;
		end
		TargetFrameBuff_UpdateTimer(button, now);
	else
		TargetFrameBuff_StopTimer(button);
	end
	if (lHoveredButton == button and GameTooltip:IsOwned(button) and GameTooltip:IsShown()) then
		TargetFrameBuff_SetTooltip(button, aura);
	end
end

-- Refresh icons, counts and expiration together so index reordering cannot
-- attach a new aura's timer to an old icon. Older ClassicAPI uses the same
-- presentation path, with its positional index getter.
function TargetFrameBuff_UpdateClassicAPI()
	lAuraElapsed = 0;
	for id in pairs(lAuraButtons) do lAuraButtons[id] = nil; end
	lAllAurasHaveIDs = lHasAuraDelta and not lTestMode;
	local now = GetTime();
	local numBuffs, numDebuffs = 0, 0;
	local buffGrowth, debuffGrowth = 0, 0;
	local pass, filter, slots, n, index, token, limit, button;
	local name, icon, count, dispelType, duration, expiration, source, removable;
	local spellID, canApply, instanceID, personal, boss, castByPlayer, showAll, timeMod;
	local batched = C_UnitAuras.GetAuraSlots and C_UnitAuras.UnitAuraBySlot;
	local maxBuffs = TargetFrameBuff_Setting("maxBuffs");
	local maxDebuffs = TargetFrameBuff_Setting("maxDebuffs");
	local baseSize, ownSize = TargetFrameBuff_DebuffSizes();
	local ownBuffSize = TargetFrameBuff_Setting("ownBuffSize");
	local onlyMine = TargetFrameBuff_Setting("onlymine");
	for pass = 1, 2 do
		if (pass == 1) then
			filter, slots = "HELPFUL", lHelpfulSlots;
			limit = maxBuffs;
		else
			filter, slots = "HARMFUL", lHarmfulSlots;
			limit = maxDebuffs;
			if (maxDebuffs == TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS) then
				limit = limit + maxBuffs - numBuffs;
			end
		end
		local filterMine = pass == 2 and onlyMine;
		local scanLimit = limit;
		if (filterMine and limit > 0) then
			scanLimit = TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS + TARGETFRAMEBUFF_MAX_TARGET_BUFFS;
		end
		if (limit == 0) then
			n = 0;
		elseif (lTestMode) then
			n = math.min(scanLimit, (pass == 1) and lTestBuffs or lTestDebuffs);
		elseif (batched) then
			token, n = C_UnitAuras.GetAuraSlots("target", filter, scanLimit, nil, slots);
		else
			n = scanLimit;
		end
		for index = 1, n do
			if (lTestMode) then
				name, icon, count, dispelType, duration, expiration, source, removable = TargetFrameBuff_TestAura(pass, index);
			elseif (batched) then
				name, icon, count, dispelType, duration, expiration, source, removable, personal, spellID, canApply, boss, castByPlayer, showAll, timeMod, instanceID = C_UnitAuras.UnitAuraBySlot("target", slots[index]);
			else
				name, icon, count, dispelType, duration, expiration, source, removable, personal, spellID, canApply, boss, castByPlayer, showAll, timeMod, instanceID = C_UnitAuras.UnitAura("target", index, filter);
			end
			if (not name and not icon) then break; end
			local owned = source == "player" or source == "pet";
			if (not filterMine or owned) then
				local size;
				if (pass == 2) then
					size = owned and ownSize or baseSize;
				else
					size = owned and ownBuffSize or TARGETFRAMEBUFF_AURA_SIZE;
				end
				if (pass == 2 and numDebuffs < maxDebuffs) then
					numDebuffs = numDebuffs + 1;
					button = lDebuffButtons[numDebuffs];
					debuffGrowth = math.max(debuffGrowth, size - TARGETFRAMEBUFF_AURA_SIZE);
				else
					numBuffs = numBuffs + 1;
					button = lBuffButtons[numBuffs];
					buffGrowth = math.max(buffGrowth, size - TARGETFRAMEBUFF_AURA_SIZE);
				end
				if (button.auraIcon ~= icon) then
					button.iconRegion:SetTexture(icon);
					button.auraIcon = icon;
				end
				if (instanceID and not lAuraButtons[instanceID]) then
					lAuraButtons[instanceID] = button;
				else
					lAllAurasHaveIDs = false;
				end
				button.auraFilter = filter;
				button.auraIndex = index;
				button.id = index;
				button.auraInstanceID = instanceID;
				button.auraSpellID = spellID;
				button.auraSourceUnit = source;
				button.auraOwned = owned;
				button.auraCanApply = canApply and true or false;
				TargetFrameBuff_SizeAura(button, size);
				if (button.stockCount and button.stockCount:IsShown()) then button.stockCount:Hide(); end
				if (not button:IsShown()) then button:Show(); end
				TargetFrameBuff_RenderAura(button, count, dispelType, duration, expiration, removable, now);
				limit = limit - 1;
				if (limit == 0) then break; end
			end
		end
	end
	for index = numBuffs + 1, TARGETFRAMEBUFF_MAX_TARGET_BUFFS do
		TargetFrameBuff_HideAura(lBuffButtons[index]);
	end
	for index = numDebuffs + 1, TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS do
		TargetFrameBuff_HideAura(lDebuffButtons[index]);
	end
	TargetFrameBuff_SpaceRows(lBuffRow, buffGrowth);
	TargetFrameBuff_SpaceRows(lDebuffRow, debuffGrowth);
end

local function TargetFrameBuff_RetimeAuras()
	local now = GetTime();
	for id in pairs(lChangedAuras) do
		local button = lAuraButtons[id];
		local aura = button and C_UnitAuras.GetAuraDataByAuraInstanceID("target", id, lAuraData);
		-- An unknown ID may have moved into view. Caster attribution and spell
		-- knowledge can also change the order of an existing aura.
		if (not aura or aura.icon ~= button.auraIcon or aura.spellId ~= button.auraSpellID
			or (aura.isHelpful and true or false) ~= (button.auraFilter == "HELPFUL")
			or (aura.sourceUnit == "player" or aura.sourceUnit == "pet") ~= button.auraOwned
			or (aura.canApplyAura and true or false) ~= button.auraCanApply) then
			return false;
		end
		button.auraSourceUnit = aura.sourceUnit;
		TargetFrameBuff_RenderAura(button, aura.applications, aura.dispelName, aura.duration,
			aura.expirationTime, aura.isStealable, now, aura);
	end
	return true;
end

-- "1h", "12m", "45", ... rounded up, so a countdown never shows 0 while
-- the aura is still up.
local function TargetFrameBuff_FormatTime(remaining)
	if (remaining >= 3600) then
		return math.ceil(remaining / 3600).."h";
	elseif (remaining >= 60) then
		return math.ceil(remaining / 60).."m";
	end
	return tostring(math.ceil(remaining));
end


TargetFrameBuff_UpdateTimer = function(button, now)
	if (not button:IsShown() or not button.auraIndex) then
		return;
	end

	local size = TargetFrameBuff_Setting("timerSize");
	if (button.timerSize ~= size) then
		button.timer:SetFont(TARGETFRAMEBUFF_FONT, size, "OUTLINE");
		button.timerSize = size;
	end

	local remaining = button.expiration - now;
	local text = TargetFrameBuff_FormatTime(remaining);
	if (text ~= button.timerText) then
		button.timerText = text;
		button.timer:SetText(text);
		button.timer:Show();
	end
	local warning = remaining <= TargetFrameBuff_Setting("warning");
	if (button.timerWarning ~= warning) then
		button.timerWarning = warning;
		local greenBlue = warning and 0.1 or 1;
		button.timer:SetTextColor(1, greenBlue, greenBlue);
	end
end

local function TargetFrameBuff_OnFrame()
	TargetFrameBuff_OnUpdate(arg1);
end

TargetFrameBuff_RefreshDriver = function()
	local running = lDragButton or lFullRefresh or lStockRefresh or next(lChangedAuras) ~= nil
		or (TargetFrame:IsShown() and (lTestMode or lActiveTimerCount > 0 or (lClassicAPI and not lHasAuraDelta)));
	running = running and true or false;
	if (lDriverRunning ~= running) then
		lDriverRunning = running;
		TargetFrameBuffFrame:SetScript("OnUpdate", running and TargetFrameBuff_OnFrame or nil);
	end
end

-- The driver stays visible long enough to flush a target clear, even when the
-- stock target frame has already hidden itself.
function TargetFrameBuff_OnUpdate(elapsed)
	elapsed = elapsed or 0;
	if (lDragButton) then
		if (TargetFrame:IsShown() and lDragButton:IsShown()) then
			TargetFrameBuff_MoveDrag();
			if (not TargetFrameBuff_DragModifiersDown()) then lDragButton = nil; end
		else
			lDragButton = nil;
		end
	end
	if (TargetFrame:IsShown() and lTestMode) then
		lTestElapsed = lTestElapsed + elapsed;
		if (lTestElapsed >= 1) then
			lTestElapsed = 0;
			lFullRefresh = true;
		end
	end

	if (TargetFrame:IsShown() and lClassicAPI and not lHasAuraDelta and not lTestMode) then
		lAuraElapsed = lAuraElapsed + elapsed;
		if (lAuraElapsed >= TARGETFRAMEBUFF_AURA_INTERVAL) then lFullRefresh = true; end
	end
	if (lFullRefresh or (lStockRefresh and not next(lChangedAuras))) then
		TargetFrameBuff_Update();
		return;
	end
	if (next(lChangedAuras)) then
		if (not TargetFrameBuff_RetimeAuras()) then
			TargetFrameBuff_Update();
			return;
		end
		TargetFrameBuff_ClearRequests();
	end

	if (lActiveTimerCount > 0 and TargetFrame:IsShown()) then
		lTimerElapsed = lTimerElapsed + elapsed;
		if (lTimerElapsed >= TARGETFRAMEBUFF_TIMER_INTERVAL) then
			lTimerElapsed = 0;
			local now = GetTime();
			for button in pairs(lActiveTimers) do
				if (not button:IsShown() or button.expiration <= now) then
					TargetFrameBuff_StopTimer(button);
				else
					TargetFrameBuff_UpdateTimer(button, now);
				end
			end
		end
	else
		lTimerElapsed = 0;
	end
	TargetFrameBuff_RefreshDriver();
end

function TargetFrameBuff_Restore()
	-- Resize debuffs to full size
	local button, debuffFrame;
	for i=1, TARGETFRAMEBUFF_MAX_TARGET_DEBUFFS do
		button = lDebuffButtons[i];
		if button then
			debuffFrame = button.stockBorder;
			button:SetWidth(TARGETFRAMEBUFF_AURA_SIZE);
			button:SetHeight(TARGETFRAMEBUFF_AURA_SIZE);
			if debuffFrame then
				debuffFrame:SetWidth(TARGETFRAMEBUFF_AURA_SIZE + 2);
				debuffFrame:SetHeight(TARGETFRAMEBUFF_AURA_SIZE + 2);
			end
		end
	end
end


-- Turn test mode on or off. buffs (0-32) and debuffs (0-32) are optional; debuffs
-- past 16 spill into the buff row, as real ones do with ClassicAPI.
function TargetFrameBuff_SetTest(enabled, buffs, debuffs)
	lTestMode = enabled and true or false;
	if (buffs) then lTestBuffs = math.max(0, math.min(TARGETFRAMEBUFF_MAX_TARGET_BUFFS, math.floor(buffs))); end
	if (debuffs) then lTestDebuffs = math.max(0, math.min(TARGETFRAMEBUFF_MAX_TARGET_BUFFS, math.floor(debuffs))); end
	lTestStart = GetTime();
	lTestElapsed = 0;
	if (lTestMode and UnitExists and TargetUnit and not UnitExists("target")) then
		TargetUnit("player");
	end
	TargetFrameBuff_Update();
	return lTestMode, lTestBuffs, lTestDebuffs;
end

function TargetFrameBuff_IsTest()
	return lTestMode;
end
