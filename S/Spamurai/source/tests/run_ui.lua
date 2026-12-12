-- Loads the whole add-on from its table of contents into a stand-in for the
-- game's API, and operates the window once: tabs, sections, lists, search,
-- export, deleting, minimap, player menu, slash commands, /reload, pfUI and
-- Prat, and a client whose chat function is not recognised.
--   lua50.exe tests/run_ui.lua        from the build kit's root
-- This executes the window's code, which the pure tests do not. It proves
-- that the code runs and keeps its own state straight; it proves nothing
-- about how anything looks, where it is drawn, or how the real client
-- behaves. Those are the manual tests.
local script = arg and arg[0] or "";
local here = string.gsub(script, "[^\\/]+$", "");
if here == script then here = ""; end
local ROOT = here .. "../addon/Spamurai/";
local M = dofile(here .. "mock.lua");
CreateFrame = M.CreateFrame;

local pass, fail = 0, 0;
local function check(condition, message)
	if condition then
		pass = pass + 1;
	else
		fail = fail + 1;
		print("FAIL: " .. message);
	end
	return condition;
end
local function equals(got, expected, message)
	return check(got == expected, message .. " (got " .. tostring(got) .. ", expected " .. tostring(expected) .. ")");
end
local function step(name, work)
	local ok, err = pcall(work);
	if not ok then
		fail = fail + 1;
		print("STEP FAILED: " .. name .. " -> " .. tostring(err));
	else
		print("ok: " .. name);
	end
end

-- the files, in the order the client loads them
local files = {};
do
	local file = io.open(ROOT .. "Spamurai.toc", "r");
	local line = file:read();
	while line do
		local _, _, name = string.find(line, "^([^#%s][^\r\n]-)%s*$");
		if name then table.insert(files, name); end
		line = file:read();
	end
	file:close();
end

local channelNames = { [1] = "General - Stormwind City", [2] = "Trade - Ironforge", [4] = "World" };

-- a fresh game: the globals the add-on will find when it loads
local function buildWorld()
	UIParent = M.newObject("Frame", "UIParent", nil);
	M.newObject("Frame", "Minimap", UIParent).width = 140;
	M.newObject("Frame", "GameTooltip", UIParent);
	ChatFrameEditBox = M.newObject("EditBox", "ChatFrameEditBox", UIParent);
	ChatFrameEditBox:Hide();
	M.newObject("Frame", "DEFAULT_CHAT_FRAME", UIParent);
	UISpecialFrames = {};
	StaticPopupDialogs = {};
	SlashCmdList = {};
	UnitPopupButtons = {};
	UnitPopupMenus = { FRIEND = { "WHISPER", "INVITE" }, PLAYER = { "WHISPER" } };
	UnitPopupOwner = { name = "Alice" };
	UIDROPDOWNMENU_INIT_MENU = "UnitPopupOwner";
	GENERAL = "General";
	ChatFrame_OnEvent = nil;
	ChatFrame_MessageEventHandler = nil;
	UnitPopup_OnClick = function() return "original"; end;
	Spamurai = nil;
	pfUI = nil;
	Prat = nil;
	M.prints, M.shown, M.menus, M.popups = {}, {}, {}, {};
	M.clock = 100.0;
end

function getglobal(name) return getfenv(0)[name]; end
function GetTime() return M.clock; end
time = os.time;
date = os.date;
function UnitName(unit) return "Apollyx"; end
function GetRealmName() return "Netherforge"; end
function GetGuildInfo(what)
	if what == "player" then return "ThunderClan"; end
	return "Mate";
end
function GetNumFriends() return 1; end
function GetFriendInfo() return "Bestfriend"; end
function GetNumGuildMembers() return 1; end
function GuildRoster() end
function GetChannelName(index) return index, channelNames[index]; end
function IsShiftKeyDown() return false; end
function GetCursorXY() return 10, 20; end
function SetItemRef() M.itemRefs = (M.itemRefs or 0) + 1; end
-- The game's confirmation windows, after 1.12.1 StaticPopup.lua: Show gives
-- back the window and keeps no data for it ("Clear out data"); a click hands
-- the window's data to OnAccept; unless OnAccept returns true the window
-- closes. A model of the client's FrameXML, not the client.
local popups = {};
function StaticPopup_Show(which, text_arg1, text_arg2, data)
	local info = StaticPopupDialogs[which];
	assert(type(info) == "table", "the dialog " .. tostring(which) .. " is not defined");
	assert(type(info.text) == "string" and info.button1 and info.button2 and info.OnAccept, "the dialog " .. which .. " is incomplete");
	local dialog = nil;
	for i = 1, 4 do
		if not popups[i] then
			popups[i] = M.CreateFrame("Frame", "StaticPopup" .. i, UIParent);
			popups[i].button = M.CreateFrame("Button", "StaticPopup" .. i .. "Button1", popups[i]);
			popups[i]:Hide();                 -- the game's windows are hidden until used
		end
		if not popups[i]:IsShown() then dialog = popups[i]; break; end
	end
	assert(dialog, "the game has no free confirmation window");
	dialog.text = string.format(info.text, text_arg1, text_arg2);   -- the game formats its text
	dialog.which = which;
	dialog.data = nil;
	dialog:Show();
	M.popups[which] = (M.popups[which] or 0) + 1;
	return dialog;
end
function StaticPopup_OnClick(dialog, index)
	local saved = this;
	this = dialog.button;                    -- the click runs as the button's script
	local which = dialog.which;
	local dontHide = nil;
	if index == 1 then
		local OnAccept = StaticPopupDialogs[which].OnAccept;
		if OnAccept then dontHide = OnAccept(dialog.data, dialog.data2); end
	else
		local OnCancel = StaticPopupDialogs[which].OnCancel;
		if OnCancel then OnCancel(dialog.data, "clicked"); end
	end
	this = saved;
	if not dontHide and which == dialog.which then dialog:Hide(); end
end
function StaticPopup_Hide(which)
	for i = 1, table.getn(popups) do
		local frame = popups[i];
		if frame:IsShown() and frame.which == which then frame:Hide(); end
	end
end
-- the open confirmation window of that kind, and answering it
local function popup(which)
	for i = 1, table.getn(popups) do
		local frame = popups[i];
		if frame:IsShown() and frame.which == which then return frame; end
	end
	return nil;
end
local function answer(dialog, index)
	assert(dialog, "no confirmation window is open to answer");
	StaticPopup_OnClick(dialog, index);
end
function UIDropDownMenu_Initialize(menu, fill) menu.menuFill = fill; end
function UIDropDownMenu_SetText(text, menu)
	assert(type(text) == "string", "a menu needs text");
	menu.menuText = text;
end
function UIDropDownMenu_SetWidth(width, menu) assert(type(width) == "number", "a menu needs a width"); end
function UIDropDownMenu_JustifyText(justify, menu) assert(justify == "LEFT", "a menu needs a justification"); end
function UIDropDownMenu_AddButton(info, level)
	assert(type(info) == "table" and type(info.text) == "string" and info.func, "a menu line needs text and a function");
	assert(type(level) == "number", "a menu line needs a level");
	M.menus[table.getn(M.menus) + 1] = info;
end
-- Nothing else of the drop-down menu's FrameXML exists here. 1.12.1 has no
-- UIDropDownMenu_Enable or UIDropDownMenu_Disable (or ...DropDown), so the
-- stand-in does not invent them: a call to them is the error it would be
-- in the game.
NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 };
GRAY_FONT_COLOR = { r = 0.5, g = 0.5, b = 0.5 };
UIDROPDOWNMENU_MENU_LEVEL = 1;
-- The two helpers of FrameXML 1.12.1 (UIPanelTemplates.lua) that Spamurai's
-- lists go through, as far as the stand-in can follow them. This is a copy of
-- their behaviour, not the game's code running.
function ScrollFrameTemplate_OnMouseWheel(value)
	local scrollBar = getglobal(this:GetName() .. "ScrollBar");
	if value > 0 then
		scrollBar:SetValue(scrollBar:GetValue() - (scrollBar:GetHeight() / 2));
	else
		scrollBar:SetValue(scrollBar:GetValue() + (scrollBar:GetHeight() / 2));
	end
end
function FauxScrollFrame_Update(frame, numItems, numToDisplay, valueStep)
	assert(type(numItems) == "number" and type(numToDisplay) == "number" and type(valueStep) == "number", "FauxScrollFrame_Update needs numbers");
	local frameName = frame:GetName();
	local scrollBar = getglobal(frameName .. "ScrollBar");
	if numItems > numToDisplay then
		frame:Show();
	else
		scrollBar:SetValue(0);
		frame:Hide();
	end
	if frame:IsVisible() then
		local scrollChildFrame = getglobal(frameName .. "ScrollChildFrame");
		local scrollUpButton = getglobal(frameName .. "ScrollBarScrollUpButton");
		local scrollDownButton = getglobal(frameName .. "ScrollBarScrollDownButton");
		local scrollFrameHeight = 0;
		local scrollChildHeight = 0;
		if numItems > 0 then
			scrollFrameHeight = (numItems - numToDisplay) * valueStep;
			scrollChildHeight = numItems * valueStep;
			if scrollFrameHeight < 0 then scrollFrameHeight = 0; end
			scrollChildFrame:Show();
		else
			scrollChildFrame:Hide();
		end
		scrollBar:SetMinMaxValues(0, scrollFrameHeight);
		scrollBar:SetValueStep(valueStep);
		scrollChildFrame:SetHeight(scrollChildHeight);
		if scrollBar:GetValue() == 0 then scrollUpButton:Disable(); else scrollUpButton:Enable(); end
		if (scrollBar:GetValue() - scrollFrameHeight) == 0 then scrollDownButton:Disable(); else scrollDownButton:Enable(); end
	end
	if numItems > numToDisplay then return 1; end
	return nil;
end

-- the base the game would run for a chat event
local base;
base = function(event)
	M.shown[event] = (M.shown[event] or 0) + 1;
	return "original";
end;

local function loadAddon()
	for i = 1, table.getn(files) do
		local chunk, err = loadfile(ROOT .. files[i]);
		assert(chunk, err);
		chunk();
	end
end

local function say(event, message, sender, channel, index, lineId, flag)
	M.clock = M.clock + 0.5;
	arg1, arg2, arg3, arg4, arg5 = message, sender, nil, channel, nil;
	-- a channel message's arguments as FrameXML 1.12.1 reads them: arg8 the
	-- number, arg9 the name without the number in front
	arg6, arg7, arg8, arg9, arg10, arg11 = flag, nil, nil, nil, nil, lineId;
	if Spamurai and Spamurai.Channels and Spamurai.Channels.EVENT_KIND[event] == "CHANNEL" then
		local spoken = nil;
		if type(channel) == "string" then spoken = string.gsub(channel, "^%d+%.%s*", ""); end
		arg7, arg8, arg9 = 0, index, spoken;
	end
	return ChatFrame_OnEvent(event);
end

local function click(button) M.fire("OnClick", button); end
local function button(label)
	local list = Spamurai.Build.buttons;
	for i = 1, table.getn(list) do
		if list[i].text == label then return list[i]; end
	end
	error("no button labelled " .. tostring(label));
end
-- the newest button with this label (several lists have a "Remove")
local function lastButton(label)
	for i = table.getn(Spamurai.Build.buttons), 1, -1 do
		if Spamurai.Build.buttons[i].text == label then return Spamurai.Build.buttons[i]; end
	end
	error("no button labelled " .. tostring(label));
end
local function pick(menu, value)
	M.menus = {};
	menu.menuFill();
	for i = 1, table.getn(M.menus) do
		local info = M.menus[i];
		if info.arg1 == value then
			this = { arg1 = value, value = value };
			local ok, err = pcall(info.func, value);
			this = nil;
			assert(ok, err);
			return true;
		end
	end
	error("the menu has no choice " .. tostring(value));
end
local function slash(text)
	local saved = arg1;
	SlashCmdList.SPAMURAI(text);
	arg1 = saved;
end
local function enter(box, text)
	box:SetText(text);
	M.fire("OnEnterPressed", box);
end
local PREFIX = "|cff33ffccSpamurai|r: ";
-- the last line in the chat window is this text
local function printed(text)
	return check(M.prints[table.getn(M.prints)] == PREFIX .. text, "the chat window got: " .. text);
end
local function listed(value, list)
	for i = 1, table.getn(list) do
		if list[i] == value then return true; end
	end
	return false;
end

local AD = "<ThunderClan> is now recruiting all classes! Whisper an officer for an invite.";
-- the messages of this run are stored today, whatever day it is
local THISYEAR = tonumber(os.date("%Y"));
local FROM, TO = THISYEAR .. "-01-01", THISYEAR .. "-12-31";
local LATER = (THISYEAR + 2) .. "-01-01";
local countBeforeUnknown;

print("== the add-on loaded from its table of contents, standard chat ==");
local saved;
step("loading", function()
	buildWorld();
	ChatFrame_OnEvent = base;
	loadAddon();
	check(getglobal("SpamuraiEvents") ~= nil, "the event frame exists");
end);

step("ADDON_LOADED", function()
	M.fireEvent(getglobal("SpamuraiEvents"), "ADDON_LOADED", "Spamurai");
	local S = Spamurai;
	check(S.DB ~= nil and type(SpamuraiDB) == "table" and SpamuraiDB == S.DB, "the saved database is the one the game will save");
	equals(S.Status.hookMode, "ChatFrame_OnEvent", "the chat function was hooked");
	equals(ChatFrame_OnEvent ~= base, true, "the global chat function is now Spamurai's wrapper");
	check(listed("SPAMURAI_HISTORY", UnitPopupMenus.FRIEND), "the player menu has the history button");
	equals(UnitPopupMenus.FRIEND[1], "WHISPER", "and Whisper is still where it was");
	equals(UnitPopupMenus.FRIEND[2], "INVITE", "and so is Invite");
	check(listed("SPAMURAI_HISTORY", UnitPopupMenus.PLAYER), "the target menu has it too");
end);

step("chat through the hook", function()
	local S = Spamurai;
	equals(say("CHAT_MSG_CHANNEL", "just talking in general", "Bob", "General - Stormwind City", 1), "original", "a normal message reaches the game's handling");
	equals(say("CHAT_MSG_CHANNEL", AD, "Recruiter", "General - Stormwind City", 1), nil, "an advertisement does not");
	equals(M.shown.CHAT_MSG_CHANNEL, 1, "exactly one message was handed on");
	say("CHAT_MSG_WHISPER", "hello there", "Alice");
	say("CHAT_MSG_WHISPER_INFORM", "hello to you", "Alice");
	say("CHAT_MSG_GUILD", "guild talk", "Mate");
	say("CHAT_MSG_SAY", "saying something", "Carol");
	say("CHAT_MSG_YELL", "yelling something", "Carol");
	say("CHAT_MSG_CHANNEL", "talking in world", "Walter", "World", 4);
	say("CHAT_MSG_OFFICER", "officer talk", "Officer");
	equals(S.Archive:recordCount(), 7, "the messages were stored");
	equals(table.getn(S.Archive:recordsOf("Alice")), 2, "both whisper directions are under Alice");
	equals(S.Archive:recordsOf("Mate")[1].g, "ThunderClan", "the guild message carries the guild");
	check(S.Archive:person("Officer") == nil, "officer chat is not recorded by default");
	equals(S.Review:count(), 1, "the filtered message is in the review log");
	ChatFrame_OnEvent("CHAT_MSG_COMBAT_XP_GAIN");
	equals(M.shown.CHAT_MSG_COMBAT_XP_GAIN, 1, "a combat event goes straight through");
end);

step("PLAYER_LOGIN", function()
	M.fireEvent(getglobal("SpamuraiEvents"), "PLAYER_LOGIN");
	local S = Spamurai;
	check(getglobal("SpamuraiMinimapButton") ~= nil, "the minimap button exists");
	equals(S.Status.pfui, false, "pfUI is not there");
	equals(S.Status.prat, false, "Prat is not there");
	equals(table.getn(M.prints), 0, "nothing was printed on a clean start");
end);

step("minimap cold open and frame-specific hyperlink scripts", function()
	local plain = M.newObject("Frame", nil, UIParent);
	check(not plain:HasScript("OnHyperlinkClick"), "plain frames cannot handle link clicks");
	local ok = pcall(function() plain:SetScript("OnHyperlinkClick", function() end); end);
	check(not ok, "the mock rejects the actual client error");
	M.fire("OnClick", getglobal("SpamuraiMinimapButton"), "LeftButton");
	local UI = Spamurai.UI;
	check(UI.frame:IsShown() and UI.current == "history", "left click builds every page and opens History");
	for i = 1, table.getn(UI.TABS) do
		check(UI.pages[UI.TABS[i]] ~= nil, "page built: " .. UI.TABS[i]);
	end
	M.fire("OnClick", getglobal("SpamuraiMinimapButton"), "RightButton");
	check(UI.current == "settings" and UI.pages.settings:IsShown(), "right click opens Settings after History");
	local detail = Spamurai.HistoryTab.detailText;
	check(detail.kind == "ScrollingMessageFrame" and detail:HasScript("OnHyperlinkClick"), "message renderer supports clickable links");
	check(detail.fading == false, "archive messages never fade");
	Spamurai.UI.Hide();
	Spamurai.UI.current = "history";
end);

step("/spamurai opens the window", function()
	slash("");
	local UI = Spamurai.UI;
	check(UI.frame and UI.frame.shown, "the window is shown");
	equals(UI.current, "history", "it opens on History");
	check(listed("SpamuraiFrame", UISpecialFrames), "it closes on Escape");
end);

step("every tab and section", function()
	local UI = Spamurai.UI;
	for i = 1, table.getn(UI.TABS) do
		UI.SetTab(UI.TABS[i]);
		check(UI.pages[UI.TABS[i]].shown, "the " .. UI.TABS[i] .. " page is shown");
		check(not UI.pages.history.shown or UI.TABS[i] == "history", "and only one page at a time");
	end
	local ST = Spamurai.SettingsTab;
	UI.SetTab("settings");
	for i = 1, table.getn(ST.SECTIONS) do
		ST.Show(ST.SECTIONS[i].key);
		check(ST.frames[ST.SECTIONS[i].key].shown, "the section " .. ST.SECTIONS[i].key .. " is shown");
	end
	local H = Spamurai.HistoryTab;
	UI.SetTab("history");
	equals(H.header:GetText(), Spamurai.L.ChooseLeft, "without a choice the History tab says so");
end);

step("every tick box changes its setting and back", function()
	local B = Spamurai.Build;
	local changed = 0;
	for i = 1, table.getn(B.controls) do
		local box = B.controls[i];
		if box.spamuraiKind == "check" and box.path then
			local before = Spamurai.Setting(box.path);
			box.checked = not before;
			click(box);
			changed = changed + 1;
			if Spamurai.Setting(box.path) ~= (not before) then
				check(false, "the tick box for " .. box.path .. " does not change its setting");
			end
			box.checked = before;
			click(box);
			if Spamurai.Setting(box.path) ~= before then
				check(false, "the tick box for " .. box.path .. " does not go back");
			end
		end
	end
	B.Refresh(nil);
	for i = 1, table.getn(B.controls) do
		local box = B.controls[i];
		if box.spamuraiKind == "check" and box.path then
			if (box.checked and true or false) ~= Spamurai.Setting(box.path) then
				check(false, "the tick box for " .. box.path .. " does not show its setting after a refresh");
			end
		end
	end
	check(changed >= 20, "there are tick boxes for the settings (" .. changed .. ")");
end);

step("every slider moves and is pulled back", function()
	local B = Spamurai.Build;
	local moved = 0;
	for i = 1, table.getn(B.controls) do
		local slider = B.controls[i];
		if slider.spamuraiKind == "slider" then
			local before = Spamurai.Setting(slider.path);
			slider:SetValue(slider.high);
			moved = moved + 1;
			local value = Spamurai.Setting(slider.path);
			if type(value) ~= "number" or value < slider.low or value > slider.high then
				check(false, "the slider for " .. slider.path .. " leaves its range: " .. tostring(value));
			end
			slider:SetValue(before);
			if Spamurai.Setting(slider.path) ~= before then
				check(false, "the slider for " .. slider.path .. " does not go back");
			end
		end
	end
	equals(moved, 14, "ten channels, two count limits, the repeat window and the window size have sliders");
	B.Refresh(nil);
end);

step("every menu of a setting offers its choices", function()
	local B = Spamurai.Build;
	for i = 1, table.getn(B.controls) do
		local menu = B.controls[i];
		if menu.spamuraiKind == "dropdown" and menu.items then
			M.menus = {};
			menu.menuFill();
			if table.getn(M.menus) ~= table.getn(menu.items) then
				check(false, "a menu does not offer all its choices");
			end
		end
	end
end);

step("history: people, a conversation, links, dates and search", function()
	local S = Spamurai;
	local H = S.HistoryTab;
	slash("history");
	H:Refresh();
	equals(table.getn(H.left), S.Archive:personCount(), "every person is in the list on the left");
	enter(H.search, "alice");
	equals(table.getn(H.left), 1, "the search narrows the list to Alice");
	local row = H.leftList.rows[1];
	row.listIndex = 1;
	M.fire("OnClick", row);
	equals(H.pick.value, "Alice", "clicking a person chooses them");
	equals(table.getn(H.ids), 2, "their two whispers are listed");
	local first = H.messages.rows[1];
	M.fire("OnClick", first);
	check(string.find((H.detailText.messages[1] or ""), "hello there", 1, true) ~= nil, "the chosen message is shown in full");
	check(string.len(H.detailMeta:GetText()) > 10, "with the time and the character that saw it");
	enter(H.from, FROM);
	enter(H.to, TO);
	equals(table.getn(H.ids), 2, "a date range that holds the messages keeps them");
	enter(H.from, LATER);
	equals(table.getn(H.ids), 0, "a date range that does not hold them empties the list");
	enter(H.from, "abc");
	equals(H.fromDay, nil, "a word is not taken as a date");
	printed(S.L.BadDate);
	click(button(S.L.Clear));
	equals(H.query, "", "Clear empties the search");
	pick(H.channelMenu, "WHISPER");
	equals(table.getn(H.ids), 2, "the channel menu shows only whispers");
	pick(H.channelMenu, "SAY");
	equals(table.getn(H.ids), 0, "Alice said nothing in Say");
	pick(H.channelMenu, "ALL");
	say("CHAT_MSG_WHISPER", "|cff1eff00|Hitem:19019|h[Thunderfury]|h|r and |Hplayer:Bob|h[Bob]|h|r", "Alice");
	H:Refresh();
	local last = H.messages.rows[table.getn(H.ids)];
	H.messages:ScrollToEnd();
	M.fire("OnClick", H.messages.rows[table.getn(H.ids)]);
	local detail = (H.detailText.messages[1] or "");
	check(string.find(detail, "|Hitem:19019|h[Thunderfury]|h", 1, true) ~= nil, "the item link is kept whole in the view");
	M.fire("OnHyperlinkClick", H.detailText, "item:19019", "[Thunderfury]", "LeftButton");
	equals(M.itemRefs, 1, "clicking the link hands it to the game");
	M.fire("OnHyperlinkEnter", H.detailText, "item:19019");
	M.fire("OnHyperlinkLeave", H.detailText);
	M.fire("OnHyperlinkClick", H.detailText, "player:Bob", "[Bob]", "LeftButton");
	equals(M.itemRefs, 2, "clicking a player link hands it to the game too");
end);

step("history: one person's own controls", function()
	local S = Spamurai;
	local H = S.HistoryTab;
	slash("history Dave");
	check(H.pick == nil or H.pick.value ~= "Dave", "a name that is not stored does not choose anyone");
	printed(string.format(S.L.PersonNotFound, "Dave"));
	slash("history alice");
	equals(H.pick.value, "Alice", "the slash path finds a person");
	local person = S.Archive:person("Alice");
	pick(H.keep, 7);
	equals(person.days, 7, "the person's own limit is set");
	pick(H.keep, "default");
	equals(person.days, nil, "and can be given back to the channel");
	local recordButton = H.recordButton;
	click(recordButton);
	equals(person.r, false, "recording can be stopped for a person");
	equals(table.getn(S.Archive:recordsOf("Alice")), 3, "and the stored messages stay");
	click(recordButton);
	equals(person.r, true, "and started again");
	enter(H.from, FROM);
	enter(H.to, TO);
	local beforeDelete = table.getn(S.Archive:recordsOf("Alice"));
	check(beforeDelete >= 1, "there are messages to delete (" .. beforeDelete .. ")");
	click(H.rangeButton);
	local dialog = popup("SPAMURAI_DELETE_RANGE");
	check(dialog ~= nil, "deleting a range asks first");
	equals(table.getn(S.Archive:recordsOf("Alice")), beforeDelete, "and nothing goes before the answer");
	equals(dialog and dialog.data, "Alice", "the confirmation carries the person the way 1.12 hands it to OnAccept: on the window itself");
	check(dialog ~= nil and string.find(dialog.text, "Alice", 1, true) ~= nil, "and names the person in its text");
	answer(dialog, 2);
	equals(table.getn(S.Archive:recordsOf("Alice")), beforeDelete, "Cancel leaves every message where it was");
	equals(popup("SPAMURAI_DELETE_RANGE"), nil, "and closes the window");
	click(H.rangeButton);
	answer(popup("SPAMURAI_DELETE_RANGE"), 1);
	equals(table.getn(S.Archive:recordsOf("Alice")), 0, "and Delete removes the messages");
	equals(person.r, true, "the recording choice is not reset by deleting");
	click(H.deleteAllButton);
	dialog = popup("SPAMURAI_DELETE_PERSON");
	check(dialog ~= nil, "deleting everything of a person asks first");
	equals(dialog and dialog.data, "Alice", "for the person it was opened for");
	answer(dialog, 1);
	equals(popup("SPAMURAI_DELETE_PERSON"), nil, "and the window closes after the answer");
	-- 1.12 keeps a confirmation window open when OnAccept returns something:
	-- Spamurai's return nothing, whatever the functions they call return
	local realRefresh = H.Refresh;
	H.Refresh = function(self) realRefresh(self); return true; end;
	click(H.deleteAllButton);
	dialog = popup("SPAMURAI_DELETE_PERSON");
	answer(dialog, 1);
	H.Refresh = realRefresh;
	equals(popup("SPAMURAI_DELETE_PERSON"), nil, "the window closes even though the refresh says it might stay");
	slash("history Bob");
	equals(H.pick.value, "Bob", "another person can be chosen");
	say("CHAT_MSG_WHISPER", "a whisper with a comma, a \"quote\" and a lot of text to export", "Bob");
	slash("history bob");
end);

step("export", function()
	local S = Spamurai;
	local H = S.HistoryTab;
	H:Refresh();
	click(H.copyButton);
	local ED = S.ExportDialog;
	check(ED.frame.shown, "the export page opens");
	local text = ED.box:GetText();
	check(string.find(text, "In whisper from Bob", 1, true) ~= nil, "the plain text names the sender and the direction");
	check(string.find(text, "General - Stormwind City | Bob:", 1, true) ~= nil, "and the channel of a channel message");
	equals(ED.menu.spamuraiValue, "plain", "it starts as plain text");
	ED.links.checked = 1;
	click(ED.links);
	equals(ED.keepLinks, true, "links can be kept");
	ED.links.checked = nil;
	click(ED.links);
	pick(ED.menu, "csv");
	equals(ED.format, "csv", "CSV can be chosen");
	local csv = ED.box:GetText();
	check(string.sub(csv, 1, 19) == "id,date,time,realm,", "the CSV starts with its header");
	check(string.find(csv, '"a whisper with a comma, a ""quote"" and a lot of text to export"', 1, true) ~= nil, "a message with commas and quotes is one field");
	ED.previous:Disable();
	click(ED.back);
	check(not ED.frame.shown, "the export page closes");
	check(S.UI.frame.shown, "and the window is still there");
end);

step("a long export comes in parts", function()
	local S = Spamurai;
	for i = 1, 40 do
		say("CHAT_MSG_WHISPER", string.rep("word ", 40) .. i, "Bob");
	end
	slash("history bob");
	S.ExportDialog.Open(S.Archive:recordsOf("Bob"));
	local ED = S.ExportDialog;
	check(ED.next.enabled == true or ED.next.enabled == nil, "there is a next part");
	click(ED.next);
	equals(ED.part, 2, "the second part is shown");
	click(ED.previous);
	equals(ED.part, 1, "and the first again");
	click(S.ExportDialog.back);
end);

step("copy a guild message author across all stored channels",function()
 local S=Spamurai;local H=S.HistoryTab;local records=S.Archive:recordsOf("Bob");check(table.getn(records)>0,"fixture player has history")
 H.pick={type="guild",value="ThunderClan"};H.view="guild";H.selected=records[1].i;H.query="unmatched search";H.kind="GUILD";H.UpdateCopyLabel()
 equals(H.copyButton:GetText(),S.L.CopyConversation,"selected sender is the copy target")
 click(H.copyButton)
 local ED=S.ExportDialog;equals(table.getn(ED.records),table.getn(records),"all saved player records included despite guild/search filters")
 equals(ED.scroll.child,ED.box,"edit text is clipped by a real scroll frame")
 equals(ED.box:GetParent(),ED.scroll,"the edit box belongs to the scroll viewport")
 check(ED.box:HasFocus(),"copy text has keyboard focus")
 check(string.find(ED.title:GetText(),"Bob",1,true)~=nil,"export identifies the player")
 if string.len(ED.box:GetText())<=60000 then equals(table.getn(ED.chunks),1,"a normal player export can be copied in one part") end
 ED.Close();H.ClearSearch()
end)

step("history: guilds and channels", function()
	local S = Spamurai;
	local H = S.HistoryTab;
	slash("history");
	slash("history alice");
	local keepName = H.keep:GetName();
	local keepButton, keepText = getglobal(keepName .. "Button"), getglobal(keepName .. "Text");
	equals(keepButton.enabled, true, "with a person chosen, the 'Keep for' menu can be opened");
	equals(keepText:GetVertexColor(), 1, "and its text has its normal colour");
	click(button(S.L.Guilds));
	equals(table.getn(H.left), 1, "one guild is known");
	equals(H.left[1].value, "ThunderClan", "the guild the message belonged to");
	-- 1.12 has no helper for switching a drop-down menu off: the game's own
	-- frames switch its button and grey its text
	equals(keepButton.enabled, false, "without a person the 'Keep for' menu is switched off");
	equals(keepText:GetVertexColor(), GRAY_FONT_COLOR.r, "and its text is grey");
	slash("history alice");
	equals(keepButton.enabled, true, "with a person again, the menu can be opened");
	equals(keepText:GetVertexColor(), 1, "and its text has its colour back");
	click(button(S.L.Guilds));
	equals(table.getn(H.left), 1, "one guild is known");
	equals(H.left[1].value, "ThunderClan", "the guild the message belonged to");
	H.leftList.rows[1].listIndex = 1;
	M.fire("OnClick", H.leftList.rows[1]);
	equals(table.getn(H.ids), 1, "the guild view lists the guild message");
	click(button(S.L.Channels));
	check(table.getn(H.left) >= 5, "the channel view lists the channels that have messages");
	click(button(S.L.People));
end);

step("filters: allowed players, phrases, bypass, review log", function()
	local S = Spamurai;
	local FT = S.FiltersTab;
	slash("filters");
	equals(S.Review:count(), 1, "the review log lists the one filtered message");
	FT.review.rows[1].listIndex = 1;
	M.fire("OnClick", FT.review.rows[1]);
	equals(FT.reviewPick, 1, "an entry can be chosen");
	click(button(S.L.TurnOffRule));
	equals(S.Setting("filter.categories.guildRecruit"), false, "its rule can be switched off from here");
	say("CHAT_MSG_CHANNEL", AD, "AnotherRecruiter", "General - Stormwind City", 1);
	equals(S.Review:count(), 1, "with the rule off the advertisement is shown");
	S.SetSetting("filter.categories.guildRecruit", true);
	say("CHAT_MSG_CHANNEL", AD, "AnotherRecruiter", "General - Stormwind City", 1);
	equals(S.Review:count(), 2, "with the rule on again it is filtered");
	equals(FT.review.count, 1, "the list on the tab does not rebuild on its own with every message");
	M.clock = M.clock + 2;
	M.fire("OnUpdate", FT.page);
	equals(FT.review.count, 2, "but at most a second later the new entry is in the list");
	FT.review.rows[2].listIndex = 2;
	M.fire("OnClick", FT.review.rows[2]);
	equals(FT.reviewPick, 2, "the new entry can be chosen");
	click(button(S.L.AllowSender));
	check(listed("AnotherRecruiter", S.DB.settings.filter.allowed), "the sender can be allowed from the log");
	say("CHAT_MSG_CHANNEL", AD, "AnotherRecruiter", "General - Stormwind City", 1);
	equals(S.Review:count(), 2, "and is then not filtered");
	enter(FT.allowed.box, "Recruiter");
	check(listed("Recruiter", S.DB.settings.filter.allowed), "a name can be typed in and added with Enter");
	equals(FT.allowed.box:GetText(), "", "and the box is emptied afterwards");
	click(FT.allowed.addButton);
	equals(table.getn(S.DB.settings.filter.allowed), 2, "Add with an empty box adds nothing");
	FT.allowed.box:SetText("Recruiter");
	click(FT.allowed.addButton);
	printed(string.format(S.L.AlreadyAllowed, "Recruiter"));
	enter(FT.words.box, "BUY GOLD");
	click(FT.words.addButton);
	equals(S.DB.settings.filter.blockWords[1], "buy gold", "a custom phrase is kept in lower case");
	say("CHAT_MSG_CHANNEL", "cheapest buy gold on the server", "Goldman", "General - Stormwind City", 1);
	equals(S.Review:get(S.Review:count()).key, "custom", "a message with the phrase is filtered");
	FT.words.list.rows[1].listIndex = 1;
	M.fire("OnClick", FT.words.list.rows[1]);
	click(FT.words.removeButton);
	equals(table.getn(S.DB.settings.filter.blockWords), 0, "and the phrase can be removed");
	FT.allowed.list.rows[1].listIndex = 1;
	M.fire("OnClick", FT.allowed.list.rows[1]);
	FT.allowed:Refresh();
	click(FT.allowed.removeButton);
	equals(table.getn(S.DB.settings.filter.allowed), 1, "an allowed player can be removed again");
	FT.bypass.checked = 1;
	click(FT.bypass);
	equals(S.Status.bypass, true, "the quick bypass switches the filter off");
	check(S.UI.frame.shown, "the window stays open");
	FT.bypass.checked = nil;
	click(FT.bypass);
	equals(S.Status.bypass, false, "and on again");
	FT.review.rows[1].listIndex = 1;
	M.fire("OnClick", FT.review.rows[1]);
	equals(S.Review:count(), 3, "the log holds the three filtered messages, and not the one that was allowed");
	FT.review.rows[1].listIndex = 1;
	M.fire("OnClick", FT.review.rows[1]);
	click(lastButton(S.L.RemoveEntry));
	equals(S.Review:count(), 2, "an entry can be removed from the log");
	equals(S.Review:get(1).sender, "AnotherRecruiter", "the one that was chosen, not the first");
	click(lastButton(S.L.RemoveEntry));
	printed(S.L.ChooseEntry);
	equals(S.Review:count(), 2, "and without a chosen entry nothing is removed, not even the newest");
end);

step("settings: names, limits, cleaning up, reset", function()
	local S = Spamurai;
	local ST = S.SettingsTab;
	slash("settings");
	ST.Show("channels");
	ST.generalEdit:SetText("general, allgemein");
	local apply = nil;
	for i = 1, table.getn(S.Build.buttons) do
		if S.Build.buttons[i].text == S.L.Apply and not apply then apply = S.Build.buttons[i]; end
	end
	click(apply);
	check(listed("allgemein", S.DB.settings.channels.generalNames), "a localized name for General can be added");
	ST.Show("limits");
	check(string.find(ST.use:GetText(), "message", 1, true) ~= nil, "the limits section shows what is stored");
	click(button(S.L.PruneNow));
	local recordsBefore = S.Archive:recordCount();
	check(recordsBefore >= 1, "there are messages to delete (" .. recordsBefore .. ")");
	click(button(S.L.DeleteEverything));
	local dialog = popup("SPAMURAI_DELETE_ALL");
	check(dialog ~= nil, "deleting everything asks first");
	equals(S.Archive:recordCount(), recordsBefore, "and waits for the answer");
	answer(dialog, 2);
	equals(S.Archive:recordCount(), recordsBefore, "Cancel leaves the archive as it was");
	equals(popup("SPAMURAI_DELETE_ALL"), nil, "and closes the window");
	click(button(S.L.DeleteEverything));
	answer(popup("SPAMURAI_DELETE_ALL"), 1);
	equals(S.Archive:recordCount(), 0, "and Delete empties the archive");
	check(S.Archive:person("Alice") ~= nil, "the people and their choices are kept");
	S.SetSetting("filter.enabled", false);
	click(button(S.L.ResetSettings));
	dialog = popup("SPAMURAI_RESET");
	check(dialog ~= nil, "resetting the settings asks first");
	equals(S.Setting("filter.enabled"), false, "and waits for the answer too");
	answer(dialog, 1);
	equals(S.Setting("filter.enabled"), true, "and brings the defaults back");
	equals(S.Archive:personCount() > 0, true, "without touching the archive");
	ST.Show("appearance");
	local box = ST.pfui;
	equals(box.enabled, false, "the pfUI style cannot be chosen without pfUI");
	click(button(S.L.ResetPosition));
	click(button(S.L.ResetMinimap));
	ST.Show("status");
	check(string.find(ST.lines[2]:GetText(), "ChatFrame_OnEvent", 1, true) ~= nil, "the status says which chat function was hooked");
	check(string.find(ST.lines[3]:GetText(), "pfUI: not installed", 1, true) ~= nil, "and what is installed");
end);

step("minimap button", function()
	local S = Spamurai;
	local button = getglobal("SpamuraiMinimapButton");
	check(button.shown, "the button is shown");
	M.fire("OnClick", button, "LeftButton");
	check(not S.UI.frame.shown, "a left-click closes the open window");
	M.fire("OnClick", button, "LeftButton");
	check(S.UI.frame.shown, "and opens it again");
	M.fire("OnClick", button, "RightButton");
	equals(S.UI.current, "settings", "a right-click opens Settings");
	M.fire("OnDragStart", button);
	check(button.scripts.OnUpdate ~= nil, "dragging starts");
	M.fire("OnUpdate", button);
	M.fire("OnDragStop", button);
	check(button.scripts.OnUpdate == nil, "dragging ends");
	equals(type(S.Setting("ui.minimapAngle")), "number", "the place of the icon is saved");
	S.SetSetting("ui.minimap", false);
	S.ApplySetting("ui.minimap");
	check(not button.shown, "the button can be hidden");
	slash("");
	slash("history");
	check(S.UI.frame.shown, "the window opens without the icon");
	slash("");
	S.SetSetting("ui.minimap", true);
	S.ApplySetting("ui.minimap");
	check(button.shown, "and the icon comes back");
	M.fire("OnEnter", button);
	M.fire("OnLeave", button);
end);

step("the player menu", function()
	local S = Spamurai;
	slash("");
	this = { value = "SPAMURAI_HISTORY" };
	UnitPopup_OnClick();
	equals(S.UI.current, "history", "the menu button opens the History tab");
	equals(S.HistoryTab.pick and S.HistoryTab.pick.value, "Alice", "with that person chosen");
	this = { value = "SPAMURAI_RECORD" };
	UnitPopup_OnClick();
	equals(S.Archive:person("Alice").r, false, "the second button stops the recording for the person");
	UnitPopup_OnClick();
	equals(S.Archive:person("Alice").r, true, "and starts it again");
	this = { value = "WHISPER" };
	equals(UnitPopup_OnClick(), "original", "the game's own buttons still reach the game's own handling");
	this = nil;
end);

step("slash commands", function()
	slash("bypass");
	equals(Spamurai.Status.bypass, true, "/spamurai bypass switches the bypass on");
	slash("bypass off");
	equals(Spamurai.Status.bypass, false, "and off again");
	slash("status");
	slash("test");
	check(string.find(M.prints[table.getn(M.prints)], "10 of 10 checks passed", 1, true) ~= nil, "/spamurai test runs the rehearsal with throw-away data");
	slash("test args");
	check(string.find(M.prints[table.getn(M.prints)], "'General - Stormwind City', without its number 'General - Stormwind City', number 1, zone 0, line id nil. Spamurai took it as: GENERAL", 1, true) ~= nil, "/spamurai test args shows how the channel was handed over and taken");
	local testName = Spamurai.Fixture.TEST_NAME;
	local before = Spamurai.Archive:recordCount();
	slash("test old");
	check(string.find(M.prints[table.getn(M.prints)], "should leave 1 and remove 2 of them", 1, true) ~= nil, "/spamurai test old stores back-dated test messages and says what the clean-up should do");
	equals(table.getn(Spamurai.Archive:recordsOf(testName)), 3, "three of them are in the player's own archive");
	equals(Spamurai.Archive:recordCount(), before + 3, "next to everything that was there");
	Spamurai.SettingsTab.Show("limits");
	local prunedBefore = table.getn(M.prints);
	click(button(Spamurai.L.PruneNow));
	equals(table.getn(Spamurai.Archive:recordsOf(testName)), 1, "'Clean up now' removes the two that are past General's seven days");
	check(string.find(M.prints[prunedBefore + 1] or "", "Removed 2 stored message(s)", 1, true) ~= nil, "and says how many went");
	slash("test clean");
	check(string.find(M.prints[table.getn(M.prints)], "and 1 stored message(s) were removed", 1, true) ~= nil, "/spamurai test clean removes the rest with the test person");
	check(Spamurai.Archive:person(testName) == nil, "leaving no entry in the list of people");
	equals(Spamurai.Archive:recordCount(), before, "the archive holds again what the player's own messages were");
	slash("help");
	slash("nonsense");
	printed(Spamurai.L.ErrorCommand);
	slash("about");
	equals(Spamurai.UI.current, "about", "/spamurai about");
	slash("f");
	equals(Spamurai.UI.current, "filters", "/spamurai f");
	slash("s");
	equals(Spamurai.UI.current, "settings", "/spamurai s");
end);

step("a failing rule is reported once and the chat goes on", function()
	local S = Spamurai;
	local before = table.getn(M.prints);
	S.Live.OnError("rules are broken");
	S.Live.OnError("rules are broken");
	S.Live.OnError("something else broke");
	equals(table.getn(M.prints) - before, 2, "two kinds of failure, two lines, the repeat is silent");
	equals(S.Status.errors, 3, "all three are counted");
	S.UI.UpdateStatus();
	check(S.UI.status:GetText() == S.L.ErrorBanner, "the window shows that a rule failed");
end);

step("a rule that throws on every message: the chat goes on and Spamurai switches itself off", function()
	local S = Spamurai;
	S.Status.errors, S.Status.printed = 0, nil;
	local original = S.Recorder.handle;
	-- the same thing as /script Spamurai.Recorder.handle = nil in the game
	S.Recorder.handle = nil;
	local shownBefore = M.shown.CHAT_MSG_CHANNEL or 0;
	local printsBefore = table.getn(M.prints);
	local storedBefore = S.Archive:recordCount();
	local reached = 0;
	for i = 1, 8 do
		if say("CHAT_MSG_CHANNEL", "ordinary message while a rule throws " .. i, "Talker", "General - Stormwind City", 1) == "original" then reached = reached + 1; end
	end
	equals(reached, 8, "every message still reaches the game's own handling");
	equals((M.shown.CHAT_MSG_CHANNEL or 0) - shownBefore, 8, "and is shown");
	equals(table.getn(M.prints) - printsBefore, 2, "one line for the failure and one for the pause, never one per message");
	equals(S.Status.errors, 5, "counted up to the pause, no further");
	equals(S.Status.sessionDisabled, true, "after five the session is paused");
	equals(S.Archive:recordCount(), storedBefore, "nothing is recorded meanwhile");
	S.UI.UpdateStatus();
	check(S.UI.status:GetText() == S.L.ErrorPausedBanner, "the window says that Spamurai is off for this session");
	S.Recorder.handle = original;
	S.Status.sessionDisabled, S.Status.errors, S.Status.printed = false, 0, nil;
	S.UI.UpdateStatus();
end);

-- The lists follow the 1.12 contract of the scroll frame: the game tells the
-- frame an absolute place in pixels (OnVerticalScroll), the scroll bar's value
-- IS that place, and the wheel moves the bar by half its height. The stand-in
-- wires bar, frame, arrows and wheel the way FrameXML 1.12.1 does; the
-- numbers below are what that wiring gives.
step("lists scroll: absolute places, the thumb, the wheel, arrows, a list that shrinks and grows", function()
	local S = Spamurai;
	local list = S.Build.List(UIParent, 0, 0, 240, 6, 16);
	local function fill(row, index) row.text:SetText("entry " .. index); end
	list:Update(30, fill);
	local scroll, bar = list.scroll, list.scrollbar;
	local name = scroll:GetName();
	local up, down = getglobal(name .. "ScrollBarScrollUpButton"), getglobal(name .. "ScrollBarScrollDownButton");
	local _, max = bar:GetMinMaxValues();
	equals(max, 384, "30 entries of 16 pixels, 6 rows shown: the bar runs from 0 to 384 pixels");
	local places = { 0, 16, 96, 384 };
	for i = 1, table.getn(places) do
		local px = places[i];
		M.fire("OnVerticalScroll", scroll, px);
		equals(list.offset, px / 16, "the game's absolute place of " .. px .. " pixels puts entry " .. (px / 16 + 1) .. " on top");
		equals(bar:GetValue(), px, "and the bar stands exactly there");
		equals(list.rows[1].text:GetText(), "entry " .. (px / 16 + 1), "the first row shows it");
		equals(list.rows[6].text:GetText(), "entry " .. (px / 16 + 6), "and the sixth row the one after five more");
	end
	M.fire("OnVerticalScroll", scroll, 1000);
	equals(list.offset, 24, "a place beyond the list is the end of the list");
	equals(bar:GetValue(), 384, "and the bar too");
	M.fire("OnVerticalScroll", scroll, -50);
	equals(list.offset, 0, "a place before the list is its beginning");
	equals(bar:GetValue(), 0, "and the bar too");
	M.fire("OnVerticalScroll", scroll, 40);
	equals(list.offset, 3, "40 pixels is two rows and a half: rounded, as the game's own helper rounds");
	equals(bar:GetValue(), 40, "the bar itself is left where it was put");
	-- the thumb: the bar's value changes and the frame is told
	bar:SetValue(160);
	equals(list.offset, 10, "a dragged thumb takes the rows with it");
	equals(list.rows[1].text:GetText(), "entry 11", "the first row shows entry 11");
	-- the wheel: the template moves the bar by half its height
	equals(bar:GetHeight(), 64, "the bar is as tall as the scroll frame minus 16 pixels at each end");
	M.fire("OnMouseWheel", scroll, -1);
	equals(list.offset, 12, "one notch of the wheel down is half the bar's height: two rows here");
	equals(bar:GetValue(), 192, "and the bar has moved with it");
	M.fire("OnMouseWheel", scroll, 1);
	equals(list.offset, 10, "one notch up is two rows back");
	equals(bar:GetValue(), 160, "and the bar too");
	bar:SetValue(0);
	M.fire("OnMouseWheel", scroll, 1);
	equals(bar:GetValue(), 0, "a notch up at the top stays at the top");
	bar:SetValue(384);
	M.fire("OnMouseWheel", scroll, -1);
	equals(bar:GetValue(), 384, "a notch down at the end stays at the end");
	-- the arrow buttons of the template: half the bar's height each
	bar:SetValue(0);
	click(down);
	equals(list.offset, 2, "the down arrow moves two rows");
	click(up);
	equals(list.offset, 0, "and the up arrow two back");
	equals(up.enabled, false, "at the top the up arrow is disabled");
	equals(down.enabled, true, "and the down arrow is not");
	bar:SetValue(384);
	equals(down.enabled, false, "at the end the down arrow is disabled");
	equals(up.enabled, true, "and the up arrow is not");
	-- the list becomes shorter while it stands far down
	bar:SetValue(160);
	list:Update(8, fill);
	equals(list.offset, 2, "8 entries, 6 rows: the list is pulled back to the last full page");
	equals(bar:GetValue(), 32, "and the bar with it");
	equals(list.rows[1].text:GetText(), "entry 3", "the first row shows entry 3");
	equals(list.rows[6].text:GetText(), "entry 8", "and the last row entry 8");
	equals(down.enabled, false, "the down arrow is disabled at the new end");
	-- everything fits on one page: the game's helper hides the scroll frame
	list:Update(3, fill);
	equals(scroll:IsVisible(), false, "the scroll frame is hidden when everything fits");
	equals(list.offset, 0, "the list is at its beginning");
	equals(bar:GetValue(), 0, "and the bar too");
	check(list.rows[1]:IsVisible() and list.rows[3]:IsVisible(), "the rows are still shown: they lie beside the scroll frame, not inside it");
	equals(list.rows[1].text:GetText(), "entry 1", "the first row shows entry 1");
	equals(list.rows[3].text:GetText(), "entry 3", "and the third entry 3");
	check(not list.rows[4]:IsShown(), "and only as many rows as there are entries");
	-- long again: it starts at the beginning
	list:Update(30, fill);
	equals(list.offset, 0, "a list that is long again starts at the top");
	equals(bar:GetValue(), 0, "and the bar with it");
	-- a click on a row is the entry that is shown there
	local picked = nil;
	list.onClick = function(index) picked = index; end;
	bar:SetValue(96);
	M.fire("OnClick", list.rows[3]);
	equals(picked, 9, "with entry 7 on top, the third row is entry 9");
	-- the end of the list
	list:ScrollToEnd();
	equals(list.offset, 24, "the end of the list is the last full page");
	equals(list.rows[6].text:GetText(), "entry 30", "with the last entry in the last row");
	-- a new entry at the end does not move what is being read
	bar:SetValue(32);
	list:Update(31, fill);
	equals(list.offset, 2, "a list that grows keeps its place");
	list:Update(30, fill);
	-- a template that brought no handler for the wheel, and a frame that is
	-- not switched on for it: the list does both itself, and moves the same
	local create = M.CreateFrame;
	M.CreateFrame = function(kind, frameName, parent, template)
		local frame = create(kind, frameName, parent, template);
		if template == "FauxScrollFrameTemplate" then
			frame:SetScript("OnMouseWheel", nil);
			frame:EnableMouseWheel(false);
		end
		return frame;
	end;
	local plain = S.Build.List(UIParent, 0, 0, 240, 6, 16);
	M.CreateFrame = create;
	plain:Update(30, fill);
	check(plain.scroll:IsMouseWheelEnabled(), "the list switches the wheel on for its scroll frame");
	check(plain.scroll:GetScript("OnMouseWheel") ~= nil, "and gives it a handler where the template left none");
	M.fire("OnMouseWheel", plain.scroll, -1);
	equals(plain.offset, 2, "one notch of the wheel down is the same two rows as with the template's handler");
	equals(plain.scrollbar:GetValue(), 32, "and the bar stands where the list is");
	M.fire("OnMouseWheel", plain.scroll, 1);
	equals(plain.offset, 0, "and one notch up is back");
	equals(plain.scrollbar:GetValue(), 0, "with the bar at the top");
end);

step("lists scroll, and new messages arrive while the tab is open", function()
	local S = Spamurai;
	local H = S.HistoryTab;
	slash("history");
	for i = 1, 25 do say("CHAT_MSG_WHISPER", "scroll test message number " .. i, "Scrollfriend" .. i); end
	H:Refresh();
	equals(H.leftList.count, S.Archive:personCount(), "the list on the left holds everyone");
	check(H.leftList.count > H.leftList.visible, "there are more people than rows");
	equals(H.leftList.offset, 0, "the list starts at the top");
	local first = H.leftList.rows[1].text:GetText();
	-- the wheel, through the template: half the bar's height, in pixels. Here
	-- that is not a whole number of rows: the row is rounded, as the game's
	-- own helper rounds it, and the bar stays where the template put it.
	local notch = H.leftList.scrollbar:GetHeight() / 2;
	local moved = math.floor((notch / H.leftList.rowHeight) + 0.5);
	check(moved >= 1, "one notch of the wheel is at least a row here (" .. moved .. ")");
	M.fire("OnMouseWheel", H.leftList.scroll, -1);
	equals(H.leftList.offset, moved, "one notch of the wheel down moves the list by half the bar's height");
	equals(H.leftList.scrollbar:GetValue(), notch, "and the bar stands where the template moved it");
	check(H.leftList.rows[1].text:GetText() ~= first, "and the rows move");
	M.fire("OnMouseWheel", H.leftList.scroll, 1);
	equals(H.leftList.offset, 0, "and one notch up is back at the top");
	equals(H.leftList.scrollbar:GetValue(), 0, "with the bar");
	H.leftList.rows[1].listIndex = 1;
	M.fire("OnClick", H.leftList.rows[1]);
	check(H.pick ~= nil and H.pick.type == "people", "clicking the first row chooses that person");
	slash("history " .. string.lower(H.pick.value));
	local shown = table.getn(H.ids);
	say("CHAT_MSG_WHISPER", "arriving while the tab is open", H.pick.value);
	equals(table.getn(H.ids), shown, "the list does not rebuild with every single message");
	M.clock = M.clock + 1.5;
	M.fire("OnUpdate", H.page);
	equals(table.getn(H.ids), shown + 1, "but at most a second later the new message is there");
	click(button(S.L.People));
	enter(H.search, "arriving");
	local everyone = table.getn(H.ids);
	check(everyone >= 1, "a search across everyone finds what arrived before");
	say("CHAT_MSG_WHISPER", "arriving in the all-people view", "Latecomer");
	M.clock = M.clock + 1.5;
	M.fire("OnUpdate", H.page);
	equals(table.getn(H.ids), everyone, "in a view that looks at everyone, the list waits longer");
	M.clock = M.clock + 2;
	M.fire("OnUpdate", H.page);
	equals(table.getn(H.ids), everyone + 1, "but not for good");
	click(button(S.L.Clear));
	H.messages:ScrollToEnd();
end);

step("/reload: the saved data comes back", function()
	local S = Spamurai;
	S.SetSetting("filter.categories.raidAd", false);
	S.Archive:setRecord("Mate", false);
	local count = S.Archive:recordCount();
	saved = SpamuraiDB;
	check(S.UI.frame.shown, "the window was open when the world reloaded");
	buildWorld();
	SpamuraiDB = saved;
	ChatFrame_OnEvent = base;
	loadAddon();
	M.fireEvent(getglobal("SpamuraiEvents"), "ADDON_LOADED", "Spamurai");
	M.fireEvent(getglobal("SpamuraiEvents"), "PLAYER_LOGIN");
	local R = Spamurai;
	equals(R.Archive:recordCount(), count, "every record is back");
	equals(R.Archive:person("Mate").r, false, "a stopped recording is still stopped");
	equals(R.Setting("filter.categories.raidAd"), false, "a changed setting is still changed");
	equals(R.Status.bypass, false, "the quick bypass does not survive a reload");
	slash("");
	check(R.UI.frame.shown, "the window opens again");
end);

print("== pfUI and Prat installed ==");
local skinCalls, chain = 0, {};
step("loading after Prat, with pfUI", function()
	buildWorld();
	SpamuraiDB = saved;
	ChatFrame_OnEvent = function(event)
		chain[table.getn(chain) + 1] = "prat";
		return base(event);
	end;
	Prat = {};
	pfUI = { api = {} };
	local function skin(name) return function() skinCalls = skinCalls + 1; end; end
	for name in string.gfind("SkinButton SkinCheckbox SkinSlider SkinDropDown SkinTab StripTextures", "[%w_]+") do
		pfUI.api[name] = skin(name);
	end
	pfUI.api.CreateBackdrop = function(frame)
		skinCalls = skinCalls + 1;
		local backdrop = M.newObject("Frame", nil, frame);
		frame.backdrop = backdrop;
		return backdrop;
	end;
	loadAddon();
	M.fireEvent(getglobal("SpamuraiEvents"), "ADDON_LOADED", "Spamurai");
	M.fireEvent(getglobal("SpamuraiEvents"), "PLAYER_LOGIN");
	equals(Spamurai.Status.pfui, true, "pfUI is seen");
	equals(Spamurai.Status.prat, true, "Prat is seen");
	equals(say("CHAT_MSG_CHANNEL", "hello with pfui and prat", "Bob", "General - Stormwind City", 1), "original", "a normal message reaches the game through Prat");
	equals(chain[1], "prat", "Prat's hook is still in the chain, after Spamurai");
	equals(say("CHAT_MSG_CHANNEL", AD, "Recruiter", "General - Stormwind City", 1), nil, "an advertisement is still filtered");
	equals(chain[2], nil, "and does not reach Prat's hook");
	slash("");
	check(Spamurai.UI.frame.shown, "the window opens with pfUI");
	check(skinCalls > 20, "pfUI was asked to skin Spamurai's controls (" .. skinCalls .. " calls)");
	slash("settings");
	Spamurai.SettingsTab.Show("appearance");
	equals(Spamurai.SettingsTab.pfui.enabled, true, "the pfUI style can be switched off in Settings");
	Spamurai.SetSetting("ui.pfuiLook", false);
	Spamurai.SettingsTab.pfui.checked = false;
	click(Spamurai.SettingsTab.pfui);
	equals(Spamurai.Setting("ui.pfuiLook"), false, "and the choice is kept for the next start");
	countBeforeUnknown = Spamurai.Archive:recordCount();
end);

print("== a client whose chat function is not recognised ==");
step("nothing to hook", function()
	buildWorld();
	SpamuraiDB = saved;
	loadAddon();
	M.fireEvent(getglobal("SpamuraiEvents"), "ADDON_LOADED", "Spamurai");
	M.fireEvent(getglobal("SpamuraiEvents"), "PLAYER_LOGIN");
	equals(Spamurai.Status.hookInstalled, false, "nothing is hooked");
	check(listed(PREFIX .. Spamurai.L.NoHook, M.prints), "and the player is told once");
	slash("");
	check(Spamurai.UI.frame.shown, "the window still opens");
	slash("settings");
	Spamurai.SettingsTab.Show("status");
	check(string.find(Spamurai.SettingsTab.lines[2]:GetText(), "none", 1, true) ~= nil, "and the status says so");
	equals(Spamurai.Archive:recordCount(), countBeforeUnknown, "the stored data can still be read");
end);

print("");
step("position round trips and scale controls remain recoverable",function()
 local S=Spamurai;local UI=S.UI;UI.Show();UIParent:SetWidth(1600);UIParent:SetHeight(900)
 local f=UI.frame;local oldPoint,oldLeft,oldBottom=f.SetPoint,f.GetLeft,f.GetBottom
 f.testLeft=120;f.testBottom=100;f:SetScale(1)
 f.GetLeft=function(self) return self.testLeft end;f.GetBottom=function(self) return self.testBottom end
 f.SetPoint=function(self,point,parent,relative,x,y)
  self.testPoint=point
  if point=="BOTTOMLEFT" then self.testLeft=x;self.testBottom=y
  elseif point=="TOPLEFT" then self.testLeft=x;self.testBottom=y-self:GetHeight()
  else self.testLeft=400;self.testBottom=200 end
 end
 for i=1,10 do UI.SavePosition();UI.RestorePosition() end
 equals(f.testPoint,"BOTTOMLEFT","saved bottom-left is restored with the same anchor")
 equals(f.testBottom,100,"reopening never subtracts the window height")
 S.SetSetting("ui.windowScale",0.75);UI.ApplyScale();local before=f:GetScale();click(UI.larger)
 check(f:GetScale()>before,"Larger really enlarges the window")
 click(UI.smaller);check(math.abs(f:GetScale()-before)<0.00001,"Smaller returns to its former scale")
 S.SetSetting("ui.windowX",99999);S.SetSetting("ui.windowY",-99999);UI.RestorePosition()
 check(f.testLeft>=0 and f.testLeft*f:GetScale()+UI.W*f:GetScale()<=1600,"horizontal bounds stay on screen")
 check(f.testBottom>=0 and f.testBottom*f:GetScale()+UI.H*f:GetScale()<=900,"vertical bounds stay on screen")
 click(UI.center);equals(f.testPoint,"CENTER","Center provides a direct recovery action")
 f.SetPoint,f.GetLeft,f.GetBottom=oldPoint,oldLeft,oldBottom
end)

step("dragging scale controls never drags or resizes their owning window until release",function()
 local S=Spamurai;local UI=S.UI;UI.Show("settings");S.SettingsTab.Show("appearance")
 UIParent:SetWidth(1600);UIParent:SetHeight(900);S.SetSetting("ui.windowScale",0.8);UI.ApplyScale()
 local control;for _,widget in ipairs(S.Build.controls) do if widget.path=="ui.windowScale" then control=widget end end
 check(control~=nil,"window scale slider exists")
 equals(UI.frame.scripts.OnDragStart,nil,"the entire window cannot intercept child dragging")
 check(UI.dragHandle.scripts.OnDragStart~=nil,"only a separate title handle starts window movement")
 local old=UI.frame:GetScale();control:SetValue(1.1)
 check(math.abs(UI.frame:GetScale()-old)<0.00001,"the frame stays fixed while the slider is dragged")
 M.fire("OnMouseUp",control,"LeftButton")
 check(UI.frame:GetScale()>old,"releasing the slider enlarges the frame")
 control:SetValue(0.9);check(UI.frame:GetScale()>0.9,"shrinking also waits until release")
 M.fire("OnMouseUp",control,"LeftButton");check(math.abs(UI.frame:GetScale()-0.9)<0.00001,"release applies the reduced scale")
end)

step("native scrollbar extents fit their allocated columns", function()
	local S = Spamurai;
	S.UI.Show("history");
	local H = S.HistoryTab;
	-- Published 1.12 UIPanelScrollFrameTemplate anchors its 16-pixel
	-- slider 6 pixels beyond the viewport's right edge. Include BOTH.
	local overhang = 6 + 16;
	check(H.leftList.scroll:GetWidth() + overhang <= H.LEFT_W, "people scrollbar fits the left column");
	check(H.messages.scroll:GetWidth() + overhang <= H.RIGHT_W, "message scrollbar fits the right column");
	check(H.RIGHT_X + H.messages.scroll:GetWidth() + overhang <= S.UI.CONTENT_W, "message scrollbar stays inside the window");
	check(H.detailScroll:GetWidth() + overhang <= H.RIGHT_W, "detail scrollbar fits beside the detail viewport");
	equals(H.leftList.rows[1]:GetWidth(), H.leftList.scroll:GetWidth(), "left rows leave the scrollbar lane clear");
	equals(H.messages.rows[1]:GetWidth(), H.messages.scroll:GetWidth(), "message rows leave the scrollbar lane clear");
	check(H.recordButton:GetWidth() <= 120, "Record is a compact button");
end);

dofile(here .. "test_whispertabs.lua")(M, ROOT, step, check, equals, say);

step("redesigned navigation, filters and saved whisper conversations",function()
 local S=Spamurai;local UI=S.UI;local P=S.WhispersTab;local FT=S.FiltersTab;
 S.Config.ResetSettings(S.DB);
 UI.Show("filters");
 equals(table.getn(UI.TABS),5,"the sidebar includes the dedicated Whispers destination");
 check(FT.panes.basic:IsShown() and not FT.panes.advanced:IsShown(),"simple filters are the initial view");
 click(FT.advancedButton);check(FT.panes.advanced:IsShown() and not FT.panes.basic:IsShown(),"advanced controls open without cluttering the basic view");
 FT.Show("basic");click(FT.reviewButton);check(FT.panes.review:IsShown(),"blocked-message review has its own working view");
 FT.Show("basic");click(FT.pause);check(S.Status.bypass,"Pause protection bypasses filtering");
 click(FT.pause);check(not S.Status.bypass,"Enable protection resumes filtering");
 UI.Show("whispers");
 if P.options:IsShown() then P.mode="conversations";P.options:Hide();P.view:Show();end
 local stamp=S.Clock.time();
 for i=1,105 do S.Archive:record({kind="WHISPER",sender="DesignConversation",message="saved message "..i,time=stamp+i,day=S.Util.dayOf(stamp+i),char=S.Init.PlayerName(),out=S.Util.mod(i,2)==0,recordNewPeople=true,caps=S.DB.settings.retention,days=S.DB.settings.retention.days,whisperWire=true});end
 P.Select("DesignConversation");
 equals(table.getn(P.records),105,"conversation keeps the full stored selection");
 equals(table.getn(P.pool),100,"message widget creation stays bounded to the latest 100");
 check(P.pool[1].body:HasScript("OnHyperlinkClick"),"conversation bubbles support real message hyperlinks");
 check(P.child:GetHeight()>P.scroll:GetHeight(),"long conversations have a scrollable native viewport");
 click(P.copy);equals(table.getn(S.ExportDialog.records),105,"Copy conversation includes the full saved conversation, not just displayed bubbles");
 click(S.ExportDialog.back);equals(UI.current,"whispers","copy returns to Whispers");
 click(P.playerSettings);check(P.options:IsShown() and not P.view:IsShown(),"player settings appear within Whispers");
 equals(S.SettingsTab.whisperPlayer,"DesignConversation","the chosen player is preselected");
 UI.Show("history");local H=S.HistoryTab;H.view="people";H.query="";H:Refresh();
 equals(H.left[1].value,"DesignConversation","recent activity is the default history order");
 check(H.leftList.rows[1].preview:GetText()~="","history list shows the latest message preview");
 click(H.sortButton);equals(S.Setting("ui.historySort"),"name","alphabetical history remains available");
 H.ShowPerson("DesignConversation");click(H.manageButton);check(H.manage:IsShown(),"player actions are accessible on demand");
 check(H.copyButton:IsVisible(),"copy remains visible outside player management");
 UI.UpdateStatus();check(string.find(UI.totals:GetText(),"saved",1,true),"permanent status includes saved-message count");
end);

step("donation prepares only an empty native mail draft",function()
	local S=Spamurai; local A=S.AboutTab; S.UI.Show("about");
	click(A.donateButton); check(A.donation:IsVisible(),"About exposes optional in-game support");
	local names={"MailFrame","SendMailFrame","SendMailMoney","SendMailCODButton","SendMailNameEditBox","SendMailSubjectEditBox","SendMailBodyEditBox","GetSendMailItem","MoneyInputFrame_GetCopper","MailFrameTab_OnClick","SendMailFrame_CanSend","SendMail","GetRealmName","UnitName"};
	local saved={}; for _,name in ipairs(names) do saved[name]=getglobal(name); end
	MailFrame=M.newObject("Frame",nil,UIParent); SendMailFrame=M.newObject("Frame",nil,MailFrame);
	SendMailMoney={}; SendMailCODButton=M.newObject("CheckButton",nil,MailFrame);
	SendMailNameEditBox=M.newObject("EditBox",nil,MailFrame);
	SendMailSubjectEditBox=M.newObject("EditBox",nil,MailFrame);
	SendMailBodyEditBox=M.newObject("EditBox",nil,MailFrame);
	local cash,item,restore=0,nil,false; local tabCalls,sends=0,0;
	GetRealmName=function() return "N'Zoth"; end; UnitName=function() return "Supporter"; end;
	GetSendMailItem=function() return item; end; MoneyInputFrame_GetCopper=function() return cash; end;
	SendMailFrame_CanSend=function() end;
	SendMail=function() sends=sends+1; error("donations must never send mail"); end;
	MailFrameTab_OnClick=function(tab)
		equals(tab,2,"only the native Send Mail tab is selected"); tabCalls=tabCalls+1; SendMailFrame:Show();
		if restore then SendMailBodyEditBox:SetText("restored by another addon"); end
	end;
	MailFrame:Hide(); click(A.prepareDonation);
	equals(A.donationStatus:GetText(),S.L.DonationMailbox,"a closed mailbox is explained"); equals(tabCalls,0,"no mailbox interaction while closed");
	MailFrame:Show(); SendMailNameEditBox:SetText("Friend"); click(A.prepareDonation);
	equals(SendMailNameEditBox:GetText(),"Friend","another recipient is never replaced"); equals(tabCalls,0,"existing draft does not switch tabs");
	SendMailNameEditBox:SetText(""); cash=1; check(not A.PrepareDonation(),"existing draft money is protected");
	cash=0; item="an attachment"; check(not A.PrepareDonation(),"existing attachments are protected");
	item=nil; SendMailCODButton:SetChecked(1); check(not A.PrepareDonation(),"a COD draft is protected"); SendMailCODButton:SetChecked(nil);
	GetRealmName=function() return "Other realm"; end; check(not A.PrepareDonation(),"cross-realm mail is refused");
	GetRealmName=function() return "N'Zoth"; end; UnitName=function() return "Apollyx"; end;
	check(not A.PrepareDonation(),"self-mail is refused"); UnitName=function() return "Supporter"; end;
	restore=true; check(not A.PrepareDonation(),"draft restored by a tab hook is protected too");
	equals(SendMailBodyEditBox:GetText(),"restored by another addon","restored draft text is unchanged");
	restore=false; SendMailBodyEditBox:SetText("");
	check(A.PrepareDonation(),"an empty native letter can be prepared");
	equals(SendMailNameEditBox:GetText(),"Apollyx","prepared recipient is Apollyx");
	equals(SendMailSubjectEditBox:GetText(),S.L.DonationSubject,"prepared letter identifies Spamurai");
	equals(cash,0,"the player chooses the donation amount in the native window");
	equals(sends,0,"preparing a letter never calls SendMail");
	check(not S.UI.frame:IsShown(),"native mail remains in front after preparation");
	for _,name in ipairs(names) do rawset(getfenv(0),name,saved[name]); end
	S.UI.Show("history");
end);

print(string.format("Lua %s, window operated in a stand-in: %d checks passed, %d failed", _VERSION, pass, fail));
if fail > 0 then os.exit(1); end
