-- Opt-in conversation views in the client's own dock. No replacement chat
-- frames, auto-sending, or changes to the user's existing message groups.
-- Native window API contracts: published 1.12.1 FloatingChatFrame.lua and
-- ChatFrame.lua. Saved ownership is per character, like native chat layouts.
local S = Spamurai;
local W = { windows = {}, HISTORY_LIMIT = 500 };
S.WhisperTabs = W;

local function title(name) return "W: " .. name; end
local function frameAt(id) return getglobal("ChatFrame" .. id); end
local function validName(name)
	return type(name) == "string" and string.len(name) > 0 and string.len(name) <= 64
		and not string.find(name, "[%s|%c]");
end
W.ValidName = validName;

local function ready()
	return type(NUM_CHAT_WINDOWS) == "number" and type(GetChatWindowInfo) == "function"
		and type(FCF_DockFrame) == "function" and type(FCF_SelectDockFrame) == "function"
		and type(FCF_SetWindowName) == "function" and type(FCF_SetWindowColor) == "function"
		and type(FCF_SetWindowAlpha) == "function" and type(SetChatWindowShown) == "function"
		and type(FCF_UnDockFrame) == "function" and type(FCF_DockUpdate) == "function"
		and type(ChatFrame_RemoveAllMessageGroups) == "function"
		and type(ChatFrame_RemoveAllChannels) == "function";
end

local function saved()
	if type(SpamuraiWhisperTabs) ~= "table" then SpamuraiWhisperTabs = {}; end
	return SpamuraiWhisperTabs;
end

local function owns(id, name)
	if not validName(name) or not frameAt(id) then return false; end
	local label, _, _, _, _, _, shown = GetChatWindowInfo(id);
	return type(label) == "string" and string.lower(label) == string.lower(title(name))
		and (shown or frameAt(id).isDocked) and true or false;
end

local function currentName(frame)
	local name = frame.spamuraiWhisperName;
	if S.Setting("ui.whisperTabs") and owns(frame:GetID(), name) then return name; end
	return nil;
end

local function prepare(frame)
	if not frame then return; end
	local name = currentName(frame);
	local box = frame.editBox;
	if not name or not box then return; end
	if not box.spamuraiWhisperRestore then
		box.spamuraiWhisperRestore = { chatType = box.chatType, stickyType = box.stickyType, tellTarget = box.tellTarget };
	end
	box.chatType, box.tellTarget = "WHISPER", name;
	if type(ChatEdit_UpdateHeader) == "function" then ChatEdit_UpdateHeader(box); end
end

local function restoreBox(box)
	local old = box.spamuraiWhisperRestore;
	if not old then return; end
	box.chatType, box.stickyType, box.tellTarget = old.chatType, old.stickyType, old.tellTarget;
	box.spamuraiWhisperRestore = nil;
	if type(ChatEdit_UpdateHeader) == "function" then ChatEdit_UpdateHeader(box); end
end

local function hookBox(frame)
	local box = frame.editBox;
	if not box or box.spamuraiWhisperHooks then return; end
	box.spamuraiWhisperHooks = true;
	-- Vanilla has ONE shared edit box for every native chat window. Resolve
	-- its selected tab at the time of input; never bind it to the last peer.
	local function selected()
		if box == ChatFrameEditBox then return SELECTED_CHAT_FRAME or SELECTED_DOCK_FRAME; end
		return frame;
	end
	local originalShow = box:GetScript("OnShow");
	box:SetScript("OnShow", function()
		local target = selected();
		if target and currentName(target) then prepare(target); else restoreBox(box); end
		if originalShow then return originalShow(); end
	end);
	local originalEnter = box:GetScript("OnEnterPressed");
	box:SetScript("OnEnterPressed", function()
		if string.sub(box:GetText() or "", 1, 1) ~= "/" then
			local target = selected();
			if target and currentName(target) then prepare(target); else restoreBox(box); end
		end
		if originalEnter then return originalEnter(); end
	end);
end

local function claim(id, name)
	local frame = frameAt(id);
	frame.spamuraiWhisperName = name;
	saved()[id] = name;
	W.windows[string.lower(name)] = frame;
	ChatFrame_RemoveAllMessageGroups(frame);
	ChatFrame_RemoveAllChannels(frame);
	frame:SetMaxLines(W.HISTORY_LIMIT);
	if not frame.spamuraiWhisperHooks then
		frame.spamuraiWhisperHooks = true;
		local originalEvent = frame:GetScript("OnEvent");
		frame:SetScript("OnEvent", function()
			if currentName(frame) then
				-- Native layout/color updates still run. Only our deduplicated
				-- whisper feed supplies visible conversation lines.
				if event ~= "UPDATE_CHAT_WINDOWS" and event ~= "UPDATE_CHAT_COLOR"
					and event ~= "PLAYER_ENTERING_WORLD" then return; end
			end
			if originalEvent then return originalEvent(); end
		end);
	end
	hookBox(frame);
	local tab = getglobal(frame:GetName() .. "Tab");
	if tab and not tab.spamuraiWhisperHooks then
		tab.spamuraiWhisperHooks = true;
		tab:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonUp", "MiddleButtonUp");
		local originalClick = tab:GetScript("OnClick");
		tab:SetScript("OnClick", function()
			local peer = currentName(frame);
			if peer and arg1 == "MiddleButton" then W.Close(peer); return; end
			if peer and arg1 == "RightButton" then W.Menu(frame, peer); return; end
			if originalClick then return originalClick(); end
		end);
		local originalEnter = tab:GetScript("OnEnter");
		tab:SetScript("OnEnter", function()
			if originalEnter then originalEnter(); end
			if currentName(frame) then
				GameTooltip:SetOwner(tab, "ANCHOR_TOP");
				GameTooltip:SetText(S.L.WhisperTabHelp); GameTooltip:Show();
			end
		end);
		local originalLeave = tab:GetScript("OnLeave");
		tab:SetScript("OnLeave", function()
			GameTooltip:Hide(); if originalLeave then return originalLeave(); end
		end);
	end
	return frame;
end

local function append(frame, rec)
	local direction = rec.o == 1 and "To " or "From ";
	local timestamp = S.Clock.date("%m-%d %H:%M", rec.t);
	local link = "|Hplayer:" .. rec.s .. "|h[" .. rec.s .. "]|h";
	local text = "[" .. timestamp .. "] " .. direction .. link .. ": " .. S.Live.DisplayText(rec.m);
	local color = ChatTypeInfo and ChatTypeInfo.WHISPER or {};
	frame:AddMessage(text, color.r or 1, color.g or 0.5, color.b or 1);
end

function W.Replay(frame, name, excludeId)
	frame:Clear();
	if not S.Archive then return; end
	local records = S.Archive:recordsOf(name);
	if table.getn(records) == 0 then
		for _, person in ipairs(S.Archive:peopleList()) do
			if string.lower(person.name) == string.lower(name) then
				records = S.Archive:recordsOf(person.name); break;
			end
		end
	end
	local selected = {};
	for i = 1, table.getn(records) do
		local rec = records[i];
		if rec.k == "WHISPER" and rec.c == S.Init.PlayerName() and rec.i ~= excludeId then
			local last = selected[table.getn(selected)];
			-- Only old, unmarked records are grouped in this view. The archive
			-- stays intact; new genuine same-second repetitions stay visible.
			local legacyDuplicate = last and not last.wv and not rec.wv and last.t == rec.t
				and last.s == rec.s and last.c == rec.c and last.o == rec.o and last.m == rec.m;
			if not legacyDuplicate then table.insert(selected, rec); end
		end
	end
	for i = math.max(1, table.getn(selected) - W.HISTORY_LIMIT + 1), table.getn(selected) do
		append(frame, selected[i]);
	end
end

local function find(name)
	local frame = W.windows[string.lower(name)];
	if frame and owns(frame:GetID(), name) then return frame; end
	W.windows[string.lower(name)] = nil;
	return nil;
end

function W.Open(name, select, excludeId)
	if not S.Setting("ui.whisperTabs") then S.Print(S.L.WhisperEnable); return nil; end
	if not validName(name) then return nil; end
	if not ready() then
		if not W.unavailableWarned then S.Print(S.L.WhisperUnavailable); W.unavailableWarned = true; end
		return nil;
	end
	local frame = find(name);
	if not frame then
		local free = nil;
		for id = 3, NUM_CHAT_WINDOWS do
			local candidate = frameAt(id);
			local _, _, _, _, _, _, shown = GetChatWindowInfo(id);
			-- pfUI reserves frame 3 for the right-side Loot & Spam panel.
			if candidate and not shown and not candidate.isDocked and not (pfUI and id == 3) then
				free = id; break;
			end
		end
		if not free then
			if not W.fullWarned then S.Print(S.L.WhisperFull); W.fullWarned = true; end
			return nil;
		end
		W.fullWarned = false;
		frame = frameAt(free);
		local previous = SELECTED_DOCK_FRAME;
		FCF_SetWindowName(frame, title(name));
		FCF_SetWindowColor(frame, 0, 0, 0);
		FCF_SetWindowAlpha(frame, 0.2);
		claim(free, name);
		frame:Show();
		getglobal(frame:GetName() .. "Tab"):Show();
		SetChatWindowShown(free, 1);
		FCF_DockFrame(frame);
		W.Replay(frame, name, excludeId);
		if not select and previous then FCF_SelectDockFrame(previous); end
	end
	if select then
		SELECTED_CHAT_FRAME = frame;
		FCF_SelectDockFrame(frame);
	end
	return frame;
end

function W.Deliver(msg, recordId)
	if not S.Setting("ui.whisperTabs") then return; end
	local frame = find(msg.sender);
	local person = S.Archive and S.Archive:person(msg.sender);
	local autoOpen = not (person and person.w and person.w.tabs == false);
	if not frame and not msg.out and autoOpen then frame = W.Open(msg.sender, false, recordId); end
	if not frame then return; end
	append(frame, { t = msg.time, s = msg.sender, m = msg.message, o = msg.out and 1 or nil });
	if not msg.out and type(FCF_FlashTab) == "function" then
		local previous = this; this = frame;
		pcall(FCF_FlashTab);
		this = previous;
	end
end

function W.Menu(frame, name)
	if not W.menu then W.menu = CreateFrame("Frame", "SpamuraiWhisperMenu", UIParent, "UIDropDownMenuTemplate"); end
	UIDropDownMenu_Initialize(W.menu, function()
		local close = {}; close.text = S.L.WhisperClose; close.notCheckable = 1;
		close.func = function() W.Close(name); end; UIDropDownMenu_AddButton(close, 1);
		local settings = {}; settings.text = S.L.WhisperSettings; settings.notCheckable = 1;
		settings.func = function() W.Settings(name); end; UIDropDownMenu_AddButton(settings, 1);
	end);
	ToggleDropDownMenu(1, nil, W.menu, frame:GetName() .. "Tab", 0, 0);
end

function W.Settings(name)
	S.WhispersTab.Settings(name);
end

local function closeFrame(frame)
	local previous = SELECTED_DOCK_FRAME;
	if SELECTED_CHAT_FRAME == frame and frame.editBox and frame.editBox.spamuraiWhisperRestore then
		frame.editBox:SetText(""); frame.editBox:Hide(); restoreBox(frame.editBox);
	end
	FCF_UnDockFrame(frame); SetChatWindowShown(frame:GetID(), nil);
	frame:Hide(); frame:Clear(); getglobal(frame:GetName() .. "Tab"):Hide();
	if previous and previous ~= frame then FCF_SelectDockFrame(previous); end
	if SELECTED_CHAT_FRAME == frame then SELECTED_CHAT_FRAME = SELECTED_DOCK_FRAME; end
end

function W.Close(name)
	if not ready() then return; end
	local frame = find(name);
	if not frame then return; end
	local id = frame:GetID();
	closeFrame(frame);
	W.windows[string.lower(name)] = nil; saved()[id] = nil;
	FCF_DockUpdate();
end

function W.Error(err)
	W.lastError = tostring(err);
	if not W.errorWarned then W.errorWarned = true; S.Print(S.L.WhisperError); end
end

function W.Apply()
	if not ready() then
		if S.Setting("ui.whisperTabs") and not W.unavailableWarned then
			W.unavailableWarned = true; S.Print(S.L.WhisperUnavailable);
		end
		return;
	end
	local enabled = S.Setting("ui.whisperTabs");
	local clean = {};
	for id = 3, NUM_CHAT_WINDOWS do
		local name = saved()[id];
		if not (pfUI and id == 3) and owns(id, name) then
			local frame = frameAt(id);
			if enabled then
				clean[id] = name;
				if not find(name) then claim(id, name); W.Replay(frame, name); end
			else
				closeFrame(frame);
			end
		end
	end
	SpamuraiWhisperTabs = clean;
	if not enabled then
		W.windows = {};
		if ChatFrameEditBox then restoreBox(ChatFrameEditBox); end
		FCF_DockUpdate();
	end
	if not W.events then
		W.events = CreateFrame("Frame", "SpamuraiWhisperEvents", UIParent);
		W.events:SetScript("OnEvent", function()
			local ok, err = pcall(S.Live.Handle, event, "WHISPER", this);
			if not ok then S.Live.OnError(err); end
		end);
	end
	W.events:UnregisterAllEvents();
	if enabled then
		-- Whispers still arrive if the user routes them away from General.
		W.events:RegisterEvent("CHAT_MSG_WHISPER");
		W.events:RegisterEvent("CHAT_MSG_WHISPER_INFORM");
	end
end
