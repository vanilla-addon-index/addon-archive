-- The History tab. On the left the people, the guilds or the channels; on
-- the right the messages of what was chosen, or the results of a search.
-- Below: what can be done with one person.
local S = Spamurai;
local U = S.Util;
local C = S.Config;
local L = S.L;
local B = S.Build;
local H = {};
S.HistoryTab = H;

H.ROW = 16;
H.LEFT_ROWS = 10;
H.MSG_ROWS = 17;
H.LEFT_W = 220;
H.RIGHT_X = 252;
H.RIGHT_W = 500;

H.view = "people";       -- what the left list shows: people, guild or kind
H.pick = nil;            -- { type, value } of the entry chosen on the left
H.query = "";
H.kind = "ALL";
H.fromDay, H.toDay = nil, nil;
H.selected = nil;        -- id of the message chosen in the list
H.ids = {};
H.left = {};
H.lastCount = -1;
H.lastUpdate = 0;

local KEEP_ITEMS = {
	{ "default", L.ChannelDefault }, { 7, string.format(L.Days, 7) }, { 14, string.format(L.Days, 14) },
	{ 30, string.format(L.Days, 30) }, { 60, string.format(L.Days, 60) }, { 90, string.format(L.Days, 90) },
	{ 180, string.format(L.Days, 180) }, { 365, string.format(L.Days, 365) },
};

local function searching()
	return H.query ~= "" or H.kind ~= "ALL" or H.fromDay or H.toDay;
end

local function filterFor()
	local filter = { query = H.query, kind = H.kind, fromDay = H.fromDay, toDay = H.toDay };
	if H.pick then
		if H.pick.type == "people" then filter.person = H.pick.value; end
		if H.pick.type == "guild" then filter.guild = H.pick.value; end
		if H.pick.type == "kind" then filter.kind = H.pick.value; end
	end
	return filter;
end

-- The dates in the two boxes, if they are dates. Returns true when both read.
function H.ReadDates()
	local ok = true;
	local text = U.trim(H.from:GetText());
	local day = nil;
	if text ~= "" then
		day = U.parseDate(text);
		if day then H.from:SetTextColor(1, 1, 1); else H.from:SetTextColor(1, 0.35, 0.35); ok = false; end
	end
	H.fromDay, H.fromText = day, text;
	text = U.trim(H.to:GetText());
	day = nil;
	if text ~= "" then
		day = U.parseDate(text);
		if day then H.to:SetTextColor(1, 1, 1); else H.to:SetTextColor(1, 0.35, 0.35); ok = false; end
	end
	H.toDay, H.toText = day, text;
	return ok;
end

function H.ClearSearch()
	H.query = "";
	H.kind = "ALL";
	H.fromDay, H.toDay, H.fromText, H.toText = nil, nil, "", "";
	H.selected = nil;
	H.search:SetText("");
	H.channelMenu.spamuraiValue = "ALL";
	H.from:SetText("");
	H.to:SetText("");
	H.from:SetTextColor(1, 1, 1);
	H.to:SetTextColor(1, 1, 1);
	B.ShowDropDown(H.channelMenu);
	H:Refresh();
end

-- What the left list holds.
-- Opens one of the game's confirmation windows about a person. As in 1.12:
-- the name goes into the window's text as the game's argument, and onto the
-- window that StaticPopup_Show gives back, because dialog.data is what the
-- game hands to OnAccept. The data argument of StaticPopup_Show is not kept
-- there, so nothing may depend on it.
local function confirmPerson(which, name)
	local dialog = StaticPopup_Show(which, name);
	if dialog then dialog.data = name; end
end

-- The name a confirmation was opened for: what the game handed over, or,
-- should a client pass nothing, what is written on the window itself.
local function confirmedName(data)
	local name = data;
	if type(name) ~= "string" and type(this) == "table" and this.GetParent then
		local dialog = this:GetParent();
		if dialog and type(dialog.data) == "string" then name = dialog.data; end
	end
	return name;
end

function H.BuildLeft()
	local archive = S.Archive;
	H.left = {};
	if not archive then return; end
	if H.view == "people" then
		local list = archive:peopleList();
		local query = H.query;
		for i = 1, table.getn(list) do
			local entry = list[i];
			if query == "" or string.find(string.lower(entry.name), query, 1, true) then
				local person=archive:person(entry.name); local last=person and person.ids and archive:get(person.ids[table.getn(person.ids)]);
                table.insert(H.left,{value=entry.name,label=entry.name,n=entry.n,extra=entry,last=last});
			end
		end
        table.sort(H.left,function(a,b)
            if S.Setting("ui.historySort")~="name" and (a.last and a.last.t or 0)~=(b.last and b.last.t or 0) then
                return (a.last and a.last.t or 0)>(b.last and b.last.t or 0);
            end
            return a.label<b.label;
        end);
	elseif H.view == "guild" then
		local guilds = archive:guilds();
		for i = 1, table.getn(guilds) do
			table.insert(H.left, { value = guilds[i].name, label = guilds[i].name, n = guilds[i].n });
		end
	else
		local counts = archive:countsByKind();
		for i = 1, table.getn(C.KINDS) do
			local kind = C.KINDS[i];
			if counts[kind] then
				table.insert(H.left, { value = kind, label = C.KIND_LABELS[kind] or kind, n = counts[kind] });
			end
		end
	end
end

-- The messages shown on the right, as ids, oldest first.
function H.BuildMessages()
	local archive = S.Archive;
	H.ids = {};
	if not archive then return; end
	local filter = filterFor();
	if not H.pick and not searching() then return; end
	if H.pick and H.pick.type == "people" then
		local records = archive:recordsOf(H.pick.value);
		for i = 1, table.getn(records) do
			if S.Store.Match(records[i], filter) then table.insert(H.ids, records[i].i); end
		end
	else
		H.ids = archive:each(function(rec) return S.Store.Match(rec, filter); end);
	end
end

function H:ShowMessage(rec)
	local message = S.Live.DisplayText(rec and rec.m or "");
	H.detailText:Clear();
	if message ~= "" then H.detailText:AddMessage(message, 1, 1, 1); end
	if not rec then
		H.detailMeta:SetText("");
	else
		H.detailMeta:SetText(U.formatDateTime(rec.t) .. "    " .. string.format(L.SeenBy, rec.c or "?"));
	end
	local lines = 0;
	for piece in string.gfind(message, "[^\n]+") do
		lines = lines + math.max(1, math.ceil(string.len(U.plain(piece)) / 72));
	end
	local height = 20 + math.max(1, lines) * 14 + 6;
	H.detail:SetHeight(height);
	H.detailText:SetHeight(height - 20);
	H.detailScroll:UpdateScrollChildRect();
	H.detailScroll:SetVerticalScroll(0);
	H.UpdateCopyLabel();
end
function H.CopyTarget()
	if H.pick and H.pick.type=="people" then return H.pick.value; end
	local rec=H.selected and S.Archive and S.Archive:get(H.selected);
	return rec and rec.s;
end
function H.UpdateCopyLabel()
	if H.copyButton then H.copyButton:SetText(H.CopyTarget() and L.CopyConversation or L.Export); end
	if H.manageButton then if H.CopyTarget() then H.manageButton:Enable(); else H.manageButton:Disable(); end end
	if H.whisperButton then
		if H.CopyTarget() and S.Setting("ui.whisperTabs") then H.whisperButton:Enable();
		else H.whisperButton:Disable(); end
	end
end
function H.CopyPlayer(name)
	name=name or H.CopyTarget();
	if not name or not S.Archive then S.Print("Select a player or one of their messages first."); return; end
	local records=S.Archive:recordsOf(name);
	if table.getn(records)==0 then S.Print(L.ExportEmpty); return; end
	S.ExportDialog.Open(records,"All saved messages: "..name);
end

function H:Refresh()
	local archive = S.Archive;
	H.lastCount = archive and archive:recordCount() or -1;
	H.lastUpdate = GetTime();
	H.BuildLeft();
	H.BuildMessages();
	H.UpdateCopyLabel();

    if H.sortButton then H.sortButton:SetText(S.Setting("ui.historySort")=="name" and L.SortName or L.SortRecent); end
    local pick = H.pick;
    if H.manageTitle then H.manageTitle:SetText(pick and pick.type=="people" and pick.value or L.PlayerSettings); end
	local selectedLeft = nil;
	for i = 1, table.getn(H.left) do
		if pick and pick.type == H.view and H.left[i].value == pick.value then selectedLeft = i; end
	end
	H.leftList.selected = selectedLeft;
	H.leftList:Update(table.getn(H.left), function(row, index)
		local entry = H.left[index];
		local extra = entry.extra;
		local suffix = "";
		if extra and extra.record == false then suffix = " [" .. L.StoppedMark .. "]"; end
		if extra and extra.days then suffix = suffix .. " (" .. string.format(L.Days, extra.days) .. ")"; end
		row.text:SetText(U.truncate(entry.label, 22) .. suffix);
        row.right:SetText(tostring(entry.n or 0));
        row.preview:SetText(entry.last and U.truncate(U.plain(entry.last.m),31) or "");
		if extra and extra.record == false then row.text:SetTextColor(0.62, 0.62, 0.62); end
	end);

	if not archive then
		H.header:SetText(L.NoArchive);
		H.messages:Update(0, function() end);
		H.summary:SetText("");
		return;
	end

	local count = table.getn(H.ids);
	local title;
	if not pick then
		if count > 0 or searching() then
			title = string.format(L.SearchResults, count);
		else
			title = L.ChooseLeft;
		end
	elseif pick.type == "people" then
		title = string.format(L.Conversation, pick.value, count);
		local person = archive:person(pick.value);
		if not person or person.r == false then title = title .. " - " .. L.NotRecording; end
	elseif pick.type == "guild" then
		title = string.format(L.GuildArchive, pick.value, count);
	else
		title = string.format(L.ChannelArchive, C.KIND_LABELS[pick.value] or pick.value, count);
	end
	if pick and count == 0 then title = title .. " - " .. L.NoMessages; end
	H.header:SetText(title);

	local showSender = not (pick and pick.type == "people");
	local selectedRow = nil;
	H.messages:Update(count, function(row, index)
		local rec = archive:get(H.ids[index]);
		row.id = rec.i;
		if rec.i == H.selected then selectedRow = index; end
		local _, month, day = U.civilFromDays(rec.d);
        local previous=index>1 and archive:get(H.ids[index-1]);
        local prefix=(not previous or previous.d~=rec.d) and string.format("%02d-%02d %s  ",month,day,U.formatTime(rec.t)) or (U.formatTime(rec.t).."  ");
		local label = "[" .. (C.KIND_LABELS[rec.k] or rec.k) .. "]";
		if rec.k == "WHISPER" then
			if rec.o == 1 then
				prefix = prefix .. string.format(L.LineTo, rec.s);
			else
				prefix = prefix .. string.format(L.LineFrom, rec.s);
			end
		elseif showSender then
			local sender = rec.s;
			if rec.o == 1 then sender = rec.c or "?"; end
			prefix = prefix .. label .. " " .. sender;
		else
			prefix = prefix .. label;
		end
		prefix = prefix .. ": ";
        row.text:SetText(prefix .. U.truncate(U.trim(U.plain(rec.m)), math.max(8, 70 - string.len(prefix))));
        if rec.k=="WHISPER" then row.text:SetTextColor(.88,.64,.90);
        elseif rec.k=="GUILD" then row.text:SetTextColor(.48,.82,.48);
        elseif rec.k=="WORLD" then row.text:SetTextColor(.58,.75,.91); end
	end);
	H.messages.selected = selectedRow;
	H.messages:Refresh();

	-- the person's own controls
	local person = (pick and pick.type == "people") and pick.value or nil;
	local stats = archive:stats();
	if person then
		local recorded = archive:isRecorded(person, S.DB.settings.capture.recordNewPeople);
		if recorded then
			H.recordButton:SetText(L.StopRecording);
		else
			H.recordButton:SetText(L.StartRecording);
		end
		local own = archive:person(person) and archive:person(person).days;
		H.keep.spamuraiValue = own or "default";
		B.ShowDropDown(H.keep);
		H.summary:SetText(string.format(L.Summary, stats.people, stats.records));
		H.recordButton:Enable();
		H.deleteAllButton:Enable();
		B.DropDownEnabled(H.keep, true);
	else
		H.recordButton:SetText(L.StartRecording);
		H.keep.spamuraiValue = "default";
		B.ShowDropDown(H.keep);
		H.summary:SetText(string.format(L.Summary, stats.people, stats.records));
        H.manage:Hide();
		H.recordButton:Disable();
		H.deleteAllButton:Disable();
		B.DropDownEnabled(H.keep, false);
	end
end

function H.ShowPerson(name)
	H.view = "people";
	H.pick = { type = "people", value = name };
	H.selected = nil;
	H.ClearSearch();
end

-- /spamurai history <name>: the name exactly, or the first name that contains it
function H.FindPerson(text)
	local archive = S.Archive;
	if not archive then return; end
	local lower = string.lower(U.trim(text));
	if lower == "" then return; end
	local list = archive:peopleList();
	for i = 1, table.getn(list) do
		if string.lower(list[i].name) == lower then H.ShowPerson(list[i].name); return; end
	end
	for i = 1, table.getn(list) do
		if string.find(string.lower(list[i].name), lower, 1, true) then H.ShowPerson(list[i].name); return; end
	end
	S.Print(string.format(L.PersonNotFound, text));
end

function H.Build(page)
	H.page = page;

	-- the search row
	B.Label(page, L.Search, 0, 0, 46, 22);
	H.search = B.EditBox(page, 46, 0, 230, 26, 60);
	S.Skin.Tooltip(H.search, L.SearchTip);
	H.search:SetScript("OnEnterPressed", function()
		H.query = string.lower(U.trim(this:GetText()));
		this:ClearFocus();
		H:Refresh();
	end);
	H.search:SetScript("OnEscapePressed", function()
		this:ClearFocus();
		if H.query ~= "" then
			this:SetText("");
			H.query = "";
			H:Refresh();
		end
	end);

	B.Label(page, L.Channel, 286, 0, 50, 22);
	local items = { { "ALL", L.AllChannels } };
	for i = 1, table.getn(C.KINDS) do
		table.insert(items, { C.KINDS[i], C.KIND_LABELS[C.KINDS[i]] or C.KINDS[i] });
	end
	H.channelMenu = B.DropDownAction(page, 336, 0, 120, items, L.ChannelTip);
	H.channelMenu.spamuraiValue = "ALL";
	H.channelMenu.spamuraiOnPick = function(value)
		H.kind = value or "ALL";
		H:Refresh();
	end;
	B.ShowDropDown(H.channelMenu);

    H.dates=CreateFrame("Frame",nil,page); H.dates:SetWidth(338); H.dates:SetHeight(68);
    H.dates:SetPoint("TOPRIGHT",page,"TOPRIGHT",0,-30); H.dates:SetFrameLevel(page:GetFrameLevel()+12);
    H.dates:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});
    H.dates:SetBackdropColor(.14,.13,.12,1); H.dates:SetBackdropBorderColor(.5,.4,.22,1); H.dates:EnableMouse(true); H.dates:Hide();
    B.Button(page,510,0,132,26,L.DateRange,function() if H.dates:IsShown() then H.dates:Hide(); else H.dates:Show(); end end);
    B.Label(H.dates,L.From,12,-14,40,22); H.from=B.EditBox(H.dates,54,-14,102,22,10);
    B.Label(H.dates,L.To,170,-14,26,22); H.to=B.EditBox(H.dates,202,-14,102,22,10);
	S.Skin.Tooltip(H.from, L.DateTip);
	S.Skin.Tooltip(H.to, L.DateTip);
	local function dateEntered()
		this:ClearFocus();
        if H.ReadDates() then
            H.dates:Hide();
			H:Refresh();
		else
			S.Print(L.BadDate);
		end
	end
	H.from:SetScript("OnEnterPressed", dateEntered);
	H.to:SetScript("OnEnterPressed", dateEntered);
	B.Button(page, 650, 0, 126, 22, L.Clear, function() H.ClearSearch(); end, L.ClearTip);

	-- the left column
	B.Button(page, 0, -36, 72, 20, L.People, function()
		H.view = "people"; H.pick = nil; H.selected = nil; H:Refresh();
	end);
	B.Button(page, 74, -36, 72, 20, L.Guilds, function()
		H.view = "guild"; H.pick = nil; H.selected = nil; H:Refresh();
	end);
	B.Button(page, 148, -36, 72, 20, L.Channels, function()
		H.view = "kind"; H.pick = nil; H.selected = nil; H:Refresh();
	end);
	H.leftList = B.List(page, 0, -60, H.LEFT_W, H.LEFT_ROWS, 28);
    for _,row in ipairs(H.leftList.rows) do
        row.text:ClearAllPoints(); row.text:SetPoint("TOPLEFT",row,"TOPLEFT",5,-1); row.text:SetWidth(160); row.text:SetHeight(14);
        row.right:ClearAllPoints(); row.right:SetPoint("TOPRIGHT",row,"TOPRIGHT",-4,-1); row.right:SetWidth(28); row.right:SetHeight(14);
        row.preview=B.Text(row,"GameFontHighlightSmall","",192,13); row.preview:SetPoint("TOPLEFT",row,"TOPLEFT",5,-14);
        row.preview:SetJustifyH("LEFT"); row.preview:SetTextColor(.66,.63,.58);
    end
    H.sortButton=B.Button(page,0,-376,220,26,L.SortRecent,function()
        S.SetSetting("ui.historySort",S.Setting("ui.historySort")=="name" and "recent" or "name"); H:Refresh();
    end);
	H.leftList.onClick = function(index)
		local entry = H.left[index];
		H.selected = nil;
		if entry then H.pick = { type = H.view, value = entry.value }; end
		H:Refresh();
		H.messages:ScrollToEnd();
	end;
	H.summary = B.Text(page, "GameFontNormalSmall", "", H.LEFT_W, 30);
	H.summary:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -346);
	H.summary:SetJustifyH("LEFT");
	H.summary:SetJustifyV("TOP");
	H.summary:SetTextColor(0.72, 0.72, 0.72);

	-- the right column
	H.header = B.Text(page, "GameFontHighlight", "", H.RIGHT_W, 18);
	H.header:SetPoint("TOPLEFT", page, "TOPLEFT", H.RIGHT_X, -36);
	H.header:SetJustifyH("LEFT");
	H.header:SetJustifyV("MIDDLE");
	H.messages = B.List(page, H.RIGHT_X, -56, H.RIGHT_W, H.MSG_ROWS, H.ROW);
	H.messages.onClick = function(index)
		local id = H.ids[index];
		H.selected = id;
		H:ShowMessage(S.Archive and S.Archive:get(id) or nil);
	end;

	-- the chosen message, whole and with working links
	local back = page:CreateTexture("SpamuraiDetailBack", "BACKGROUND");
	back:SetPoint("TOPLEFT", page, "TOPLEFT", H.RIGHT_X, -332);
	back:SetWidth(H.RIGHT_W);
	back:SetHeight(64);
	back:SetTexture(0, 0, 0, 0.6);
	H.detailScroll = CreateFrame("ScrollFrame", "SpamuraiDetailScroll", page, "UIPanelScrollFrameTemplate");
	H.detailScroll:SetPoint("TOPLEFT", page, "TOPLEFT", H.RIGHT_X, -332);
	H.detailScroll:SetWidth(H.RIGHT_W - 24);
	H.detailScroll:SetHeight(64);
	S.Skin.Scrollbar(H.detailScroll);
	H.detail = CreateFrame("Frame", "SpamuraiDetail", nil);
	H.detail:SetWidth(H.RIGHT_W - 26);
	H.detail:EnableMouse(true);
	H.detailScroll:SetScrollChild(H.detail);
	H.detailMeta = H.detail:CreateFontString("SpamuraiDetailMeta", "OVERLAY", "GameFontNormalSmall");
	H.detailMeta:SetPoint("TOPLEFT", H.detail, "TOPLEFT", 4, -2);
	H.detailMeta:SetWidth(H.RIGHT_W - 34);
	H.detailMeta:SetHeight(14);
	H.detailMeta:SetJustifyH("LEFT");
	H.detailMeta:SetTextColor(0.72, 0.72, 0.72);
	-- Hyperlinks belong to a message frame, not its plain Frame parent.
	H.detailText = CreateFrame("ScrollingMessageFrame", "SpamuraiDetailText", H.detail);
	H.detailText:SetFontObject(GameFontHighlightSmall);
	H.detailText:SetFading(false);
	H.detailText:SetMaxLines(512);
	H.detailText:EnableMouse(true);
	H.detailText:SetPoint("TOPLEFT", H.detail, "TOPLEFT", 4, -18);
	H.detailText:SetWidth(H.RIGHT_W - 34);
	H.detailText:SetHeight(40);
	H.detailText:SetJustifyH("LEFT");
	H.detailText:SetJustifyV("TOP");
	H.detailText:SetScript("OnHyperlinkClick", function()
		local link, text = arg1, arg2;
		if not link then return; end
		if IsShiftKeyDown() and ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
			ChatFrameEditBox:Insert("|cffffffff|H" .. link .. "|h[" .. (text or link) .. "]|h|r");
			return;
		end
		local ok, err = pcall(SetItemRef, link, text, arg3);
		if not ok then S.Print(string.format(L.LinkFailed, tostring(err))); end
	end);
	H.detailText:SetScript("OnHyperlinkEnter", function()
		local link = arg1;
		local head = type(link) == "string" and string.sub(link, 1, 5) or "";
		if head == "item:" or head == "spell" or head == "encha" or head == "quest" then
			GameTooltip:SetOwner(this, "ANCHOR_CURSOR");
			GameTooltip:SetHyperlink(link);
			GameTooltip:Show();
		end
	end);
	H.detailText:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide(); end);

    H.manage=CreateFrame("Frame",nil,page); H.manage:SetWidth(400); H.manage:SetHeight(212);
    H.manage:SetPoint("TOPRIGHT",page,"TOPRIGHT",0,-190); H.manage:SetFrameLevel(page:GetFrameLevel()+12);
    H.manage:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});
    H.manage:SetBackdropColor(.14,.13,.12,1); H.manage:SetBackdropBorderColor(.5,.4,.22,1); H.manage:EnableMouse(true); H.manage:Hide();
    H.manageTitle=B.Heading(H.manage,L.PlayerSettings,16,-12,330);
    B.Button(H.manage,360,-8,28,24,"X",function() H.manage:Hide(); end);
    H.manageButton=B.Button(page,438,-420,160,28,L.PlayerSettings,function()
        local name=H.CopyTarget(); if not name then return; end
        if not H.pick or H.pick.type~="people" then H.ShowPerson(name); end
        if H.manage:IsShown() then H.manage:Hide(); else H.manage:Show(); end
    end);
    page:SetScript("OnHide",function() H.manage:Hide(); H.dates:Hide(); end);
	-- the person's controls
	H.copyButton=B.Button(page, 252, -420, 174, 28, L.Export, function()
		if H.CopyTarget() then H.CopyPlayer(); return; end
		H.ReadDates();
		H:Refresh();
		local records = {};
		for i = 1, table.getn(H.ids) do records[i] = S.Archive:get(H.ids[i]); end
		if table.getn(records) == 0 then S.Print(L.ExportEmpty); return; end
		S.ExportDialog.Open(records);
	end);
	H.rangeButton = B.Button(H.manage, 16, -114, 176, 26, L.DeleteRange, function()
		local name = H.pick and H.pick.type == "people" and H.pick.value or nil;
		if not name then return; end
		if not H.ReadDates() then return; end
		if not H.fromDay and not H.toDay then return; end
		confirmPerson("SPAMURAI_DELETE_RANGE", name);
	end, L.DateTip);
	H.deleteAllButton = B.Button(H.manage, 204, -114, 176, 26, L.DeleteAll, function()
		local name = H.pick and H.pick.type == "people" and H.pick.value or nil;
		if not name then return; end
		confirmPerson("SPAMURAI_DELETE_PERSON", name);
	end);
	B.Label(H.manage, L.KeepFor, 16, -76, 80, 22);
	H.keep = B.DropDownAction(H.manage, 104, -76, 170, KEEP_ITEMS, L.KeepForTip);
	H.keep.spamuraiOnPick = function(value)
		local name = H.pick and H.pick.type == "people" and H.pick.value or nil;
		local archive = S.Archive;
		if not name or not archive then return; end
		archive:setPersonDays(name, value ~= "default" and value or nil);
		archive:prune(S.Clock.time(), S.DB.settings.retention.days, true);
		H:Refresh();
	end;
	H.recordButton = B.Button(H.manage, 16, -40, 116, 26, L.StartRecording, function()
		local name = H.pick and H.pick.type == "people" and H.pick.value or nil;
		local archive = S.Archive;
		if not name or not archive then return; end
		if archive:isRecorded(name, S.DB.settings.capture.recordNewPeople) then
			archive:setRecord(name, false);
			S.Print(string.format(L.RecordingStoppedFor, name));
		else
			archive:setRecord(name, true);
			S.Print(string.format(L.RecordingStartedFor, name));
		end
		H:Refresh();
	end);
	H.whisperButton = B.Button(page, 610, -420, 166, 28, L.WhisperOpen, function()
		local name = H.CopyTarget();
		if name then S.WhisperTabs.Open(name, true); end
	end);

	B.Note(H.manage, L.HistoryHint, 16, -152, 368);

	-- the game's confirmation windows
	StaticPopupDialogs["SPAMURAI_DELETE_PERSON"] = {
		text = L.ConfirmDeleteAll,
		button1 = L.ConfirmYes,
		button2 = L.ConfirmNo,
		OnAccept = function(data)
			local name = confirmedName(data);
			local archive = S.Archive;
			if name and archive then
				local removed = archive:deletePerson(name);
				S.Print(string.format(L.DeletedAllFor, removed, name));
			end
			H.selected = nil;
			H.ShowMessage(nil);
			H:Refresh();
			-- 1.12 keeps the window open when OnAccept returns something: so
			-- this returns nothing, whatever the calls above return
			return nil;
		end,
		timeout = 0,
		whileDead = 1,
		hideOnEscape = 1,
	};
	StaticPopupDialogs["SPAMURAI_DELETE_RANGE"] = {
		text = L.ConfirmDeleteRange,
		button1 = L.ConfirmYes,
		button2 = L.ConfirmNo,
		OnAccept = function(data)
			local name = confirmedName(data);
			local archive = S.Archive;
			if name and archive then
				local removed = archive:deletePerson(name, H.fromDay, H.toDay);
				S.Print(string.format(L.DeletedRange, removed, name));
			end
			H.selected = nil;
			H.ShowMessage(nil);
			H:Refresh();
			-- 1.12 keeps the window open when OnAccept returns something: so
			-- this returns nothing, whatever the calls above return
			return nil;
		end,
		timeout = 0,
		whileDead = 1,
		hideOnEscape = 1,
	};

	-- New messages show up while the tab is open: once a second for one
	-- person, more slowly where every stored message has to be looked at.
	page:SetScript("OnUpdate", function()
		local wait = 1;
		if not (H.pick and H.pick.type == "people") then wait = 3; end
		if (GetTime() - H.lastUpdate) < wait then return; end
		local count = S.Archive and S.Archive:recordCount() or -1;
		if count ~= H.lastCount then H:Refresh(); end
	end);
end
