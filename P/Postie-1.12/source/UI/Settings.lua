-- The Postie tab: the settings as checkboxes, a slider and the favorites list.
-- Every change takes effect at once and is saved with the rest of the account.
local P = Postie;
local S = {};
P.Settings = S;

local PANEL = "PostieSettingsFrame";
local ROWS = 4;
local ROW_HEIGHT = 18;
local ROW_TOP = 324;     -- top of the first favorites row, from the top of the panel

function S:Heading(name, text, x, y)
	local fs = self.panel:CreateFontString(name, "OVERLAY", "GameFontNormalSmall");
	fs:SetPoint("TOPLEFT", self.panel, "TOPLEFT", x, y);
	fs:SetJustifyH("LEFT");
	fs:SetText(text);
	fs:SetTextColor(1, 0.82, 0);
	return fs;
end

function S:Check(name, label, setting, x, y, tooltip)
	local cb = CreateFrame("CheckButton", name, self.panel, "UICheckButtonTemplate");
	cb:SetWidth(22);
	cb:SetHeight(22);
	cb:SetPoint("TOPLEFT", self.panel, "TOPLEFT", x, y);
	getglobal(name .. "Text"):SetText(label);
	cb.postieSetting = setting;
	cb:SetScript("OnClick", function()
		P.db.settings[cb.postieSetting] = this:GetChecked() and true or false;
	end);
	P.Skin.Tooltip(cb, tooltip);
	table.insert(self.checks, cb);
	return cb;
end

function S:Build()
	if self.built then return; end
	self.built = true;
	self.checks = {};
	self.rows = {};

	local panel = CreateFrame("Frame", PANEL, MailFrame);
	panel:SetWidth(384);
	panel:SetHeight(512);
	panel:SetPoint("TOPLEFT", MailFrame, "TOPLEFT", 0, 0);
	panel:Hide();
	self.panel = panel;

	self:Heading("PostieHeadingOpen", "Opening mail", 40, -76);
	self:Check("PostieSkipCOD", "Skip Cash on Delivery items", "skipCOD", 40, -90,
		"On: Postie never pays for an item.\nCash on Delivery mail is left for you to open by hand.");
	self:Check("PostieSkipAuction", "Leave auction house mail alone", "skipAuction", 40, -108,
		"On: mail from the auction house is not opened.");
	self:Check("PostieDeleteEmpty", "Delete emptied mails", "deleteEmpty", 40, -126,
		"On: a mail with nothing left in it is deleted.\nLetters are never deleted.");
	-- The sound for new mail, at the right of this section: Off, then one
	-- line per sound file.  Choosing a line plays it.  The lines start at
	-- 40 and the second, the longest, ends near 182 (Josef's screenshot of
	-- 2026-12-06).  The box you see is wider than where the frame is put:
	-- with the game's own look it is drawn from 14 to 108 units right of
	-- the frame's left edge (measured on that screenshot, where the frame
	-- stood at 262 and the box stuck 10 units out of the window), with
	-- pfUI's look from 15 to 113 (pfUI's SkinDropDown).  At 232 the box
	-- ends at 340 and 345: inside pfUI's background (354) and in line with
	-- the Reset settings button (344).
	self:Heading("PostieHeadingSound", "Mail sound", 232, -86);
	local sound = CreateFrame("Frame", "PostieSoundDropDown", panel, "UIDropDownMenuTemplate");
	UIDropDownMenu_Initialize(sound, function() S:FillSoundMenu(); end);
	UIDropDownMenu_SetWidth(78, sound);
	sound:SetPoint("TOPLEFT", panel, "TOPLEFT", 232, -104);
	UIDropDownMenu_JustifyText("LEFT", sound);
	P.Skin.Tooltip(sound, "The sound Postie plays when mail arrives.\nChoosing a sound plays it.");
	self.soundMenu = sound;

	self:Heading("PostieHeadingSpeed", "Speed", 40, -150);
	local slider = CreateFrame("Slider", "PostieDelaySlider", panel, "OptionsSliderTemplate");
	slider:SetWidth(180);
	slider:SetHeight(17);
	slider:SetPoint("TOPLEFT", panel, "TOPLEFT", 62, -178);
	slider:SetMinMaxValues(0.1, 3);
	slider:SetValueStep(0.1);
	getglobal("PostieDelaySliderText"):SetText("Pause between steps");
	getglobal("PostieDelaySliderLow"):SetText("0.1 s");
	getglobal("PostieDelaySliderHigh"):SetText("3 s");
	slider.tooltipText = "How long Postie waits between two mails.\nThe game refuses mail that is opened too fast.";
	slider:SetScript("OnValueChanged", function()
		-- one decimal: the slider's steps can come out as 0.70000001
		local value = tonumber(string.format("%.1f", this:GetValue())) or this:GetValue();
		P.db.settings.delay = value;
		getglobal("PostieDelayValue"):SetText(string.format("%.1f s", value));
	end);
	self.slider = slider;
	local value = panel:CreateFontString("PostieDelayValue", "OVERLAY", "GameFontHighlightSmall");
	value:SetPoint("LEFT", slider, "RIGHT", 14, 0);
	value:SetText("");

	self:Heading("PostieHeadingMenus", "Menus, sending and look", 40, -216);
	self:Check("PostieGuildOnline", "Guild menu: only members who are online", "guildOnlineOnly", 40, -230,
		"On: the Guild menu leaves out members who are offline.");
	self:Check("PostieFriendsOnline", "Friends menu: only friends who are online", "friendsOnlineOnly", 40, -248,
		"On: the Friends menu leaves out friends who are offline.");
	self:Check("PostieConfirmCOD", "Ask before sending an item Cash on Delivery", "confirmCOD", 40, -266,
		"On: Postie shows the amount and the name before the mail is sent.");
	local look = self:Check("PostiePFUILook", "Use pfUI's style for Postie's buttons and menus", "pfuiLook", 40, -284,
		"Off: Postie's buttons, menus and tick boxes keep the game's own style,\neven when pfUI is installed.\nTakes effect after /reload.\nThe tabs always follow the mailbox.");
	if not P.Skin.PFUIInstalled() then
		-- nothing to choose: pfUI is not there
		look:Disable();
		getglobal("PostiePFUILookText"):SetTextColor(0.5, 0.5, 0.5);
	end

	self:Heading("PostieHeadingFavorites", "Favorites", 40, -310);
	self.empty = panel:CreateFontString("PostieFavoritesEmpty", "OVERLAY", "GameFontNormalSmall");
	self.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", 48, -(ROW_TOP + 2));
	self.empty:SetText("");
	self.empty:SetTextColor(0.62, 0.62, 0.62);

	for i = 1, ROWS do
		-- Lua 5.0: functions made inside a loop share the loop variable, so
		-- give this row its own copy.
		local index = i;
		local top = -(ROW_TOP + (i - 1) * ROW_HEIGHT);
		local name = panel:CreateFontString("PostieFavName" .. i, "OVERLAY", "GameFontHighlightSmall");
		name:SetPoint("TOPLEFT", panel, "TOPLEFT", 48, top);
		name:SetWidth(160);
		name:SetHeight(ROW_HEIGHT - 2);
		name:SetJustifyH("LEFT");
		name:SetJustifyV("MIDDLE");
		name:SetText("");
		local remove = CreateFrame("Button", "PostieFavRemove" .. i, panel, "UIPanelButtonTemplate");
		remove:SetWidth(52);
		remove:SetHeight(16);
		remove:SetText("Remove");
		remove:SetPoint("LEFT", name, "RIGHT", 10, 0);
		remove:Hide();
		remove:SetScript("OnClick", function() S:RemoveRow(index); end);
		P.Skin.Tooltip(remove, "Remove this name from your favorites");
		table.insert(self.rows, { name = name, remove = remove, entry = nil });
	end

	local scroll = CreateFrame("ScrollFrame", "PostieFavScroll", panel, "FauxScrollFrameTemplate");
	scroll:SetWidth(300);
	scroll:SetHeight(ROWS * ROW_HEIGHT);
	scroll:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -34, -ROW_TOP);
	scroll:SetScript("OnVerticalScroll", function()
		FauxScrollFrame_OnVerticalScroll(ROW_HEIGHT, function() S:UpdateFavorites(); end);
	end);
	self.scroll = scroll;

	-- The row along the bottom: name field, Add, Reset.  The right edge stays
	-- clear of the mailbox border, and of the pfUI background, which ends at 354.
	local edit = CreateFrame("EditBox", "PostieFavEdit", panel, "InputBoxTemplate");
	edit:SetWidth(150);
	edit:SetHeight(24);
	edit:SetPoint("TOPLEFT", panel, "TOPLEFT", 44, -400);
	edit:SetMaxLetters(12);
	edit:SetAutoFocus(false);
	edit:SetText("");
	edit:SetScript("OnEnterPressed", function()
		S:AddFromBox();
		this:ClearFocus();
	end);
	edit:SetScript("OnEscapePressed", function()
		this:SetText("");
		this:ClearFocus();
	end);
	self.edit = edit;

	local add = CreateFrame("Button", "PostieFavAddButton", panel, "UIPanelButtonTemplate");
	add:SetWidth(50);
	add:SetHeight(22);
	add:SetText("Add");
	add:SetPoint("LEFT", edit, "RIGHT", 10, 0);
	add:SetScript("OnClick", function() S:AddFromBox(); end);
	P.Skin.Tooltip(add, "Add this name to your favorites.\nYou can also type /postie fav add <name>.");
	self.add = add;

	local reset = CreateFrame("Button", "PostieResetButton", panel, "UIPanelButtonTemplate");
	reset:SetWidth(104);
	reset:SetHeight(22);
	reset:SetText("Reset settings");
	reset:SetPoint("TOPLEFT", panel, "TOPLEFT", 240, -400);
	reset:SetScript("OnClick", function() StaticPopup_Show("POSTIE_RESET"); end);
	P.Skin.Tooltip(reset, "Put the checkboxes and the pause back to what they were.\nFavorites are kept.");
	self.reset = reset;

	StaticPopupDialogs["POSTIE_RESET"] = {
		text = "Put all Postie settings back to their defaults?\nYour favorites are kept.",
		button1 = TEXT(ACCEPT),
		button2 = TEXT(CANCEL),
		OnAccept = function()
			P.ResetSettings();
			P.Settings:Refresh();
			P.Print("Settings are back to their defaults.");
		end,
		timeout = 0,
		whileDead = 1,
		hideOnEscape = 1,
	};
end

function S:Skin()
	if self.skinned then return; end
	self.skinned = true;
	for _, cb in ipairs(self.checks) do P.Skin.Checkbox(cb); end
	P.Skin.Slider(self.slider);
	P.Skin.EditBox(self.edit);
	P.Skin.DropDown(self.soundMenu);
	P.Skin.Button(self.add);
	P.Skin.Button(self.reset);
	for _, row in ipairs(self.rows) do P.Skin.Button(row.remove); end
end

function S:Show()
	self:Build();
	self:Refresh();
	if P.Skin.IsMailboxSkinned() then self:Skin(); end
	self.panel:Show();
end

function S:Hide()
	if self.panel then self.panel:Hide(); end
end

-- The lines of the sound menu.  The game asks for them every time it opens.
function S:FillSoundMenu()
	local level = UIDROPDOWNMENU_MENU_LEVEL;
	local settings = P.db.settings;
	local info = {};
	info.text = "Off";
	info.checked = not settings.soundOn;
	info.func = function() S:SetSound(nil); end;
	UIDropDownMenu_AddButton(info, level);
	for _, file in ipairs(P.Sound.FILES) do
		-- Lua 5.0: a function made in a loop shares the loop variable, so
		-- give this line its own copy.
		local name = file;
		info = {};
		info.text = P.Sound.Label(name);
		info.checked = settings.soundOn and settings.sound == name;
		info.func = function() S:SetSound(name); end;
		UIDropDownMenu_AddButton(info, level);
	end
end

-- Chooses the sound for new mail (nil turns it off), shows the choice and
-- plays the sound, so that you hear what you chose.
function S:SetSound(file)
	P.db.settings.soundOn = file ~= nil;
	if file then P.db.settings.sound = file; end
	self:ShowSound();
	if file then P.Sound.Play(file); end
end

-- The name of the chosen sound on the closed menu.
function S:ShowSound()
	if not self.soundMenu then return; end
	local settings = P.db.settings;
	local text = "Off";
	if settings.soundOn then text = P.Sound.Label(settings.sound); end
	UIDropDownMenu_SetText(text, self.soundMenu);
end

-- Makes the controls show the settings as they are now.
function S:Refresh()
	if not self.built then return; end
	for _, cb in ipairs(self.checks) do
		if P.db.settings[cb.postieSetting] then cb:SetChecked(1); else cb:SetChecked(nil); end
	end
	self.slider:SetValue(P.db.settings.delay or P.defaults.delay);
	self:ShowSound();
	self:UpdateFavorites();
end

function S:UpdateFavorites()
	if not self.built then return; end
	local favorites = P.Favorites();
	FauxScrollFrame_Update(self.scroll, table.getn(favorites), ROWS, ROW_HEIGHT);
	local offset = 0;
	if self.scroll:IsVisible() then offset = FauxScrollFrame_GetOffset(self.scroll) or 0; end
	for i, row in ipairs(self.rows) do
		local entry = favorites[i + offset];
		row.entry = entry;
		if entry then
			row.name:SetText(entry);
			row.remove:Show();
		else
			row.name:SetText("");
			row.remove:Hide();
		end
	end
	if table.getn(favorites) == 0 then
		self.empty:SetText("No favorites yet. Type a name below and press Add.");
	else
		self.empty:SetText("");
	end
end

function S:RemoveRow(index)
	local row = self.rows[index];
	if not row or not row.entry then return; end
	local ok, message = P.RemoveFavorite(row.entry);
	P.Print(message);
	self:UpdateFavorites();
end

function S:AddFromBox()
	local ok, message = P.AddFavorite(self.edit:GetText());
	P.Print(message);
	if ok then self.edit:SetText(""); end
	self:UpdateFavorites();
end
