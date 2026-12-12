-- The look of Spamurai's own controls: the game's own, or pfUI's when pfUI
-- is installed and the player has not turned that off. Only Spamurai's own
-- controls are touched; pfUI's own frames and settings are left alone.
local S = Spamurai;
local SK = {};
S.Skin = SK;
SK.colors = { background = { .071,.071,.071 }, panel = { .141,.129,.118 }, gold = { .85,.67,.33 }, text = { .914,.878,.816 } };

function SK.Panel(parent, x, y, width, height)
	local texture = parent:CreateTexture(nil, "BACKGROUND");
	texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); texture:SetWidth(width); texture:SetHeight(height);
	texture:SetTexture(.141,.129,.118,1); return texture;
end

function SK.Flat(button)
	button:SetNormalTexture(""); button:SetPushedTexture("");
	button:SetDisabledTexture("");
	button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 });
	button:SetBackdropColor(.141,.129,.118,1); button:SetBackdropBorderColor(.32,.26,.17,1);
	local text = button:GetFontString();
	if text then text:SetTextColor(.914,.878,.816); end
end

-- Skin the native slider, keeping its range, wheel and drag handlers intact.
-- A 16px hit area stays easy to grab even though the visible thumb is slimmer.
function SK.Scrollbar(scroll)
	local name = scroll:GetName();
	local bar = name and getglobal(name .. "ScrollBar");
	if not bar or bar.spamuraiStyled then return; end
	bar.spamuraiStyled = true;
	bar:SetWidth(16);
	bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 });
	bar:SetBackdropColor(.045,.045,.045,1);
	bar:SetBackdropBorderColor(.36,.30,.21,1);
	local thumb = bar:GetThumbTexture();
	if thumb then
		thumb:SetTexture("Interface\\Buttons\\WHITE8X8");
		thumb:SetVertexColor(.85,.67,.33,1);
		thumb:SetWidth(12); thumb:SetHeight(26);
	end
	for i, suffix in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
		local button = getglobal(bar:GetName() .. suffix);
		if button then
			SK.Flat(button);
			button:SetWidth(16); button:SetHeight(16);
			button:ClearAllPoints();
			if i == 1 then button:SetPoint("BOTTOM",bar,"TOP",0,1);
			else button:SetPoint("TOP",bar,"BOTTOM",0,-1); end
			local label = button:CreateFontString(nil,"OVERLAY","GameFontNormal");
			label:SetPoint("CENTER",button,"CENTER",0,i == 1 and -2 or 1);
			label:SetText(i == 1 and "^" or "v"); label:SetTextColor(.85,.67,.33);
		end
	end
end

function SK.Selected(button, selected)
	if selected then button:SetBackdropColor(.28,.20,.11,1); button:GetFontString():SetTextColor(.85,.67,.33);
	else button:SetBackdropColor(.141,.129,.118,1); button:GetFontString():SetTextColor(.914,.878,.816); end
end

local function api(name)
	if pfUI and type(pfUI.api) == "table" and type(pfUI.api[name]) == "function" then
		return pfUI.api[name];
	end
	return nil;
end

-- true when pfUI is there and offers its skinning functions
function SK.Present()
	return api("SkinButton") ~= nil;
end

-- true when Spamurai's controls should get pfUI's look
function SK.HasPFUI()
	return SK.Present() and S.Setting("ui.pfuiLook") ~= false;
end

-- A tooltip that stays attached when pfUI redoes the control afterwards.
function SK.Tooltip(widget, text)
	widget.spamuraiTooltip = text;
	widget:SetScript("OnEnter", function()
		if not text then return; end
		GameTooltip:SetOwner(this, "ANCHOR_TOP");
		GameTooltip:SetText(text, 1, 1, 1, 1, 1);
		GameTooltip:Show();
	end);
	widget:SetScript("OnLeave", function() GameTooltip:Hide(); end);
end

local function retooltip(widget)
	if widget.spamuraiTooltip then SK.Tooltip(widget, widget.spamuraiTooltip); end
end

function SK.Button(button)
	SK.Flat(button);
	local skin = api("SkinButton");
	if skin and SK.HasPFUI() then
		skin(button);
		retooltip(button);
	end
end

function SK.Checkbox(box)
	local skin = api("SkinCheckbox");
	if skin and SK.HasPFUI() then
		skin(box, 18);
		retooltip(box);
	end
	local text = getglobal(box:GetName() .. "Text");
	if text then text:ClearAllPoints(); text:SetPoint("LEFT",box,"RIGHT",6,0); text:SetJustifyH("LEFT"); end
end

function SK.Slider(slider)
	local skin = api("SkinSlider");
	if skin and SK.HasPFUI() then skin(slider); end
end

function SK.DropDown(menu)
	local skin = api("SkinDropDown");
	if skin and SK.HasPFUI() then
		-- the last argument keeps pfUI from widening the menu to its longest name
		skin(menu, nil, nil, nil, true);
		retooltip(menu);
	end
end

function SK.EditBox(box)
	local strip, backdrop = api("StripTextures"), api("CreateBackdrop");
	if strip and backdrop and SK.HasPFUI() then
		strip(box, nil, "BACKGROUND");
		backdrop(box, nil, true);
	end
end

function SK.Tab(tab)
	SK.Flat(tab);
	local skin = api("SkinTab");
	if skin and SK.HasPFUI() then skin(tab, true); end
end

-- The main window. Returns true when pfUI drew its own background.
function SK.Window(frame)
	local backdrop = api("CreateBackdrop");
	if backdrop and SK.HasPFUI() then
		if frame:GetBackdrop() then frame:SetBackdrop(nil); end
		backdrop(frame);
		if frame.backdrop then frame.backdrop:SetBackdropColor(0, 0, 0, 0.9); end
		return true;
	end
	return false;
end

-- Called once the window and its controls exist.
function SK.All()
	local B = S.Build;
	for i = 1, table.getn(B.controls) do
		local widget = B.controls[i];
		if widget.spamuraiKind == "check" then SK.Checkbox(widget);
		elseif widget.spamuraiKind == "slider" then SK.Slider(widget);
		elseif widget.spamuraiKind == "dropdown" then SK.DropDown(widget);
		elseif widget.spamuraiKind == "edit" then SK.EditBox(widget); end
	end
	for i = 1, table.getn(B.buttons) do SK.Button(B.buttons[i]); end
	for key, tab in pairs(S.UI.tabs or {}) do SK.Tab(tab); end
end
