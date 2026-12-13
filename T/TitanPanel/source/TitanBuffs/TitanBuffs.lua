TITAN_BUFFS_ID = "Buffs";
TITAN_BUFFS_ICON_SIZE = 16;
TITAN_BUFFS_ICON_GAP = 2;
TITAN_BUFFS_GROUP_GAP = 8;
TITAN_BUFFS_UPDATE_INTERVAL = 0.5;
TITAN_BUFFS_BLINK_THRESHOLD = 30;

local buffSlots = {};
local activeSlots = 0;
local updateTimer = 0;
local blinkAlpha = 1;
local blinkDir = -1;
local blizzFramesHidden = false;
local savedTempEnchantOnUpdate = nil;

function TitanPanelBuffsButton_OnLoad()
	this.registry = {
		id = TITAN_BUFFS_ID,
		builtIn = 1,
		version = TITAN_VERSION,
		menuText = TITAN_BUFFS_MENU_TEXT,
		tooltipTitle = TITAN_BUFFS_TOOLTIP_TITLE,
		tooltipTextFunction = "TitanPanelBuffsButton_GetTooltipText",
		onEnable = TitanPanelBuffsButton_OnEnable,
		onDisable = TitanPanelBuffsButton_OnDisable,
		savedVariables = {
			HideBlizzardBuffs = 1,
			ShowEnchants = 1,
			ShowBuffs = 1,
			ShowDebuffs = 1,
			ShowTimers = 1,
			ShowStacks = 1,
		}
	};
end

function TitanPanelBuffsButton_OnEnable()
	TitanPanelBuffsButton:RegisterEvent("PLAYER_AURAS_CHANGED");
	TitanPanelBuffsButton:RegisterEvent("UNIT_INVENTORY_CHANGED");
	TitanPanelBuffsButton:RegisterEvent("PLAYER_ENTERING_WORLD");
	TitanPanelBuffs_UpdateBlizzardFrames();
	TitanPanelBuffs_UpdateAll();
end

function TitanPanelBuffsButton_OnDisable()
	TitanPanelBuffsButton:UnregisterAllEvents();
	TitanPanelBuffs_HideAllSlots();
	TitanPanelBuffs_RestoreBlizzardFrames();
end

function TitanPanelBuffsButton_OnShow()
	TitanPanelBuffs_UpdateBlizzardFrames();
	TitanPanelBuffs_UpdateAll();
end

function TitanPanelBuffsButton_OnHide()
	TitanPanelBuffs_RestoreBlizzardFrames();
end

function TitanPanelBuffsButton_OnEvent()
	if (event == "UNIT_INVENTORY_CHANGED" and arg1 ~= "player") then
		return;
	end
	if (event == "PLAYER_ENTERING_WORLD") then
		TitanPanelBuffs_UpdateBlizzardFrames();
	end
	TitanPanelBuffs_UpdateAll();
end

function TitanPanelBuffs_HideBlizzardFrames()
	if (blizzFramesHidden) then
		return;
	end
	if (BuffFrame) then
		BuffFrame:UnregisterEvent("PLAYER_AURAS_CHANGED");
		BuffFrame:Hide();
	end
	if (TemporaryEnchantFrame) then
		local onUpdate = TemporaryEnchantFrame:GetScript("OnUpdate");
		if (onUpdate) then
			savedTempEnchantOnUpdate = onUpdate;
		end
		TemporaryEnchantFrame:SetScript("OnUpdate", nil);
		TemporaryEnchantFrame:Hide();
	end
	blizzFramesHidden = true;
end

function TitanPanelBuffs_RestoreBlizzardFrames()
	if (not blizzFramesHidden) then
		return;
	end
	if (BuffFrame) then
		BuffFrame:RegisterEvent("PLAYER_AURAS_CHANGED");
		BuffFrame:Show();
		if (BuffFrame_Update) then
			BuffFrame_Update();
		end
	end
	if (TemporaryEnchantFrame) then
		if (savedTempEnchantOnUpdate) then
			TemporaryEnchantFrame:SetScript("OnUpdate", savedTempEnchantOnUpdate);
		end
		TemporaryEnchantFrame:Show();
	end
	blizzFramesHidden = false;
end

function TitanPanelBuffs_UpdateBlizzardFrames()
	local shouldHide = TitanModule_IsEnabled(TITAN_BUFFS_ID)
		and TitanPanel_IsPluginShown(TITAN_BUFFS_ID)
		and TitanGetVar(TITAN_BUFFS_ID, "HideBlizzardBuffs")
		and TitanPanelBuffsButton:IsVisible();
	if (shouldHide) then
		TitanPanelBuffs_HideBlizzardFrames();
	else
		TitanPanelBuffs_RestoreBlizzardFrames();
	end
end

function TitanPanelBuffs_HideAllSlots()
	for i = 1, getn(buffSlots) do
		buffSlots[i]:Hide();
	end
	activeSlots = 0;
end

local function TitanPanelBuffs_GetSlot(index)
	if (not buffSlots[index]) then
		local slot = CreateFrame("Button", "TitanPanelBuffsSlot" .. index, TitanPanelBuffsButton, "TitanBuffsIconTemplate");
		buffSlots[index] = slot;
	end
	return buffSlots[index];
end

local function TitanPanelBuffs_FormatDuration(seconds)
	if (not seconds or seconds <= 0) then
		return "";
	end
	if (seconds >= 3600) then
		return math.floor(seconds / 3600) .. "h";
	elseif (seconds >= 60) then
		return math.floor(seconds / 60) .. "m";
	else
		return math.floor(seconds) .. "s";
	end
end

local function TitanPanelBuffs_CollectAuras()
	local enchants = {};
	local buffs = {};
	local debuffs = {};

	if (TitanGetVar(TITAN_BUFFS_ID, "ShowEnchants")) then
		local hasMainHandEnchant, mainHandExpiration, mainHandCharges, hasOffHandEnchant, offHandExpiration, offHandCharges = GetWeaponEnchantInfo();
		if (hasMainHandEnchant) then
			table.insert(enchants, {
				kind = "enchant",
				slot = 16,
				enchantIndex = 1,
				texture = GetInventoryItemTexture("player", 16),
				timeLeft = (mainHandExpiration or 0) / 1000,
				stacks = mainHandCharges or 0,
			});
		end
		if (hasOffHandEnchant) then
			table.insert(enchants, {
				kind = "enchant",
				slot = 17,
				enchantIndex = 2,
				texture = GetInventoryItemTexture("player", 17),
				timeLeft = (offHandExpiration or 0) / 1000,
				stacks = offHandCharges or 0,
			});
		end
	end

	if (TitanGetVar(TITAN_BUFFS_ID, "ShowBuffs")) then
		for i = 0, 31 do
			local buffIndex, untilCancelled = GetPlayerBuff(i, "HELPFUL");
			if (buffIndex == -1) then
				break;
			end
			table.insert(buffs, {
				kind = "buff",
				buffIndex = buffIndex,
				untilCancelled = untilCancelled,
				texture = GetPlayerBuffTexture(buffIndex),
				timeLeft = GetPlayerBuffTimeLeft(buffIndex) or 0,
				stacks = GetPlayerBuffApplications(buffIndex) or 0,
			});
		end
	end

	if (TitanGetVar(TITAN_BUFFS_ID, "ShowDebuffs")) then
		for i = 0, 15 do
			local buffIndex, untilCancelled = GetPlayerBuff(i, "HARMFUL");
			if (buffIndex == -1) then
				break;
			end
			table.insert(debuffs, {
				kind = "debuff",
				buffIndex = buffIndex,
				untilCancelled = untilCancelled,
				texture = GetPlayerBuffTexture(buffIndex),
				timeLeft = GetPlayerBuffTimeLeft(buffIndex) or 0,
				stacks = GetPlayerBuffApplications(buffIndex) or 0,
				dispelType = GetPlayerBuffDispelType(buffIndex),
			});
		end
	end

	return enchants, buffs, debuffs;
end

function TitanPanelBuffs_UpdateAll()
	if (not TitanModule_IsEnabled(TITAN_BUFFS_ID) or not TitanPanelBuffsButton:IsVisible()) then
		return;
	end

	local showTimers = TitanGetVar(TITAN_BUFFS_ID, "ShowTimers");
	local showStacks = TitanGetVar(TITAN_BUFFS_ID, "ShowStacks");
	local enchants, buffs, debuffs = TitanPanelBuffs_CollectAuras();
	local groups = { enchants, buffs, debuffs };

	local xOffset = 0;
	local slotIndex = 0;
	local prevGroupNonEmpty = false;

	for g = 1, getn(groups) do
		local group = groups[g];
		if (getn(group) > 0) then
			if (prevGroupNonEmpty) then
				xOffset = xOffset + TITAN_BUFFS_GROUP_GAP;
			end
			for i = 1, getn(group) do
				local item = group[i];
				slotIndex = slotIndex + 1;
				local slot = TitanPanelBuffs_GetSlot(slotIndex);
				local slotName = slot:GetName();
				local icon = getglobal(slotName .. "Icon");
				local border = getglobal(slotName .. "Border");
				local count = getglobal(slotName .. "Count");
				local duration = getglobal(slotName .. "Duration");

				slot.kind = item.kind;
				slot.buffIndex = item.buffIndex;
				slot.enchantSlot = item.slot;
				slot.enchantIndex = item.enchantIndex;
				slot.untilCancelled = item.untilCancelled;
				slot.timeLeft = item.timeLeft;

				icon:SetTexture(item.texture or "Interface\\Icons\\INV_Misc_QuestionMark");

				if (item.kind == "debuff") then
					local color = (DebuffTypeColor and DebuffTypeColor[item.dispelType or "none"]) or { r = 0.8, g = 0, b = 0 };
					border:SetVertexColor(color.r, color.g, color.b);
					border:Show();
				elseif (item.kind == "enchant") then
					border:SetVertexColor(0.7, 0.4, 1.0);
					border:Show();
				else
					border:Hide();
				end

				if (showStacks and item.stacks and item.stacks > 1) then
					count:SetText(item.stacks);
					count:Show();
				else
					count:SetText("");
					count:Hide();
				end

				local slotWidth = TITAN_BUFFS_ICON_SIZE;
				if (showTimers and not item.untilCancelled and item.timeLeft and item.timeLeft > 0) then
					duration:SetText(TitanPanelBuffs_FormatDuration(item.timeLeft));
					duration:Show();
					slotWidth = TITAN_BUFFS_ICON_SIZE + 2 + duration:GetStringWidth();
				else
					duration:SetText("");
					duration:Hide();
				end

				slot:ClearAllPoints();
				slot:SetPoint("LEFT", TitanPanelBuffsButton, "LEFT", xOffset, 0);
				slot:SetWidth(slotWidth);
				slot:SetHeight(TITAN_BUFFS_ICON_SIZE);
				slot:Show();

				xOffset = xOffset + slotWidth + TITAN_BUFFS_ICON_GAP;
			end
			prevGroupNonEmpty = true;
		end
	end

	for i = slotIndex + 1, getn(buffSlots) do
		buffSlots[i]:Hide();
	end
	activeSlots = slotIndex;

	local emptyText = getglobal("TitanPanelBuffsButtonEmptyText");
	local totalWidth;
	if (slotIndex == 0) then
		emptyText:SetText(TITAN_BUFFS_EMPTY_TEXT);
		emptyText:Show();
		totalWidth = math.max(36, emptyText:GetStringWidth() + 4);
	else
		emptyText:Hide();
		totalWidth = math.max(16, xOffset - TITAN_BUFFS_ICON_GAP);
	end

	local currentWidth = TitanPanelBuffsButton:GetWidth() or 0;
	if (math.abs(currentWidth - totalWidth) > 1) then
		TitanPanelBuffsButton:SetWidth(totalWidth);
		TitanPanelButton_Justify();
	end
end

function TitanPanelBuffsButton_OnUpdate(elapsed)
	if (not TitanModule_IsEnabled(TITAN_BUFFS_ID) or not TitanPanelBuffsButton:IsVisible()) then
		return;
	end

	blinkAlpha = blinkAlpha + blinkDir * elapsed * 1.5;
	if (blinkAlpha <= 0.35) then
		blinkAlpha = 0.35;
		blinkDir = 1;
	elseif (blinkAlpha >= 1.0) then
		blinkAlpha = 1.0;
		blinkDir = -1;
	end

	for i = 1, activeSlots do
		local slot = buffSlots[i];
		if (not slot.untilCancelled and slot.timeLeft and slot.timeLeft > 0 and slot.timeLeft < TITAN_BUFFS_BLINK_THRESHOLD) then
			slot:SetAlpha(blinkAlpha);
		else
			slot:SetAlpha(1.0);
		end
	end

	updateTimer = updateTimer + elapsed;
	if (updateTimer >= TITAN_BUFFS_UPDATE_INTERVAL) then
		updateTimer = 0;
		TitanPanelBuffs_UpdateAll();
		for i = 1, activeSlots do
			local slot = buffSlots[i];
			if (GameTooltip:IsOwned(slot)) then
				if (slot.kind == "enchant") then
					GameTooltip:SetInventoryItem("player", slot.enchantSlot);
				else
					GameTooltip:SetPlayerBuff(slot.buffIndex);
				end
				GameTooltip:Show();
				break;
			end
		end
	end
end

function TitanPanelBuffsButton_GetTooltipText()
	return TITAN_BUFFS_TOOLTIP_EMPTY;
end

function TitanPanelBuffsIcon_OnEnter()
	TitanUtils_StopAutoHideCounting(this:GetName());
	local pos = TitanUtils_GetRealPosition(TITAN_BUFFS_ID);
	local anchor = "ANCHOR_BOTTOMLEFT";
	if (pos == TITAN_PANEL_PLACE_BOTTOM) then
		anchor = "ANCHOR_TOPLEFT";
	end
	GameTooltip:SetOwner(this, anchor);
	if (this.kind == "enchant") then
		GameTooltip:SetInventoryItem("player", this.enchantSlot);
	else
		GameTooltip:SetPlayerBuff(this.buffIndex);
	end
	GameTooltip:Show();
end

function TitanPanelBuffsIcon_OnLeave()
	TitanUtils_StartAutoHideCounting();
	GameTooltip:Hide();
end

function TitanPanelBuffsIcon_OnClick(button)
	if (button == "RightButton") then
		if (IsShiftKeyDown() or this.kind == "debuff") then
			TitanUtils_CloseAllControlFrames();
			if (TitanPanelRightClickMenu_IsVisible()) then
				TitanPanelRightClickMenu_Close();
			end
			ToggleDropDownMenu(1, nil, TitanPanelBuffsButtonRightClickMenu, this, 0, 0);
		elseif (this.kind == "buff" and this.buffIndex) then
			CancelPlayerBuff(this.buffIndex);
		elseif (this.kind == "enchant" and this.enchantIndex and CancelItemTempEnchantment) then
			CancelItemTempEnchantment(this.enchantIndex);
		end
	end
end

function TitanPanelBuffs_ToggleVar()
	local var = this.value;
	if (not var) then
		return;
	end
	TitanToggleVar(TITAN_BUFFS_ID, var);
	TitanPanelBuffs_UpdateBlizzardFrames();
	TitanPanelBuffs_UpdateAll();
end

local function TitanPanelBuffs_AddMenuToggle(text, var)
	local info = {};
	info.text = text;
	info.value = var;
	info.func = TitanPanelBuffs_ToggleVar;
	info.checked = TitanGetVar(TITAN_BUFFS_ID, var);
	info.keepShownOnClick = 1;
	UIDropDownMenu_AddButton(info);
end

function TitanPanelRightClickMenu_PrepareBuffsMenu()
	TitanPanelRightClickMenu_AddTitle(TITAN_BUFFS_MENU_TEXT);
	TitanPanelBuffs_AddMenuToggle(TITAN_BUFFS_MENU_HIDE_BLIZZARD, "HideBlizzardBuffs");
	TitanPanelRightClickMenu_AddSpacer();
	TitanPanelBuffs_AddMenuToggle(TITAN_BUFFS_MENU_SHOW_ENCHANTS, "ShowEnchants");
	TitanPanelBuffs_AddMenuToggle(TITAN_BUFFS_MENU_SHOW_BUFFS, "ShowBuffs");
	TitanPanelBuffs_AddMenuToggle(TITAN_BUFFS_MENU_SHOW_DEBUFFS, "ShowDebuffs");
	TitanPanelRightClickMenu_AddSpacer();
	TitanPanelBuffs_AddMenuToggle(TITAN_BUFFS_MENU_SHOW_TIMERS, "ShowTimers");
	TitanPanelBuffs_AddMenuToggle(TITAN_BUFFS_MENU_SHOW_STACKS, "ShowStacks");
	TitanPanelRightClickMenu_AddSpacer();
	TitanPanelRightClickMenu_AddCommand(TITAN_PANEL_MENU_HIDE, TITAN_BUFFS_ID, TITAN_PANEL_MENU_FUNC_HIDE);
end
