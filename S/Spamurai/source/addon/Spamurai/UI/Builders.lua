-- Makers for the controls of the window. A control that belongs to a setting
-- knows the setting's path ("filter.enabled") and shows the value as it is.
-- A change goes through S.SetSetting, which keeps it inside its limits.
local S = Spamurai;
local U = S.Util;
local B = {};
S.Build = B;

B.controls = {};
B.buttons = {};

local counter = 0;
function B.Name(kind)
	counter = counter + 1;
	return "Spamurai" .. kind .. counter;
end

-- A line of text without a fixed place; the caller anchors it.
function B.Text(parent, template, text, width, height)
	local fs = parent:CreateFontString(B.Name("Text"), "OVERLAY", template or "GameFontNormalSmall");
	if width then fs:SetWidth(width); end
	if height then fs:SetHeight(height); end
	fs:SetText(text or "");
	return fs;
end

function B.Heading(parent, text, x, y, width)
	local fs = B.Text(parent, "GameFontNormal", text, width, 18);
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	fs:SetJustifyH("LEFT");
	fs:SetJustifyV("MIDDLE");
	fs:SetTextColor(1, 0.82, 0);
	return fs;
end

function B.Label(parent, text, x, y, width, height)
	local fs = B.Text(parent, "GameFontHighlightSmall", text, width, height or 20);
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	fs:SetJustifyH("LEFT");
	fs:SetJustifyV("MIDDLE");
	return fs;
end

-- Lines of explanation: grey, wrapped, as high as the text needs.
function B.Note(parent, text, x, y, width)
	local perLine = math.floor(width / 6.2);
	local lines = 0;
	for piece in string.gfind(text, "[^\n]+") do
		lines = lines + math.max(1, math.ceil(string.len(piece) / perLine));
	end
	local fs = B.Text(parent, "GameFontHighlightSmall", text, width, lines * 13 + 4);
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	fs:SetJustifyH("LEFT");
	fs:SetJustifyV("TOP");
	fs:SetTextColor(0.72, 0.72, 0.72);
	return fs;
end

local function changed(path)
	S.SetSetting(path, this:GetChecked() and true or false);
	S.ApplySetting(path);
end

-- A tick box for a true/false setting. y is its top edge.
function B.Check(parent, x, y, path, label, tooltip, textWidth)
	local name = B.Name("Check");
	local box = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate");
	box:SetWidth(22);
	box:SetHeight(22);
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	local text = getglobal(name .. "Text");
	text:SetText(label);
	text:ClearAllPoints(); text:SetPoint("LEFT", box, "RIGHT", 6, 0); text:SetJustifyH("LEFT");
	text:SetWidth(textWidth or 330);
	text:SetHeight(22);
	text:SetJustifyV("MIDDLE");
	box.path = path;
	box.spamuraiKind = "check";
	box:SetScript("OnClick", function() changed(path); end);
	function box.spamuraiRefresh()
		if S.Setting(box.path) then box:SetChecked(1); else box:SetChecked(nil); end
	end
	box.spamuraiRefresh();
	S.Skin.Tooltip(box, tooltip);
	table.insert(B.controls, box);
	return box;
end

-- A tick box that is not a saved setting: get() says whether it is on,
-- set(on) is called when the player ticks it.
function B.Switch(parent, x, y, label, tooltip, get, set, textWidth)
	local name = B.Name("Check");
	local box = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate");
	box:SetWidth(22);
	box:SetHeight(22);
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	local text = getglobal(name .. "Text");
	text:SetText(label);
	text:ClearAllPoints(); text:SetPoint("LEFT", box, "RIGHT", 6, 0); text:SetJustifyH("LEFT");
	text:SetWidth(textWidth or 330);
	text:SetHeight(22);
	text:SetJustifyV("MIDDLE");
	box.spamuraiKind = "check";
	box:SetScript("OnClick", function() set(this:GetChecked() and true or false); end);
	function box.spamuraiRefresh()
		if get() then box:SetChecked(1); else box:SetChecked(nil); end
	end
	box.spamuraiRefresh();
	S.Skin.Tooltip(box, tooltip);
	table.insert(B.controls, box);
	return box;
end

-- A slider for a numbered setting, with its name on the left and its value
-- on the right. format turns the number into text, for example "%d s".
function B.Slider(parent, x, y, labelWidth, path, label, range, step, format, tooltip)
	B.Label(parent, label, x, y - 1, labelWidth, 20);
	local name = B.Name("Slider");
	local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate");
	slider:SetWidth(130);
	slider:SetHeight(17);
	slider:SetPoint("TOPLEFT", parent, "TOPLEFT", x + labelWidth, y - 1);
	slider:SetMinMaxValues(range[1], range[2]);
	slider:SetValueStep(step);
	getglobal(name .. "Text"):SetText("");
	getglobal(name .. "Low"):SetText(string.format(format, range[1]));
	getglobal(name .. "High"):SetText(string.format(format, range[2]));
	slider.path = path;
	slider.spamuraiKind = "slider";
	local valueText = parent:CreateFontString(name .. "Value", "OVERLAY", "GameFontHighlightSmall");
	valueText:SetPoint("LEFT", slider, "RIGHT", 10, 0);
	valueText:SetWidth(56);
	valueText:SetHeight(20);
	valueText:SetJustifyH("LEFT");
	valueText:SetJustifyV("MIDDLE");
	slider:SetScript("OnValueChanged", function()
		local value = U.snap(this:GetValue(), range[1], step);
		valueText:SetText(string.format(format, value));
		if this.spamuraiSilent then return; end
		S.SetSetting(this.path, value);
		if this.path=="ui.windowScale" then this.spamuraiPendingScale=true;
		else S.ApplySetting(this.path); end
	end);
	if path=="ui.windowScale" then
		slider:SetScript("OnMouseUp",function()
			if slider.spamuraiPendingScale then
				slider.spamuraiPendingScale=nil; S.ApplySetting(path);
			end
		end);
	end
	function slider.spamuraiRefresh()
		slider.spamuraiSilent = true;
		slider:SetValue(S.Setting(path) or range[1]);
		slider.spamuraiSilent = false;
	end
	slider.spamuraiRefresh();
	S.Skin.Tooltip(slider, tooltip);
	table.insert(B.controls, slider);
	return slider;
end

function B.ShowDropDown(menu)
	local label = "";
	for i = 1, table.getn(menu.items or {}) do
		if menu.items[i][1] == menu.spamuraiValue then label = menu.items[i][2]; end
	end
	UIDropDownMenu_SetText(label, menu);
end

function B.FillDropDown(menu)
	local level = UIDROPDOWNMENU_MENU_LEVEL;
	local items = menu.items or {};
	for i = 1, table.getn(items) do
		local item = items[i];
		local info = {};
		info.text = item[2];
		info.arg1 = item[1];
		info.checked = (item[1] == menu.spamuraiValue) or nil;
		info.func = function(value)
			-- this client hands the value to the function; some builds leave it on the button
			if value == nil and this and this.arg1 ~= nil then value = this.arg1; end
			menu.spamuraiValue = value;
			B.ShowDropDown(menu);
			if menu.spamuraiOnPick then menu.spamuraiOnPick(value); end
		end;
		UIDropDownMenu_AddButton(info, level);
	end
end

-- A menu of choices. The caller sets spamuraiValue and spamuraiOnPick.
function B.DropDownAction(parent, x, y, width, items, tooltip)
	local menu = CreateFrame("Frame", B.Name("DropDown"), parent, "UIDropDownMenuTemplate");
	menu:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	menu.items = items;
	menu.spamuraiValue = nil;
	menu.spamuraiKind = "dropdown";
	UIDropDownMenu_Initialize(menu, function() B.FillDropDown(menu); end);
	UIDropDownMenu_SetWidth(width, menu);
	UIDropDownMenu_JustifyText("LEFT", menu);
	S.Skin.Tooltip(menu, tooltip);
	return menu;
end

-- A menu for a setting that has one of a fixed set of values.
function B.DropDownSetting(parent, x, y, width, path, items, tooltip)
	local menu = B.DropDownAction(parent, x, y, width, items, tooltip);
	menu.path = path;
	menu.spamuraiOnPick = function(value)
		S.SetSetting(menu.path, value);
		S.ApplySetting(menu.path);
	end;
	function menu.spamuraiRefresh()
		menu.spamuraiValue = S.Setting(menu.path);
		B.ShowDropDown(menu);
	end
	menu.spamuraiRefresh();
	table.insert(B.controls, menu);
	return menu;
end

function B.EditBox(parent, x, y, width, height, maxLetters)
	local box = CreateFrame("EditBox", B.Name("Edit"), parent, "InputBoxTemplate");
	box:SetWidth(width);
	box:SetHeight(height);
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	box:SetMaxLetters(maxLetters or 0);
	box:SetAutoFocus(false);
	box:SetText("");
	box:SetFontObject("GameFontHighlightSmall");
	box:SetScript("OnEscapePressed", function() this:ClearFocus(); end);
	box.spamuraiKind = "edit";
	table.insert(B.controls, box);
	return box;
end

function B.Button(parent, x, y, width, height, label, onClick, tooltip)
	local button = CreateFrame("Button", B.Name("Button"), parent, "UIPanelButtonTemplate");
	button:SetWidth(width);
	button:SetHeight(height);
	button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	button:SetText(label);
	button:SetScript("OnClick", onClick);
	if tooltip then S.Skin.Tooltip(button, tooltip); end
	table.insert(B.buttons, button);
	return button;
end

-- A list of rows beside a scroll bar. The rows are made once; Update fills
-- them. onClick(index) gets the number of the row in the whole list.
--
-- The scroll frame is the game's own FauxScrollFrameTemplate, used the way
-- the game's own lists use it (FrameXML 1.12): the scroll bar's value is the
-- place of the first row in pixels, the frame is told that place in
-- OnVerticalScroll, and the first row shown is the place divided by the
-- height of a row. The wheel is the template's: it moves the bar by half
-- the bar's height, and that comes back through OnVerticalScroll.
--
-- The rows lie next to the scroll frame, not inside it: the template hides
-- the scroll frame whenever everything fits on one page.
function B.List(parent, x, y, width, rows, rowHeight)
	local name = B.Name("List");
	-- Width includes the native template's external bar: 6 px gap +
	-- 16 px slider. Keep that space inside the caller's column.
	local contentWidth = width - 24;
	local list = {
		rows = {}, visible = rows, rowHeight = rowHeight,
		count = 0, offset = 0, selected = nil, fill = nil, onClick = nil, onFill = nil,
	};
	local scroll = CreateFrame("ScrollFrame", name, parent, "FauxScrollFrameTemplate");
	scroll:SetWidth(contentWidth);
	scroll:SetHeight(rows * rowHeight);
	scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y);
	list.scroll = scroll;
	list.scrollbar = getglobal(name .. "ScrollBar");
	S.Skin.Scrollbar(scroll);

	-- The last place the bar can stand: from there on the last page is full.
	local function limit()
		local beyond = list.count - list.visible;
		if beyond < 0 then beyond = 0; end
		return beyond * rowHeight;
	end

	-- The first row for the place the bar stands on, rounded as the game's
	-- own FauxScrollFrame_OnVerticalScroll rounds. A bar that stands beyond
	-- the end, because the list has become shorter, is brought back.
	local function place()
		local bar = list.scrollbar;
		local value = 0;
		if bar and scroll:IsVisible() then value = bar:GetValue() or 0; end
		local max = limit();
		if value > max then
			value = max;
			bar:SetValue(value);
		end
		if value < 0 then value = 0; end
		list.offset = math.floor((value / rowHeight) + 0.5);
	end

	-- Fills the rows for the first row that is set.
	local function draw()
		local fill = list.fill or function() end;
		for i = 1, rows do
			local row = list.rows[i];
			local index = i + list.offset;
			row.index = nil;
			if index <= list.count then
				row:Show();
				row.text:SetTextColor(1, 1, 1);
				fill(row, index);
				if list.onFill then list.onFill(row, index); end
				if list.selected == index then
					row.mark:Show();
					row.text:SetTextColor(1, 0.82, 0);
				else
					row.mark:Hide();
				end
			else
				row:Hide();
			end
		end
	end

	-- The game tells the frame where it stands, in pixels from the first
	-- row. It is an absolute place: a dragged thumb, an arrow button, the
	-- wheel and the game's own helpers all come through here.
	scroll:SetScript("OnVerticalScroll", function()
		list:ScrollTo(arg1);
	end);

	-- The wheel reaches a frame only when it is switched on for it. If the
	-- template brought no handler for it, the list moves the bar itself.
	if type(scroll.EnableMouseWheel) == "function" then
		pcall(scroll.EnableMouseWheel, scroll, true);
	end
	if not scroll:GetScript("OnMouseWheel") then
		scroll:SetScript("OnMouseWheel", function() list:Wheel(arg1); end);
	end

	for i = 1, rows do
		local rowName = B.Name("Row");
		local row = CreateFrame("Button", rowName, parent);
		row:SetWidth(contentWidth);
		row:SetHeight(rowHeight);
		row:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -((i - 1) * rowHeight));
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight");
		local mark = row:CreateTexture(rowName .. "Mark", "BACKGROUND");
		mark:SetAllPoints();
		mark:SetTexture(0.25, 0.5, 0.9, 0.6);
		mark:Hide();
		row.mark = mark;
		row.text = row:CreateFontString(rowName .. "Text", "OVERLAY", "GameFontHighlightSmall");
		row.text:SetPoint("LEFT", row, "LEFT", 5, 0);
		row.text:SetWidth(contentWidth - 74);
		row.text:SetHeight(rowHeight);
		row.text:SetJustifyH("LEFT");
		row.text:SetJustifyV("MIDDLE");
		row.right = row:CreateFontString(rowName .. "Right", "OVERLAY", "GameFontHighlightSmall");
		row.right:SetPoint("RIGHT", row, "RIGHT", -5, 0);
		row.right:SetWidth(60);
		row.right:SetHeight(rowHeight);
		row.right:SetJustifyH("RIGHT");
		row.right:SetJustifyV("MIDDLE");
		row.listIndex = i;
		row:SetScript("OnClick", function() list:Click(this.listIndex); end);
		table.insert(list.rows, row);
	end

	-- count rows in all; fill(row, index) fills the row for entry index
	function list:Update(count, fill)
		self.count, self.fill = count, fill;
		FauxScrollFrame_Update(self.scroll, count, self.visible, self.rowHeight);
		place();
		draw();
	end

	-- Puts the list at a place in pixels from the first row, kept inside
	-- the list. The bar gets the place first, as the game's template does;
	-- that may come straight back through OnVerticalScroll. The refresh
	-- after it is what the game's own lists do in their handler: it fills
	-- the rows and lets FauxScrollFrame_Update keep the arrow buttons right.
	function list:ScrollTo(pixels)
		local value = tonumber(pixels) or 0;
		local max = limit();
		if value < 0 then value = 0; end
		if value > max then value = max; end
		local bar = self.scrollbar;
		if bar and bar:GetValue() ~= value then bar:SetValue(value); end
		self:Refresh();
	end

	-- One notch of the wheel is half the bar's height, as in the template.
	-- A positive number is a notch up, towards the first rows.
	function list:Wheel(notches)
		local bar = self.scrollbar;
		local step = self.rowHeight;
		if bar then
			step = bar:GetHeight() / 2;
			if step < self.rowHeight then step = self.rowHeight; end
		end
		local value = 0;
		if bar then value = bar:GetValue() or 0; end
		if (tonumber(notches) or 0) > 0 then
			value = value - step;
		else
			value = value + step;
		end
		self:ScrollTo(value);
	end

	function list:Refresh()
		self:Update(self.count, self.fill or function() end);
	end

	function list:Select(index)
		if index == nil or index < 1 or index > self.count then
			self.selected = nil;
		else
			self.selected = index;
		end
		self:Refresh();
	end

	function list:Click(localIndex)
		local index = localIndex + self.offset;
		if index > self.count then return; end
		self.selected = index;
		if self.onClick then self.onClick(index); end
		self:Refresh();
	end

	-- shows the end of the list, where the newest messages are
	function list:ScrollToEnd()
		self:ScrollTo(limit());
	end

	return list;
end

-- Switches a drop-down menu on or off the way the game's own frames do it
-- (FrameXML 1.12 has no helper for this): the menu's button is what opens
-- it, so that is what is switched, and the text is greyed meanwhile. The
-- colour the text had comes back when the menu is switched on again.
function B.DropDownEnabled(menu, enabled)
	local name = menu:GetName();
	local button = getglobal(name .. "Button");
	local text = getglobal(name .. "Text");
	local grey = GRAY_FONT_COLOR or { r = 0.5, g = 0.5, b = 0.5 };
	local normal = NORMAL_FONT_COLOR or { r = 1, g = 1, b = 1 };
	if enabled then
		if button then button:Enable(); end
		if text then
			local colour = menu.spamuraiTextColour or { normal.r, normal.g, normal.b, 1 };
			text:SetVertexColor(colour[1], colour[2], colour[3], colour[4] or 1);
		end
	else
		if button then button:Disable(); end
		if text then
			if not menu.spamuraiTextColour and text.GetVertexColor then
				local r, g, b, a = text:GetVertexColor();
				menu.spamuraiTextColour = { r, g, b, a };
			end
			text:SetVertexColor(grey.r, grey.g, grey.b, 1);
		end
	end
end

-- Makes every control that shows this setting (or all of them) show its
-- current value, without counting that as a change made by the player.
function B.Refresh(path)
	for i = 1, table.getn(B.controls) do
		local widget = B.controls[i];
		if widget.spamuraiRefresh and (not path or not widget.path or widget.path == path) then
			widget.spamuraiRefresh();
		end
	end
end

function B.Truncate(text, max)
	return U.truncate(text, max);
end
