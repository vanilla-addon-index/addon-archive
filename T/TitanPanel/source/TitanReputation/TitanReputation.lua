TITAN_REPUTATION_ID = "Reputation";

TitanReputation_SessionFaction = nil;
TitanReputation_SessionStart = nil;
TitanReputation_SessionGain = 0;

function TitanPanelReputationButton_OnLoad()
	this.registry = {
		id = TITAN_REPUTATION_ID,
		builtIn = 1,
		version = TITAN_VERSION,
		menuText = "Reputation",
		buttonTextFunction = "TitanPanelReputationButton_GetButtonText",
		tooltipTitle = "Reputation",
		tooltipTextFunction = "TitanPanelReputationButton_GetTooltipText",
		icon = "Interface\\Icons\\INV_Misc_Note_02",
		iconWidth = 16,
		savedVariables = {
			SelectedFaction = TITAN_NIL,
			ShowStanding = 1,
			ShowValue = 1,
			ShowPercent = 1,
			ShowColoredText = 1,
			ShowLabelText = 1,
			ShowIcon = 1,
		},
		onEnable = TitanPanelReputationButton_OnEnable,
	};
end

function TitanPanelReputationButton_OnEnable()
	TitanPanelReputationButton:RegisterEvent("UPDATE_FACTION");
	TitanPanelReputationButton:RegisterEvent("PLAYER_ENTERING_WORLD");
	TitanPanelReputation_Refresh();
end

function TitanPanelReputationButton_OnEvent()
	if (event == "UPDATE_FACTION" or event == "PLAYER_ENTERING_WORLD") then
		TitanPanelReputation_Refresh();
		TitanPanelButton_UpdateButton(TITAN_REPUTATION_ID);
	end
end

function TitanPanelReputationButton_OnClick(button)
	if (button == "LeftButton" and not IsShiftKeyDown()) then
		ToggleCharacter("ReputationFrame");
	end
end

function TitanPanelReputation_GetTrackedInfo()
	local selected = TitanGetVar(TITAN_REPUTATION_ID, "SelectedFaction");
	if (selected) then
		local numFactions = GetNumFactions();
		local i;
		for i = 1, numFactions do
			local name, _, standingId, barMin, barMax, barValue, _, _, isHeader = GetFactionInfo(i);
			if (name and not isHeader and name == selected) then
				return name, standingId, barMin, barMax, barValue;
			end
		end
		return nil;
	end
	return GetWatchedFactionInfo();
end

function TitanPanelReputation_Refresh()
	local name, standingId, barMin, barMax, barValue = TitanPanelReputation_GetTrackedInfo();
	if (not name or not barValue) then
		return;
	end
	if (TitanReputation_SessionFaction ~= name or not TitanReputation_SessionStart) then
		TitanReputation_SessionFaction = name;
		TitanReputation_SessionStart = barValue;
		TitanReputation_SessionGain = 0;
	else
		TitanReputation_SessionGain = barValue - TitanReputation_SessionStart;
	end
end

local function TitanPanelReputation_GetStandingColor(standingId)
	if (FACTION_BAR_COLORS and standingId) then
		return FACTION_BAR_COLORS[standingId];
	end
	return nil;
end

function TitanPanelReputationButton_GetButtonText(id)
	local name, standingId, barMin, barMax, barValue = TitanPanelReputation_GetTrackedInfo();
	if (not name) then
		return "Reputation: ", TitanUtils_GetNormalText("None");
	end

	local standingName = getglobal("FACTION_STANDING_LABEL" .. (standingId or "")) or "";
	local current = (barValue or 0) - (barMin or 0);
	local max = (barMax or 0) - (barMin or 0);
	local percent = 0;
	if (max > 0) then
		percent = floor((current / max) * 100);
	end

	local parts = {};
	if (TitanGetVar(TITAN_REPUTATION_ID, "ShowStanding") and standingName ~= "") then
		table.insert(parts, standingName);
	end
	if (TitanGetVar(TITAN_REPUTATION_ID, "ShowValue")) then
		table.insert(parts, current .. "/" .. max);
	end
	if (TitanGetVar(TITAN_REPUTATION_ID, "ShowPercent")) then
		table.insert(parts, format("(%d%%)", percent));
	end

	local valueText = table.concat(parts, " ");
	if (valueText == "") then
		return name, "";
	end

	local color = TitanPanelReputation_GetStandingColor(standingId);
	if (TitanGetVar(TITAN_REPUTATION_ID, "ShowColoredText") and color) then
		valueText = TitanUtils_GetColoredText(valueText, color);
	else
		valueText = TitanUtils_GetHighlightText(valueText);
	end

	return name .. ": ", valueText;
end

function TitanPanelReputationButton_GetTooltipText()
	local name, standingId, barMin, barMax, barValue = TitanPanelReputation_GetTrackedInfo();
	if (not name) then
		return TitanUtils_GetNormalText("No faction watched or selected.") .. "\n" ..
			TitanUtils_GetGreenText("Hint: Left-click to open Reputation.");
	end

	local standingName = getglobal("FACTION_STANDING_LABEL" .. (standingId or "")) or "";
	local current = (barValue or 0) - (barMin or 0);
	local max = (barMax or 0) - (barMin or 0);
	local percent = 0;
	if (max > 0) then
		percent = (current / max) * 100;
	end
	local toNext = max - current;
	if (toNext < 0) then
		toNext = 0;
	end

	local gain = TitanReputation_SessionGain or 0;
	local gainText;
	if (gain >= 0) then
		gainText = "+" .. gain;
	else
		gainText = tostring(gain);
	end

	local color = TitanPanelReputation_GetStandingColor(standingId);
	local standingText;
	if (color) then
		standingText = TitanUtils_GetColoredText(standingName, color);
	else
		standingText = TitanUtils_GetHighlightText(standingName);
	end

	return "" ..
		"Faction:\t" .. TitanUtils_GetHighlightText(name) .. "\n" ..
		"Standing:\t" .. standingText .. "\n" ..
		"Progress:\t" .. TitanUtils_GetHighlightText(format("%d / %d (%.1f%%)", current, max, percent)) .. "\n" ..
		"To Next Standing:\t" .. TitanUtils_GetHighlightText(toNext) .. "\n" ..
		"Session Gain:\t" .. TitanUtils_GetHighlightText(gainText) .. "\n" ..
		"\n" ..
		TitanUtils_GetGreenText("Hint: Left-click to open Reputation.");
end

function TitanPanelReputation_SelectFaction()
	if (not this.value or this.value == TITAN_NIL) then
		TitanSetVar(TITAN_REPUTATION_ID, "SelectedFaction", nil);
	else
		TitanSetVar(TITAN_REPUTATION_ID, "SelectedFaction", this.value);
	end
	TitanReputation_SessionFaction = nil;
	TitanReputation_SessionStart = nil;
	TitanReputation_SessionGain = 0;
	TitanPanelReputation_Refresh();
	TitanPanelButton_UpdateButton(TITAN_REPUTATION_ID, 1);
	TitanPanelRightClickMenu_Close();
end

function TitanPanelRightClickMenu_PrepareReputationMenu()
	if (UIDROPDOWNMENU_MENU_LEVEL == 2) then
		if (UIDROPDOWNMENU_MENU_VALUE == "SelectFaction") then
			TitanPanelRightClickMenu_AddTitle("Select Faction", UIDROPDOWNMENU_MENU_LEVEL);
			local selected = TitanGetVar(TITAN_REPUTATION_ID, "SelectedFaction");

			local info = {};
			info.text = "Watched Faction (Auto)";
			info.value = TITAN_NIL;
			info.func = TitanPanelReputation_SelectFaction;
			info.checked = (not selected);
			UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);

			TitanPanelRightClickMenu_AddSpacer(UIDROPDOWNMENU_MENU_LEVEL);

			local numFactions = GetNumFactions();
			local i;
			for i = 1, numFactions do
				local name, _, _, _, _, _, _, _, isHeader = GetFactionInfo(i);
				if (name and not isHeader) then
					info = {};
					info.text = name;
					info.value = name;
					info.func = TitanPanelReputation_SelectFaction;
					info.checked = (selected == name);
					UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
				end
			end
		end
		return;
	end

	TitanPanelRightClickMenu_AddTitle(TitanPlugins[TITAN_REPUTATION_ID].menuText);

	local info = {};
	info.text = "Select Faction";
	info.hasArrow = 1;
	info.value = "SelectFaction";
	UIDropDownMenu_AddButton(info);

	TitanPanelRightClickMenu_AddSpacer();
	TitanPanelRightClickMenu_AddToggleVar("Show Standing", TITAN_REPUTATION_ID, "ShowStanding");
	TitanPanelRightClickMenu_AddToggleVar("Show Value", TITAN_REPUTATION_ID, "ShowValue");
	TitanPanelRightClickMenu_AddToggleVar("Show Percent", TITAN_REPUTATION_ID, "ShowPercent");
	TitanPanelRightClickMenu_AddSpacer();
	TitanPanelRightClickMenu_AddToggleColoredText(TITAN_REPUTATION_ID);
	TitanPanelRightClickMenu_AddToggleLabelText(TITAN_REPUTATION_ID);
	TitanPanelRightClickMenu_AddToggleIcon(TITAN_REPUTATION_ID);
	TitanPanelRightClickMenu_AddSpacer();
	TitanPanelRightClickMenu_AddCommand(TITAN_PANEL_MENU_HIDE, TITAN_REPUTATION_ID, TITAN_PANEL_MENU_FUNC_HIDE);
end
