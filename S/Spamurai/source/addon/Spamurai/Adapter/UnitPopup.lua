-- "View Spamurai history" in the menu that opens on a player's name.
--
-- Two buttons are added to the game's own player menu. Every button that
-- is there stays where it is. When the menu cannot be recognised (another
-- version, another fork) nothing is added, and the path
-- /spamurai history <name> remains.
local S = Spamurai;
local U = S.Util;
local UP = {};
S.UnitPopup = UP;

UP.BUTTONS = { "SPAMURAI_HISTORY", "SPAMURAI_RECORD" };
UP.MENUS = { "FRIEND", "PLAYER" };

-- Puts a button into a menu without moving anything that is there: in
-- front of "Cancel" when the menu has one, otherwise at the end. A button
-- is never added twice.
local function addToMenu(menu, button, before)
	for i = 1, table.getn(menu) do
		if menu[i] == button then return; end
	end
	local at = nil;
	for i = 1, table.getn(menu) do
		if menu[i] == before then
			at = i;
			break;
		end
	end
	table.insert(menu, at or (table.getn(menu) + 1), button);
end

-- The name the open menu belongs to. This client keeps it on the frame the
-- game last initialised; other builds keep the table itself.
function UP.TargetName()
	local menu = UIDROPDOWNMENU_INIT_MENU;
	if type(menu) == "string" then menu = getglobal(menu); end
	if type(menu) ~= "table" then menu = UnitPopupOwner; end
	if type(menu) ~= "table" then return nil; end
	local name = menu.name;
	if type(name) ~= "string" then name = menu.text; end
	if type(name) ~= "string" then return nil; end
	-- "Name-Realm" where that exists: the person is the part before the dash
	local dash = string.find(name, "%-");
	if dash then name = string.sub(name, 1, dash - 1); end
	if name == "" then return nil; end
	return name;
end

function UP.OnClick()
	local button = this and this.value;
	if button ~= "SPAMURAI_HISTORY" and button ~= "SPAMURAI_RECORD" then return false; end
	local name = UP.TargetName();
	if not name then return false; end
	if button == "SPAMURAI_HISTORY" then
		S.UI.Show("history");
		S.HistoryTab.ShowPerson(name);
	else
		local archive = S.Init.Store();
		if not archive then return false; end
		local settings = S.DB.settings;
		if archive:isRecorded(name, settings.capture.recordNewPeople) then
			archive:setRecord(name, false);
			S.Print(string.format(S.L.RecordingStoppedFor, name));
		else
			archive:setRecord(name, true);
			S.Print(string.format(S.L.RecordingStartedFor, name));
		end
		S.UI.Notify();
	end
	return true;
end

function UP.Install()
	local env = _G or getfenv(0);
	if type(env.UnitPopupButtons) ~= "table" or type(env.UnitPopupMenus) ~= "table" then return false; end
	if type(env.UnitPopup_OnClick) ~= "function" then return false; end
	for i = 1, table.getn(UP.BUTTONS) do
		local key = UP.BUTTONS[i];
		local text = S.L.MenuHistory;
		if key == "SPAMURAI_RECORD" then text = S.L.MenuRecord; end
		env.UnitPopupButtons[key] = { text = text, dist = 0 };
	end
	for m = 1, table.getn(UP.MENUS) do
		local menu = env.UnitPopupMenus[UP.MENUS[m]];
		if type(menu) == "table" then
			for b = 1, table.getn(UP.BUTTONS) do addToMenu(menu, UP.BUTTONS[b], "CANCEL"); end
		end
	end
	local original = env.UnitPopup_OnClick;
	local wrapper = function()
		local ok, handled = pcall(UP.OnClick);
		if ok and handled then return nil; end
		return original();
	end
	env.UnitPopup_OnClick = wrapper;
	UP.installed = true;
	return true;
end
