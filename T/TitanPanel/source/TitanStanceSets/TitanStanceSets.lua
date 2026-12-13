-- Constants
TITAN_PANEL_UPDATE_BUTTON = 1;
TITAN_PANEL_UDPATE_TOOLTIP = 2;
TITAN_PANEL_UPDATE_ALL = 3;
TITAN_PANEL_LABEL_SEPARATOR = "  "

TITAN_PANEL_BUTTON_TYPE_TEXT = 1;
TITAN_PANEL_BUTTON_TYPE_ICON = 2;
TITAN_PANEL_BUTTON_TYPE_COMBO = 3;
TITAN_PANEL_BUTTON_TYPE_CUSTOM = 4;

TITAN_STANCESETS_ID = "TitanStanceSets";
TITAN_STANCESETS_FREQUENCY = 1;

TitanStanceSet_INDEX = 0;
TitanStanceSet_MAX_STANCES = 5

BINDING_HEADER_STANCESETS = "Stance Sets"
BINDING_NAME_TOGGLESTANCESETSDLG = "Toggle Configuration Pane";
BINDING_NAME_STANCESETNEXT = "Equip Next Weapon Set";

TitanStanceSetsOptions = {};

--UIPanelWindows["TitanStanceSetsFrame"] = { area = "left", pushable = 5 }; 

function TitanOptionSlider_TooltipText(text, value) 
	return text .. GREEN_FONT_COLOR_CODE .. value .. FONT_COLOR_CODE_CLOSE;
end

function TitanPanelStanceSetsButton_OnEnable()
	TitanStanceSetsFrame:RegisterEvent("UPDATE_BONUS_ACTIONBAR");
	TitanStanceSetsFrame:RegisterEvent("SPELLS_CHANGED");
	TitanWeaponQuickSwapFrame:RegisterEvent("ITEM_LOCK_CHANGED");
	TitanPanelStanceSetsButton:RegisterEvent("VARIABLES_LOADED");
end

function TitanPanelStanceSetsButton_OnDisable()
	TitanStanceSetsFrame:UnregisterAllEvents();
	TitanWeaponQuickSwapFrame:UnregisterAllEvents();
	TitanStanceSetsFrame:Hide();
end

function TitanPanelStanceSetsButton_OnLoad()
	-- register plugin
	this.registry = { 
		id = TITAN_STANCESETS_ID,
		menuText = TitanStanceSetS_LOCALE["menu"],
		buttonTextFunction = "TitanPanelStanceSetsButton_GetButtonText",
		tooltipTitle = TitanStanceSetS_LOCALE["tooltip"],
		tooltipTextFunction = "TitanPanelStanceSetsButton_GetTooltipText",
		frequency = TITAN_STANCESETS_FREQUENCY, 
		icon = "Interface\\Icons\\Ability_Warrior_ShieldWall",
		iconWidth = 16,
		onEnable = TitanPanelStanceSetsButton_OnEnable,
		onDisable = TitanPanelStanceSetsButton_OnDisable,
		savedVariables = {
			ShowIcon = 1,
			ShowLabelText = 1,
			ShowColoredText = TITAN_NIL
		}
	};

end

function TitanPanelStanceSetsButton_OnEvent()
	if(event == "VARIABLES_LOADED") then
		if (TitanStanceSetsOptions.TitanStanceSetsLocked == nil) then
			TitanStanceSetsOptions.TitanStanceSetsLocked = false;
		end
		if (TitanStanceSetsOptions.ShowStance == nil) then
			TitanStanceSetsOptions.ShowStance = true;
		end
	end
end

function TitanPanelStanceSetsButton_GetButtonText(id)
	local retstr = "";

	-- supports turning off labels
	if (TitanGetVar(TITAN_STANCESETS_ID, "ShowLabelText")) then
		if (TitanStanceSetsOptions.ShowStance) then
			retstr =  TitanStanceSetS_LOCALE["button"];
		else
			retstr =  TitanStanceSetS_LOCALE["cbutton"];
		end
	end
	
	if (TitanStanceSetsOptions.ShowStance) then
		if (TitanGetVar(TITAN_STANCESETS_ID, "ShowColoredText")) then	
			retstr = retstr .. TitanUtils_GetGreenText(TitanStanceSets_GetCurrentForm());
		else
			retstr = retstr .. TitanUtils_GetNormalText(TitanStanceSets_GetCurrentForm());
		end
	end

	return retstr;
end

function TitanPanelStanceSetsButton_GetTooltipText()
	local retstr = TitanUtils_GetGreenText("Hint: Left click to open Stance Sets");
	return retstr;
end

function TitanPanelRightClickMenu_PrepareStanceSetsMenu()
	TitanPanelRightClickMenu_AddTitle(TitanPlugins[TITAN_STANCESETS_ID].menuText);
	info = {};
	info.text = ATLAS_OPTIONS_SHOWSTANCE;
	info.func = TitanStanceSetOptions_ShowStanceToggle;
	info.value = ATLAS_OPTIONS_SHOWSTANCE;
	info.checked = TitanStanceSetsOptions.ShowStance;
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);

	info = {};

	TitanPanelRightClickMenu_AddSpacer();	
	TitanPanelRightClickMenu_AddToggleIcon(TITAN_STANCESETS_ID);
	TitanPanelRightClickMenu_AddToggleLabelText(TITAN_STANCESETS_ID);
	TitanPanelRightClickMenu_AddToggleColoredText(TITAN_STANCESETS_ID);
	
	TitanPanelRightClickMenu_AddSpacer();	
	TitanPanelRightClickMenu_AddCommand(TITAN_PANEL_MENU_HIDE, TITAN_STANCESETS_ID, TITAN_PANEL_MENU_FUNC_HIDE);
end

function TitanPanelStanceSetsButton_OnClick(button)
	if ( button == "LeftButton" ) then
		TitanStanceSets_Toggle();
	end
end

function TitanStanceSetOptions_ShowStanceToggle()
	if(TitanStanceSetsOptions.ShowStance) then
		TitanStanceSetsOptions.ShowStance = false;
	else
		TitanStanceSetsOptions.ShowStance = true;
	end
end

function TitanStanceSets_StartMoving()
	if(not TitanStanceSetsOptions.TitanStanceSetsLocked) then
		TitanStanceSetsFrame:StartMoving();
	end
end

function TitanStanceSets_ToggleLock()
	if(TitanStanceSetsOptions.TitanStanceSetsLocked) then
		TitanStanceSetsOptions.TitanStanceSetsLocked = false;
		TitanStanceSets_UpdateLock();
	else
		TitanStanceSetsOptions.TitanStanceSetsLocked = true;
		TitanStanceSets_UpdateLock();
	end
end

function TitanStanceSets_UpdateLock()
	if(TitanStanceSetsOptions.TitanStanceSetsLocked) then
		TitanStanceSetsLockNorm:SetTexture("Interface\\AddOns\\TitanPanel\\TitanStanceSets\\Images\\LockButton-Locked-Up");
		TitanStanceSetsLockPush:SetTexture("Interface\\AddOns\\TitanPanel\\TitanStanceSets\\Images\\LockButton-Locked-Down");
	else
		TitanStanceSetsLockNorm:SetTexture("Interface\\AddOns\\TitanPanel\\TitanStanceSets\\Images\\LockButton-Unlocked-Up");
		TitanStanceSetsLockPush:SetTexture("Interface\\AddOns\\TitanPanel\\TitanStanceSets\\Images\\LockButton-Unlocked-Down");
	end
end

function TitanStanceSets_OnLoad()
	
	tinsert(UISpecialFrames, "TitanStanceSetsFrame");
	UIPanelWindows["TitanStanceSetsFrame"] = nil;
	TitanStanceSetsFrame:RegisterForDrag("LeftButton");
	SlashCmdList["TitanStanceSetS"] = TitanStanceSets_SlashCmd;
	SLASH_STANCESETS1 = "/TitanStanceSets";
	
	TitanStanceSets = { };
end

function TitanStanceSets_OnShow()
	return TitanStanceSets_UpdateAllStances();	
end

function TitanStanceSets_OnEvent(event, arg1)
	if event == "UPDATE_BONUS_ACTIONBAR" then
		return TitanStanceSets_FormChanged();
	elseif event == "SPELLS_CHANGED" then 
		return TitanStanceSets_SpellsChanged();
	elseif event == "VARIABLES_LOADED" then
		TitanStanceSets_UpdateLock();
	end
end

function TitanStanceSets_SlashCmd(cmd)
	if cmd and cmd == "next" then
		return TitanStanceSets_Next();
	end
	
	return TitanStanceSets_Toggle();
end

function TitanStanceSets_Toggle()
	if TitanStanceSetsFrame:IsVisible() then
		HideUIPanel(TitanStanceSetsFrame);
	else
		ShowUIPanel(TitanStanceSetsFrame);
	end
end

function TitanStanceSets_SpellsChanged()
	-- Spells have changed, this may mean that we've got a new shapeshift form
	if TitanStanceSetsFrame:IsVisible() then
		return TitanStanceSets_UpdateAllStances();
	end
end

function TitanStanceSet_SetButtonTextureAndName(suffix,texture,itemName)
	local btn = getglobal("TitanStanceSetsFrameSet"..suffix);
	if btn then
		SetItemButtonTexture(btn, texture);
		btn.itemName = itemName;
	end
end

function TitanStanceSet_FindAndSetButtonTexture(suffix, itemName)
	if itemName and itemName ~= "" then
		local bag, slot = TitanWeaponQuickSwap_FindItem(itemName);
		if bag and slot then
			local texture;
			if bag == -1 then
				texture = GetInventoryItemTexture("player", slot);
			else
				texture = GetContainerItemInfo(bag, slot);
			end
			TitanStanceSet_SetButtonTextureAndName(suffix, texture, itemName);
		else
			-- if not found, just use a generic icon
			TitanStanceSet_SetButtonTextureAndName(suffix, "Interface\\Icons\\INV_Misc_Gift_01", itemName);
		end
	else
		-- no item name, no icon
		TitanStanceSet_SetButtonTextureAndName(suffix, nil, itemName);
	end
end

function TitanStanceSets_UpdateAllStances()
	local allstances = TitanStanceSets_GetAllForms();
	
	for i=1,TitanStanceSet_MAX_STANCES do
		local stanceName = allstances[i];
		local frameStance = getglobal("TitanStanceSetsFrameSet"..i);
		local frameLabel = getglobal("TitanStanceSetsFrameSet"..i.."Title");
		
		if frameStance then
			local chkForceFirst = getglobal(frameStance:GetName().."ForceFirst");

			if stanceName then
				frameStance.StanceName = stanceName;
				
				frameStance:Show();
				if frameLabel then frameLabel:SetText(stanceName); end
				
				local playerName = UnitName("player");
				local setName = playerName.."_"..stanceName;
				local TitanStanceSet = TitanStanceSets[setName];
				
				if TitanStanceSets[setName.."_ForceFirst"] then
					chkForceFirst:SetChecked(1);
				else
					chkForceFirst:SetChecked(nil);
				end
				
				if TitanStanceSet then
				  TitanStanceSet_FindAndSetButtonTexture(i.."MainHand1", TitanStanceSet[1]);
				  TitanStanceSet_FindAndSetButtonTexture(i.."OffHand1", TitanStanceSet[2]);
				  TitanStanceSet_FindAndSetButtonTexture(i.."MainHand2", TitanStanceSet[3]);
				  TitanStanceSet_FindAndSetButtonTexture(i.."OffHand2", TitanStanceSet[4]);
				  TitanStanceSet_FindAndSetButtonTexture(i.."MainHand3", TitanStanceSet[5]);
				  TitanStanceSet_FindAndSetButtonTexture(i.."OffHand3", TitanStanceSet[6]);
				else
					TitanStanceSet_SetButtonTextureAndName(i.."MainHand1", nil, nil);
					TitanStanceSet_SetButtonTextureAndName(i.."OffHand1", nil, nil);
					TitanStanceSet_SetButtonTextureAndName(i.."MainHand2", nil, nil);
					TitanStanceSet_SetButtonTextureAndName(i.."OffHand2", nil, nil);
					TitanStanceSet_SetButtonTextureAndName(i.."MainHand3", nil, nil);
					TitanStanceSet_SetButtonTextureAndName(i.."OffHand3", nil, nil);
				end
			else				
				frameStance:Hide();
			end
		end  -- if frame found
	end  -- for i 1,MAX
end

function TitanStanceSets_GetCurrentStanceSet()
	if not TitanStanceSets then return end

	local currentForm = TitanStanceSets_GetCurrentForm();
	local playerName = UnitName("player");
	
	if not playerName then return; end  -- player name might not be defined if not logged yet

	local setName = playerName.."_"..currentForm;
	return TitanStanceSets[setName], setName;
end

function TitanStanceSets_Next()
	local playerFormSet = TitanStanceSets_GetCurrentStanceSet();
	if playerFormSet then
		for i = 1,6 do
			if not playerFormSet[i] and playerFormSet[i+1] then
				playerFormSet[i] = "";
			end
		end
						
		return TitanWeaponSwap(unpack(playerFormSet));
	end
end

function TitanStanceSets_FormChanged()
	local playerFormSet, setName = TitanStanceSets_GetCurrentStanceSet();
	if playerFormSet then
		if TitanStanceSets[setName.."_ForceFirst"] then
			-- must have at least one thing to do a swap
			if playerFormSet[1] or playerFormSet[2] then
				return TitanWeaponSwap(playerFormSet[1], playerFormSet[2]);
			end
		elseif table.getn(playerFormSet) > 0 then
			-- If not forcing a set, only swap if we don't already a known set currently engaged
			local matchingsetidx = TitanWeaponQuickSwap_FindCurrentSetIndex(16, 17, 1, playerFormSet);
			if not matchingsetidx then
				return TitanWeaponSwap(unpack(playerFormSet));
			end
		end
	end
end

function TitanStanceSets_GetCurrentForm()
	for i=1,GetNumShapeshiftForms(),1 do
		local _, name, isActive = GetShapeshiftFormInfo(i);
		if isActive then
			return name;
		end
	end
	
	return "Default";
end

function TitanStanceSets_GetAllForms()
	local retVal = { };
	table.insert(retVal, "Default");
	for i=1,GetNumShapeshiftForms() do
		local _, name = GetShapeshiftFormInfo(i);
		table.insert(retVal, name);
	end
	
	return retVal;
end

function TitanStanceSetSlot_OnEnter()
	if this.itemName and this.itemName ~= "" then
		GameTooltip:SetOwner(this, "ANCHOR_RIGHT");
		
		local bag,slot = TitanWeaponQuickSwap_FindItem(this.itemName);
		if bag and slot then
			if bag == -1 then
				GameTooltip:SetInventoryItem("player", slot);
			else
				GameTooltip:SetBagItem(bag,slot);
			end
		else
			GameTooltip:SetText(this.itemName, 1.0, 1.0, 1.0);
		end
		
		GameTooltip:Show();
	end
end

function TitanStanceSetSlot_IDToSlotID(id)
	if id == 1 or id == 3 or id == 5 then
		return 16;
	else
		return 17;
	end
end

function TitanStanceSetSlot_OnDragStart()
	local frmParent = this:GetParent();
	local playerName = UnitName("player");
	local setName = playerName.."_"..frmParent.StanceName;
	
	local TitanStanceSet = TitanStanceSets[setName];
	if TitanStanceSet then
		TitanStanceSet[this:GetID()] = nil;
		ResetCursor();
		TitanStanceSets_UpdateAllStances();
	end
end

function TitanStanceSetSlot_TakeItemOffCursor(srcBag, srcSlot)
	if srcBag == -1 then
		PickupInventoryItem(srcSlot);
	else
		PickupContainerItem(srcBag, srcSlot);
	end
end

function TitanStanceSetSlot_OnReceiveDrag()
	TitanStanceSetSlot_OnClick("LeftButton");
end

function TitanStanceSetSlot_OnClick(arg1)
	local slotID = TitanStanceSetSlot_IDToSlotID(this:GetID());
	
	arg1 = arg1 or "";
	if arg1 == "LeftButton" then
		if CursorHasItem() and TitanStanceSets_PickedupItem then
			local itemName = TitanWeaponQuickSwap_GetItemName(TitanStanceSets_PickedupItem.bag,
				TitanStanceSets_PickedupItem.slot);
				
			if CursorCanGoInSlot(slotID) then
				local frmParent = this:GetParent();
				local playerName = UnitName("player");
				local setName = playerName.."_"..frmParent.StanceName;
		
				local TitanStanceSet = TitanStanceSets[setName];
				if not TitanStanceSet then TitanStanceSet = {}; end
				TitanStanceSet[this:GetID()] = itemName;
				TitanStanceSets[setName] = TitanStanceSet;
					
				TitanStanceSets_UpdateAllStances();
			else
				Print(itemName.." can not go in that slot!");
			end
	
			ResetCursor();
			TitanStanceSetSlot_TakeItemOffCursor(TitanStanceSets_PickedupItem.bag,TitanStanceSets_PickedupItem.slot);
		end  -- if has item and we know where it came from

		TitanStanceSets_PickedupItem = nil;	
	end  -- if left button
end

local TitanStanceSets_Save_PickupContainerItem = PickupContainerItem;
PickupContainerItem = function (bag,slot)
	TitanStanceSets_PickedupItem = { };
	TitanStanceSets_PickedupItem.bag = bag;
	TitanStanceSets_PickedupItem.slot = slot;
	return TitanStanceSets_Save_PickupContainerItem(bag,slot);
end

local TitanStanceSets_Save_PickupInventoryItem = PickupInventoryItem;
PickupInventoryItem = function (slot)
	TitanStanceSets_PickedupItem = { };
	TitanStanceSets_PickedupItem.bag = -1;
	TitanStanceSets_PickedupItem.slot = slot;
	return TitanStanceSets_Save_PickupInventoryItem(slot);
end

function TitanStanceSetsForceCheck_OnClick()
	local frmParent = this:GetParent();
	local playerName = UnitName("player");
	local setName = playerName.."_"..frmParent.StanceName.."_ForceFirst";
	
	if not TitanStanceSets then TitanStanceSets = { }; end
	
	if (this:GetChecked()) then
		TitanStanceSets[setName] = true;
		PlaySound("igMainMenuOptionCheckBoxOff");
	else
		TitanStanceSets[setName] = nil;
		PlaySound("igMainMenuOptionCheckBoxOn");
	end
end

function TitanStanceSets_DebugReport(msg, color, bSecondChatWindow)
	local r = 0.50;
	local g = 0.50;
	local b = 1.00;

	if (color) then
		r = color.r;
		g = color.g;
		b = color.b;
	end

	local frame = DEFAULT_CHAT_FRAME;
	if (bSecondChatWindow) then
		frame = ChatFrame2;
	end

	if (frame) then
		frame:AddMessage(msg,r,g,b);
	end
end
