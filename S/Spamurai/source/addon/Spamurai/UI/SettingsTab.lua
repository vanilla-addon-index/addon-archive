-- The Settings tab. A line of sections on the left, the controls of one
-- section on the right. Every change takes effect at once and is saved with
-- the rest of the account.
local S = Spamurai;
local U = S.Util;
local C = S.Config;
local L = S.L;
local B = S.Build;
local ST = {};
S.SettingsTab = ST;

ST.section = "channels";
ST.SECTIONS = {
	{ key = "channels", label = L.SectionChannels },
	{ key = "capture", label = L.SectionCapture },
	{ key = "limits", label = L.SectionLimits },
	{ key = "appearance", label = L.SectionAppearance },
	{ key = "status", label = L.SectionStatus },
};
-- order of the channels where every one gets its own control
ST.KINDS = { "WHISPER", "GENERAL", "WORLD", "YELL", "SAY", "PARTY", "RAID", "GUILD", "OFFICER", "OTHER" };

local function dayText(value)
	return string.format(L.Days, value);
end

-- The names for General and World: read the box, keep what is usable.
local function applyNames(path, box, fallback)
	local pieces = U.split(box:GetText());
	local clean = {};
	for i = 1, table.getn(pieces) do
		local name = string.lower(U.trim(pieces[i]));
		if name ~= "" and string.len(name) <= 40 and not U.listContains(clean, name)
			and table.getn(clean) < C.LIST_MAX.channelNames then
			table.insert(clean, name);
		end
	end
	if table.getn(clean) == 0 then clean[1] = fallback; end
	S.SetSetting(path, clean);
	S.ApplySetting(path);
	S.Print(L.NamesApplied);
end

function ST.BuildChannels(frame)
	B.Heading(frame, L.ChannelNamesTitle, 0, 0, 400);
	B.Label(frame, L.GeneralNames, 0, -26, 380, 20);
	ST.generalEdit = B.EditBox(frame, 0, -46, 470, 22, 200);
	B.Button(frame, 478, -46, 90, 22, L.Apply, function()
		applyNames("channels.generalNames", ST.generalEdit, "general");
	end);
	B.Label(frame, L.WorldNames, 0, -78, 380, 20);
	ST.worldEdit = B.EditBox(frame, 0, -98, 470, 22, 200);
	B.Button(frame, 478, -98, 90, 22, L.Apply, function()
		applyNames("channels.worldNames", ST.worldEdit, "world");
	end);
	B.Note(frame, L.ChannelNamesTip, 0, -132, 560);
	B.Note(frame, L.ChannelsNote, 0, -180, 560);
end

function ST.BuildCapture(frame)
	B.Check(frame, 0, 0, "capture.enabled", L.CaptureEnabled);
	B.Check(frame, 0, -24, "capture.recordNewPeople", L.RecordNewPeople, L.RecordNewPeopleTip);
	B.Heading(frame, L.RecordChannels, 0, -50, 400);
	for i = 1, table.getn(ST.KINDS) do
		local kind = ST.KINDS[i];
		local row = math.floor((i - 1) / 2);
		local column = i - 2 * row - 1;
		local tip = nil;
		if kind == "OFFICER" then tip = L.OfficerTip; end
		if kind == "OTHER" then tip = L.OtherTip; end
		if kind == "WHISPER" then tip = L.WhisperTip; end
		B.Check(frame, 20 + column * 290, -70 - row * 20, "capture.channels." .. kind, C.KIND_LABELS[kind], tip, 270);
	end
	B.Note(frame, L.CaptureNote, 0, -174, 580);
end

function ST.SelectWhisperPlayer(name)
	name = U.trim(name);
	if not S.WhisperTabs.ValidName(name) then return; end
	for _, person in ipairs(S.Archive:peopleList()) do
		if string.lower(person.name) == string.lower(name) then name = person.name; break; end
	end
	ST.whisperPlayer = name;
	ST.whisperName:SetText(name); ST.whisperName:ClearFocus();
	ST.RefreshWhispers();
end

function ST.RefreshWhispers()
	if not ST.whisperName then return; end
	local name = ST.whisperPlayer;
	ST.whisperHeading:SetText(name and string.format(L.WhisperWith, name) or L.WhisperChoose);
	local person = name and S.Archive:person(name);
	local prefs = person and person.w or {};
	for key, menu in pairs(ST.whisperMenus) do
		local value = prefs[key];
		if key == "days" then menu.spamuraiValue = value or "default";
		else menu.spamuraiValue = value == true and "on" or (value == false and "off" or "default"); end
		B.ShowDropDown(menu); B.DropDownEnabled(menu, name ~= nil);
	end
end

function ST.BuildWhispers(frame)
	B.Check(frame, 0, 0, "ui.whisperTabs", L.WhisperTabs, L.WhisperTabsTip, 570);
	B.Note(frame, L.WhisperTabsTip, 0, -26, 570);
	B.Label(frame, L.WhisperPlayer, 0, -96, 65, 22);
	ST.whisperName = B.EditBox(frame, 70, -96, 220, 22, 64);
	local function choose() ST.SelectWhisperPlayer(ST.whisperName:GetText()); end
	ST.whisperName:SetScript("OnEnterPressed", choose);
	B.Button(frame, 300, -96, 130, 22, L.WhisperSelect, choose);
	ST.whisperHeading = B.Heading(frame, L.WhisperChoose, 0, -130, 570);
	ST.whisperMenus = {};
	local boolItems = { { "default", L.WhisperDefault }, { "on", L.WhisperOn }, { "off", L.WhisperOff } };
	local dayItems = { { "default", L.WhisperDefault } };
	for _, days in ipairs({ 7, 14, 30, 60, 90, 180, 365 }) do
		table.insert(dayItems, { days, string.format(L.Days, days) });
	end
	local function choice(key, label, y, items)
		B.Label(frame, label, 0, y, 250, 22);
		local menu = B.DropDownAction(frame, 260, y, 170, items);
		ST.whisperMenus[key] = menu;
		menu.spamuraiOnPick = function(value)
			if not ST.whisperPlayer then return; end
			local clean = nil;
			if key == "days" then if value ~= "default" then clean = value; end
			elseif value == "on" then clean = true; elseif value == "off" then clean = false; end
			if not S.Archive:setWhisperPreference(ST.whisperPlayer, key, clean) then S.Print(L.WhisperPrefsFailed); end
			if key == "days" then S.Archive:prune(S.Clock.time(), S.DB.settings.retention.days, true); end
			ST.RefreshWhispers();
		end;
	end
	choice("tabs", L.WhisperAuto, -166, boolItems);
	choice("record", L.WhisperRecord, -200, boolItems);
	choice("days", L.WhisperKeep, -234, dayItems);
	B.Button(frame, 0, -280, 150, 22, L.WhisperClose, function()
		if ST.whisperPlayer then S.WhisperTabs.Close(ST.whisperPlayer); end
	end);
	B.Button(frame, 160, -280, 170, 22, L.WhisperHistory, function()
		if ST.whisperPlayer then S.UI.Show("history"); S.HistoryTab.ShowPerson(ST.whisperPlayer); end
	end);
	B.Note(frame, L.WhisperPrefsNote, 0, -316, 570);
	ST.RefreshWhispers();
end

function ST.BuildLimits(frame)
	B.Heading(frame, L.Retention, 0, 0, 500);
	for i = 1, table.getn(ST.KINDS) do
		local kind = ST.KINDS[i];
		local row = math.floor((i - 1) / 2);
		local column = i - 2 * row - 1;
		B.Slider(frame, column * 310, -28 - row * 26, 112, "retention.days." .. kind,
			C.KIND_LABELS[kind], C.RANGES.day, 1, L.Days, L.RetentionTip);
	end
	B.Slider(frame, 0, -164, 160, "retention.personCap", L.PersonCap, C.RANGES.personCap, 50, "%d", L.PersonCapTip);
	B.Slider(frame, 0, -190, 160, "retention.totalCap", L.TotalCap, C.RANGES.totalCap, 1000, "%d", L.TotalCapTip);
	ST.use = B.Text(frame, "GameFontHighlightSmall", "", 600, 18);
	ST.use:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -216);
	ST.use:SetJustifyH("LEFT");
	ST.use:SetJustifyV("MIDDLE");
	B.Note(frame, L.PolicyNote, 0, -240, 600);
	B.Button(frame, 0, -306, 110, 22, L.PruneNow, function()
		local archive = S.Archive;
		if not archive then return; end
		local removed = archive:prune(S.Clock.time(), S.DB.settings.retention.days, true);
		S.Print(string.format(L.Pruned, removed));
		S.UI.Notify();
	end, L.PruneNowTip);
	B.Button(frame, 118, -306, 200, 22, L.DeleteEverything, function()
		StaticPopup_Show("SPAMURAI_DELETE_ALL");
	end);
	B.Button(frame, 326, -306, 130, 22, L.ResetSettings, function()
		StaticPopup_Show("SPAMURAI_RESET");
	end);
end

function ST.BuildAppearance(frame)
	ST.pfui = B.Check(frame, 0, 0, "ui.pfuiLook", L.UsePfui, L.ReloadNeeded);
	if not S.Skin.Present() then
		ST.pfui:Disable();
		B.Note(frame, L.NoPfui, 0, -24, 560);
	end
	B.Slider(frame, 0, -54, 160, "ui.windowScale", L.WindowScale, C.RANGES.windowScale, 0.05, "%.2f", L.WindowScaleTip);
	B.Button(frame, 0, -82, 210, 22, L.ResetPosition, function()
		S.UI.ResetPosition();
	end);
	B.Check(frame, 0, -116, "ui.minimap", L.ShowMinimap, L.MinimapTip);
	B.Button(frame, 0, -142, 190, 22, L.ResetMinimap, function()
		S.SetSetting("ui.minimapAngle", C.Defaults().settings.ui.minimapAngle);
		if S.Minimap then S.Minimap.ApplyPosition(); end
	end);
end

function ST.BuildStatus(frame)
	ST.lines = {};
	for i = 1, 12 do
		local line = B.Text(frame, "GameFontHighlightSmall", "", 580, 16);
		line:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(i - 1) * 17 - 2);
		line:SetJustifyH("LEFT");
		line:SetJustifyV("MIDDLE");
		ST.lines[i] = line;
	end
end

local function setLine(number, text, r, g, b)
	local line = ST.lines[number];
	if not line then return; end
	line:SetText(text or "");
	if r then line:SetTextColor(r, g, b); else line:SetTextColor(1, 1, 1); end
end

function ST:RefreshStatus()
	local status = S.Status;
	local recorder = S.Recorder;
	setLine(1, string.format(L.StatusVersion, S.VERSION));
	if status.hookInstalled then
		setLine(2, string.format(L.StatusHook, status.hookMode or "?"));
	else
		setLine(2, L.StatusNoHook, 1, 0.5, 0.2);
	end
	setLine(3, string.format(L.StatusAddon, status.pfui and L.Yes or L.No, status.prat and L.Yes or L.No));
	if recorder then
		setLine(4, string.format(L.StatusSession, recorder.stats.seen, recorder.stats.recorded, recorder.stats.suppressed));
	else
		setLine(4, "");
	end
	if status.errors > 0 then
		local text = string.format(L.StatusErrors, status.errors, status.sessionDisabled and L.StatusPaused or "");
		setLine(5, text, 1, 0.55, 0.25);
		setLine(6, status.errorText or "", 1, 0.55, 0.25);
	else
		setLine(5, L.StatusNone, 0.4, 1, 0.4);
		setLine(6, "");
	end
	setLine(7, string.format(L.StatusBypass, status.bypass and L.On or L.Off), status.bypass and 1 or 1, status.bypass and 0.82 or 1, status.bypass and 0 or 1);
	if status.readOnly then
		setLine(8, string.format(L.StatusArchive, L.StatusReadOnly), 1, 0.55, 0.25);
	else
		setLine(8, string.format(L.StatusArchive, L.StatusNormal));
	end
	setLine(9, (status.dropped or 0) > 0 and string.format(L.StatusDropped, status.dropped) or "");
	setLine(10, status.migratedFrom and string.format(L.StatusMigrated, status.migratedFrom) or "");
	local settings = S.DB.settings;
	setLine(11, string.format(L.StatusNames, U.join(settings.channels.generalNames, ", "), U.join(settings.channels.worldNames, ", ")));
end

function ST.Show(key)
	if key == "whispers" then S.WhispersTab.Settings(ST.whisperPlayer); return; end
	if not ST.frames[key] then key = ST.SECTIONS[1].key; end
	ST.section = key;
	for i = 1, table.getn(ST.SECTIONS) do
		local name = ST.SECTIONS[i].key;
		if name == key then
			ST.frames[name]:Show();
			ST.buttons[name]:LockHighlight();
			ST.buttons[name]:GetFontString():SetTextColor(1, 0.82, 0);
		else
			ST.frames[name]:Hide();
			ST.buttons[name]:UnlockHighlight();
			ST.buttons[name]:GetFontString():SetTextColor(1, 1, 1);
		end
	end
end

function ST:Refresh()
	if not ST.page then return; end
	local settings = S.DB.settings;
	-- the boxes for the names are only refilled while the player is not typing in them
	if ST.generalEdit and not ST.generalEdit:HasFocus() then
		ST.generalEdit:SetText(U.join(settings.channels.generalNames, ", "));
	end
	if ST.worldEdit and not ST.worldEdit:HasFocus() then
		ST.worldEdit:SetText(U.join(settings.channels.worldNames, ", "));
	end
	if ST.use and S.Archive then
		local stats = S.Archive:stats();
		ST.use:SetText(string.format(L.CurrentUse, stats.records, stats.people, settings.retention.personCap, settings.retention.totalCap));
	end
	ST:RefreshStatus();
	ST.RefreshWhispers();
end

function ST.Build(page)
	ST.page = page;
	ST.buttons, ST.frames = {}, {};
	for i = 1, table.getn(ST.SECTIONS) do
		local key = ST.SECTIONS[i].key;
		ST.buttons[key] = B.Button(page, 0, -(i - 1) * 28, 140, 24, ST.SECTIONS[i].label, function()
			ST.Show(key);
		end);
		local frame = CreateFrame("Frame", "SpamuraiSettings" .. key, page);
		frame:SetWidth(S.UI.CONTENT_W - 156);
		frame:SetHeight(S.UI.CONTENT_H);
		frame:SetPoint("TOPLEFT", page, "TOPLEFT", 156, 0);
		frame:Hide();
		ST.frames[key] = frame;
	end
	ST.BuildChannels(ST.frames.channels);
	ST.BuildCapture(ST.frames.capture);
	ST.BuildLimits(ST.frames.limits);
	ST.BuildAppearance(ST.frames.appearance);
	ST.BuildStatus(ST.frames.status);
	ST.Show(ST.section);

	StaticPopupDialogs["SPAMURAI_DELETE_ALL"] = {
		text = L.ConfirmDeleteEverything,
		button1 = L.ConfirmYes,
		button2 = L.ConfirmNo,
		OnAccept = function()
			local archive = S.Archive;
			if not archive then return; end
			S.Print(string.format(L.DeletedEverything, archive:deleteEverything()));
			S.UI.Notify();
			-- 1.12 keeps the window open when OnAccept returns something: so
			-- this returns nothing, whatever the calls above return
			return nil;
		end,
		timeout = 0,
		whileDead = 1,
		hideOnEscape = 1,
	};
	StaticPopupDialogs["SPAMURAI_RESET"] = {
		text = L.ConfirmResetSettings,
		button1 = L.ConfirmYes,
		button2 = L.ConfirmNo,
		OnAccept = function()
			C.ResetSettings(S.DB);
			if S.WhisperTabs then S.WhisperTabs.Apply(); end
			if S.Minimap then S.Minimap.Apply(); end
			S.UI.ApplyScale();
			S.Print(L.SettingsReset);
			S.UI.Notify();
			return nil;
		end,
		timeout = 0,
		whileDead = 1,
		hideOnEscape = 1,
	};
end
