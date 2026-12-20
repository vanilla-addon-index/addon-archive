-- Settings remain usable through /tfb on unmodified 1.12 clients.
local POSITION_KEYS = {"buffOffsetX", "buffOffsetY", "debuffOffsetX", "debuffOffsetY"};
TargetFrameBuffDefaults = {
	timers = true, highlight = true, sweeps = false, timerSize = 9, warning = 5,
	maxBuffs = 32, maxDebuffs = 16, bigdebuffs = false, ownDebuffSize = 21,
	debuffSize = 21, ownBuffSize = 21, onlymine = false,
	buffsPerRow = 0, debuffsPerRow = 0, spacing = -1,
	buffOffsetX = 0, buffOffsetY = 0, debuffOffsetX = 0, debuffOffsetY = 0
};

local NUMBER_OPTIONS = {
	size = {"timerSize", 6, 20, "Timer font size"},
	warning = {"warning", 0, 30, "Warning threshold (seconds)"},
	buffs = {"maxBuffs", 0, 32, "Max buffs shown"},
	debuffs = {"maxDebuffs", 0, 16, "Max debuffs shown"},
	owndebuffsize = {"ownDebuffSize", 17, 27, "My debuff size (px)"},
	debuffsize = {"debuffSize", 17, 27, "Base debuff size (px)"},
	ownbuffsize = {"ownBuffSize", 17, 27, "My buff size (px)"},
	buffsperrow = {"buffsPerRow", 0, 32, "Buffs per row (0 = default)"},
	debuffsperrow = {"debuffsPerRow", 0, 16, "Debuffs per row (0 = default)"},
	spacing = {"spacing", -1, 12, "Icon spacing (-1 = default)"}
};

local function RefreshAuras()
	if (TargetFrameBuff_Update and TargetFrameBuff1) then
		TargetFrameBuff_Update();
	end
end

local function Print(message)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffd100TargetFrameBuff:|r "..message);
end

local function Validate()
	if (type(TargetFrameBuffDB) ~= "table") then TargetFrameBuffDB = {}; end
	for key, value in pairs(TargetFrameBuffDefaults) do
		if (type(TargetFrameBuffDB[key]) ~= type(value)) then TargetFrameBuffDB[key] = value; end
	end
	for _, option in pairs(NUMBER_OPTIONS) do
		local key, min, max = unpack(option);
		local value = TargetFrameBuffDB[key];
		if (value ~= value or value < min or value > max) then
			TargetFrameBuffDB[key] = TargetFrameBuffDefaults[key];
		elseif (key == "maxBuffs" or key == "maxDebuffs") then
			TargetFrameBuffDB[key] = math.floor(value);
		elseif (key ~= "timerSize" and key ~= "warning") then
			TargetFrameBuffDB[key] = math.floor(value + 0.5);
		end
	end
	for _, key in ipairs(POSITION_KEYS) do
		local offset = TargetFrameBuffDB[key];
		if (offset - offset ~= 0) then TargetFrameBuffDB[key] = 0; end
	end
end

local panel;
local function CreateOptions()
	if (panel or not InterfaceOptions_AddCategory) then return; end
	panel = CreateFrame("Frame", "TargetFrameBuffOptions", UIParent);
	panel.name = "TargetFrameBuff";
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge");
	title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16);
	title:SetText("TargetFrameBuff");
	local note = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
	note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12);
	note:SetText("ClassicAPI features. Sweeps work best with ClassicAPI 1.17.11 or newer.");
	local checks = {};
	local labels = {"Show countdown text", "Highlight enemy buffs you can remove", "Show cooldown sweeps", "Make my debuffs stand out", "Show only my debuffs"};
	local keys = {"timers", "highlight", "sweeps", "bigdebuffs", "onlymine"};
	for i = 1, table.getn(keys) do
		local check = CreateFrame("CheckButton", "TargetFrameBuffOption"..i, panel, "UICheckButtonTemplate");
		check:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -65 - (i - 1) * 28);
		check.key = keys[i];
		getglobal(check:GetName().."Text"):SetText(labels[i]);
		check:SetScript("OnClick", function()
			TargetFrameBuffDB[this.key] = this:GetChecked() and true or false;
			RefreshAuras();
		end);
		checks[i] = check;
	end
	local sliders = {};
	local commands = {"size", "warning", "buffs", "debuffs", "owndebuffsize",
		"debuffsize", "ownbuffsize", "buffsperrow", "debuffsperrow", "spacing"};
	for i, command in ipairs(commands) do
		local key, min, max, label = unpack(NUMBER_OPTIONS[command]);
		local slider = CreateFrame("Slider", "TargetFrameBuffSlider"..i, panel, "OptionsSliderTemplate");
		slider:SetPoint("TOPLEFT", panel, "TOPLEFT", i <= 5 and 22 or 270, -226 - math.mod(i - 1, 5) * 46);
		slider:SetWidth(212);
		slider:SetMinMaxValues(min, max);
		slider:SetValueStep(1);
		slider.key = key;
		slider.label = label;
		getglobal(slider:GetName().."Low"):SetText(min);
		getglobal(slider:GetName().."High"):SetText(max);
		slider:SetScript("OnValueChanged", function()
			local value = math.floor(this:GetValue() + 0.5);
			if (TargetFrameBuffDB[this.key] == value) then return; end
			TargetFrameBuffDB[this.key] = value;
			getglobal(this:GetName().."Text"):SetText(this.label..": "..value);
			RefreshAuras();
		end);
		sliders[i] = slider;
	end
	local testButton = CreateFrame("Button", "TargetFrameBuffTestButton", panel, "UIPanelButtonTemplate");
	testButton:SetWidth(180);
	testButton:SetHeight(22);
	testButton:SetPoint("TOPLEFT", panel, "TOPLEFT", 22, -466);
	testButton:SetText("Toggle test auras");
	testButton:SetScript("OnClick", function()
		TargetFrameBuff_SetTest(not TargetFrameBuff_IsTest());
	end);
	local saved = {};
	local function Sync()
		for i = 1, table.getn(checks) do checks[i]:SetChecked(TargetFrameBuffDB[checks[i].key]); end
		for i = 1, table.getn(sliders) do
			sliders[i]:SetValue(TargetFrameBuffDB[sliders[i].key]);
			getglobal(sliders[i]:GetName().."Text"):SetText(sliders[i].label..": "..TargetFrameBuffDB[sliders[i].key]);
		end
	end
	panel.refresh = function()
		for key in pairs(TargetFrameBuffDefaults) do saved[key] = TargetFrameBuffDB[key]; end
		Sync();
	end;
	panel.cancel = function()
		for key, value in pairs(saved) do TargetFrameBuffDB[key] = value; end
		Sync();
		RefreshAuras();
	end;
	panel.default = function()
		for key, value in pairs(TargetFrameBuffDefaults) do TargetFrameBuffDB[key] = value; end
		Sync();
		RefreshAuras();
	end;
	InterfaceOptions_AddCategory(panel);
end

SLASH_TARGETFRAMEBUFF1 = "/tfb";
SlashCmdList["TARGETFRAMEBUFF"] = function(message)
	Validate();
	local _, _, command, value = string.find(string.lower(message or ""), "^%s*(%S*)%s*(.-)%s*$");
	if (type(TargetFrameBuffDefaults[command]) == "boolean") then
		if (value == "on") then TargetFrameBuffDB[command] = true;
		elseif (value == "off") then TargetFrameBuffDB[command] = false;
		elseif (value == "") then TargetFrameBuffDB[command] = not TargetFrameBuffDB[command];
		else Print("Use on or off."); return; end
		Print(command..": "..(TargetFrameBuffDB[command] and "on" or "off"));
	elseif (NUMBER_OPTIONS[command]) then
		local number = tonumber(value);
		local key, min, max = unpack(NUMBER_OPTIONS[command]);
		if (not number or number ~= number or number < min or number > max) then
			Print("Choose a number from "..min.." to "..max.."."); return;
		end
		TargetFrameBuffDB[key] = math.floor(number + 0.5);
		Print(command..": "..TargetFrameBuffDB[key]);
	elseif (command == "test") then
		local _, _, buffs, debuffs = string.find(value, "^(%d+)%s*(%d*)$");
		local on;
		if (value == "off") then on = false;
		elseif (value == "" ) then on = not TargetFrameBuff_IsTest();
		elseif (value == "on" or buffs) then on = true;
		else Print("Use /tfb test [on or off] or /tfb test <buffs> <debuffs>."); return; end
		local _, nb, nd = TargetFrameBuff_SetTest(on, tonumber(buffs), tonumber(debuffs));
		Print("test auras: "..(on and ("on ("..nb.." buffs, "..nd.." debuffs). Needs a target; /tfb test turns it off.") or "off"));
		return;
	elseif (command == "reset") then
		TargetFrameBuffDB = nil;
		Validate();
	elseif (command == "resetpositions") then
		for _, key in ipairs(POSITION_KEYS) do TargetFrameBuffDB[key] = 0; end
		Print("Buff and debuff positions reset.");
	elseif (command == "" and InterfaceOptionsFrame_OpenToCategory) then
		CreateOptions();
		InterfaceOptionsFrame_OpenToCategory(panel);
	else
		Print("/tfb timers, highlight, sweeps, bigdebuffs or onlymine [on or off], /tfb size 6-20, /tfb warning 0-30, /tfb buffs 0-32, /tfb debuffs 0-16");
		Print("/tfb debuffsize 17-27, /tfb owndebuffsize 17-27, /tfb ownbuffsize 17-27");
		Print("/tfb buffsperrow 0-32, /tfb debuffsperrow 0-16 (0 = default), /tfb spacing -1 to 12 (-1 = default)");
		Print("/tfb test [buffs debuffs], /tfb resetpositions, /tfb reset");
		return;
	end
	RefreshAuras();
end;

local loader = CreateFrame("Frame");
loader:RegisterEvent("ADDON_LOADED");
loader:SetScript("OnEvent", function()
	if (arg1 == "TargetFrameBuff") then
		Validate();
		CreateOptions();
		RefreshAuras();
		this:UnregisterEvent("ADDON_LOADED");
	end
end);
