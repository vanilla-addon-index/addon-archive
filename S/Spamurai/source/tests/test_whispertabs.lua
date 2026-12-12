-- Focused native-window contract model, not an in-game rendering test.
return function(M, ROOT, step, check, equals, say)
local state, sent, originalShows, originalEvents = {}, {}, 0, 0;
local S = Spamurai;
local function nativeWindows(previous)
	NUM_CHAT_WINDOWS = 7;
	state = previous or {
		{ name = "General", shown = true, docked = true },
		{ name = "Combat Log", shown = true, docked = true },
		{ name = "Loot & Spam", shown = true },
		{ name = "World", shown = true, docked = true },
		{ name = "", shown = false }, { name = "", shown = false }, { name = "", shown = false },
	};
	ChatFrameEditBox = M.newObject("EditBox", "ChatFrameEditBox", UIParent);
	ChatFrameEditBox.chatType, ChatFrameEditBox.stickyType = "SAY", "SAY";
	ChatFrameEditBox:SetScript("OnShow", function() originalShows = originalShows + 1; end);
	ChatFrameEditBox:SetScript("OnEnterPressed", function()
		table.insert(sent, { text = this:GetText(), kind = this.chatType, peer = this.tellTarget });
		this.stickyType = this.chatType; this:SetText(""); this:Hide();
	end);
	for id = 1, NUM_CHAT_WINDOWS do
		local f = M.newObject("ScrollingMessageFrame", "ChatFrame" .. id, UIParent);
		f:SetID(id); f.isDocked = state[id].docked; f.editBox = ChatFrameEditBox;
		f:SetScript("OnEvent", function() originalEvents = originalEvents + 1; end);
		local tab = M.newObject("Button", "ChatFrame" .. id .. "Tab", UIParent);
		if not state[id].shown then f:Hide(); tab:Hide(); end
	end
	DEFAULT_CHAT_FRAME = ChatFrame1;
	SELECTED_CHAT_FRAME, SELECTED_DOCK_FRAME = ChatFrame1, ChatFrame1;
	pfUI = { api = {} }; -- frame 3 belongs to its separate right-side panel
	ChatTypeInfo = { WHISPER = { r = 1, g = 0.5, b = 1 } };
	GetChatWindowInfo = function(id)
		local entry = state[id];
		return entry.name, 12, 1, 1, 1, 0.2, entry.shown;
	end;
	FCF_SetWindowName = function(frame, name) state[frame:GetID()].name = name; end;
	FCF_SetWindowColor = function() end;
	FCF_SetWindowAlpha = function() end;
	SetChatWindowShown = function(id, shown) state[id].shown = shown and true or false; end;
	FCF_SelectDockFrame = function(frame) SELECTED_DOCK_FRAME = frame; end;
	FCF_DockFrame = function(frame)
		frame.isDocked = true; state[frame:GetID()].docked = true; FCF_SelectDockFrame(frame);
	end;
	FCF_UnDockFrame = function(frame)
		frame.isDocked = nil; state[frame:GetID()].docked = nil;
		FCF_SelectDockFrame(ChatFrame1);
	end;
	FCF_DockUpdate = function() end;
	ChatFrame_RemoveAllMessageGroups = function(frame) frame.messageTypeList = {}; end;
	ChatFrame_RemoveAllChannels = function(frame) frame.channelList = {}; end;
	ChatEdit_UpdateHeader = function(box) box.headerTarget = box.tellTarget; end;
	FCF_FlashTab = function() this.testFlashes = (this.testFlashes or 0) + 1; end;
	ToggleDropDownMenu = function(level, value, menu)
		equals(level, 1, "native whisper dropdown opens at level 1");
		M.menus = {}; menu.menuFill();
	end;
end
local alice, bob;
step("whisper tabs: opt-in, replay, two peers and cross-frame deduplication", function()
	nativeWindows(); SpamuraiWhisperTabs = {};
	S.Config.ResetSettings(S.DB);
	ChatFrame_OnEvent = function() return "native-path"; end;
	S.ChatHook.active = false; S.ChatHook.Install();
	equals(S.Setting("ui.whisperTabs"), false, "whisper tabs default off");
	say("CHAT_MSG_WHISPER", "saved incoming", "TabAlice");
	say("CHAT_MSG_WHISPER_INFORM", "saved outgoing", "TabAlice");
	say("CHAT_MSG_GUILD", "guild line must not enter this conversation", "TabAlice");
	say("CHAT_MSG_WHISPER", "another character's private conversation", "TabAlice");
	local records = S.Archive:recordsOf("TabAlice"); records[table.getn(records)].c = "AnotherAlt";
	equals(state[5].shown, false, "off means no native window is created");
	S.SetSetting("ui.whisperTabs", true); S.ApplySetting("ui.whisperTabs");
	check(S.WhisperTabs.events.events.CHAT_MSG_WHISPER, "the opt-in listener also receives whispers routed away from General");
	local before = S.Archive:recordCount();
	equals(say("CHAT_MSG_WHISPER", "new incoming", "TabAlice"), "native-path", "normal chat still receives the live message");
	alice = S.WhisperTabs.windows.tabalice;
	check(alice ~= nil and alice.isDocked, "incoming whisper opens a docked conversation");
	equals(alice:GetID(), 5, "General, Combat Log, right Loot & Spam and World are preserved");
	equals(table.getn(alice.messages), 3, "replay includes both whisper directions and the live message once");
	check(string.find(alice.messages[1], "saved incoming", 1, true), "earlier incoming whisper appears");
	check(string.find(alice.messages[2], "To ", 1, true), "earlier outgoing whisper has its direction");
	equals(SELECTED_DOCK_FRAME, ChatFrame1, "incoming conversations do not steal the selected tab");
	check(not ChatFrameEditBox:HasFocus(), "incoming messages do not focus a typing box");
	M.fireEvent(S.WhisperTabs.events, "CHAT_MSG_WHISPER", "new incoming", "TabAlice");
	equals(table.getn(alice.messages), 3, "the dedicated listener does not append the same event twice");
	equals(S.Archive:recordCount(), before + 1, "the message is recorded once across both delivery paths");
	say("CHAT_MSG_WHISPER", "Bob conversation", "TabBob");
	bob = S.WhisperTabs.windows.tabbob;
	equals(bob:GetID(), 6, "a second person gets a different tab");
	equals(table.getn(bob.messages), 1, "Bob's tab contains only Bob's message");
	equals(table.getn(alice.messages), 3, "Bob's message never enters Alice's tab");
	equals(S.WhisperTabs.Open("tabalice", false), alice, "case-insensitive manual names reuse the same player tab");
	equals(state[7].shown, false, "case changes cannot create duplicate conversations");
	check(alice.testFlashes > 0 and bob.testFlashes > 0, "incoming messages request native tab flashing");
	equals(state[3].name, "Loot & Spam", "the right chat window keeps its name");
	equals(ChatFrame3.isDocked, nil, "the right chat window stays separate");
end);
step("whisper tabs: drifting callback clocks and real rapid repeats", function()
	local before = S.Archive:recordCount(); local lines = table.getn(alice.messages);
	local oldThis = this; this = ChatFrame1;
	say("CHAT_MSG_WHISPER", "clock-drift regression", "TabAlice"); this = oldThis;
	M.clock = M.clock + 0.001;
	M.fireEvent(S.WhisperTabs.events, "CHAT_MSG_WHISPER", "clock-drift regression", "TabAlice");
	M.clock = M.clock + 0.001;
	this = ChatFrame2; ChatFrame_OnEvent("CHAT_MSG_WHISPER"); this = oldThis;
	equals(S.Archive:recordCount(), before + 1, "three frames with different clock values record one PM");
	equals(table.getn(alice.messages), lines + 1, "the same event is displayed once");
	M.clock = M.clock + 0.001;
	this = ChatFrame1; ChatFrame_OnEvent("CHAT_MSG_WHISPER"); this = oldThis;
	M.clock = M.clock + 0.001;
	M.fireEvent(S.WhisperTabs.events, "CHAT_MSG_WHISPER", "clock-drift regression", "TabAlice");
	equals(S.Archive:recordCount(), before + 2, "a genuinely repeated PM from the first source is preserved");
	equals(table.getn(alice.messages), lines + 2, "rapid identical PMs are both shown");
	M.clock = M.clock + 0.001;
	M.fireEvent(S.WhisperTabs.events, "CHAT_MSG_WHISPER", "listener-first regression", "TabAlice");
	M.clock = M.clock + 0.001;
	arg1, arg2 = "listener-first regression", "TabAlice";
	this = ChatFrame1; ChatFrame_OnEvent("CHAT_MSG_WHISPER"); this = oldThis;
	equals(S.Archive:recordCount(), before + 3, "listener-first delivery is also recorded once");
	local replay = M.newObject("ScrollingMessageFrame", nil, UIParent);
	S.WhisperTabs.Replay(replay, "TabAlice"); local repeats = 0;
	for _, line in ipairs(replay.messages) do
		if string.find(line, "clock-drift regression", 1, true) then repeats = repeats + 1; end
	end
	equals(repeats, 2, "replay keeps real new identical same-second messages");
end);
step("whisper tabs: legacy duplicate display preserves original records", function()
	local stamp = S.Clock.time();
	for i = 1, 2 do
		S.Archive:record({ kind = "WHISPER", sender = "LegacyDuplicate", message = "old duplicated row",
			time = stamp, day = S.Util.dayOf(stamp), char = S.Init.PlayerName(), recordNewPeople = true,
			caps = S.DB.settings.retention, days = S.DB.settings.retention.days });
	end
	local replay = M.newObject("ScrollingMessageFrame", nil, UIParent);
	S.WhisperTabs.Replay(replay, "LegacyDuplicate");
	equals(table.getn(replay.messages), 1, "identical adjacent legacy rows are grouped in conversation display");
	equals(table.getn(S.Archive:recordsOf("LegacyDuplicate")), 2, "legacy source records remain intact");
end);
step("whisper tabs: shared editor targets the selected player and preserves native handlers", function()
	SELECTED_CHAT_FRAME = alice; FCF_SelectDockFrame(alice);
	ChatFrameEditBox:Show();
	equals(ChatFrameEditBox.tellTarget, "TabAlice", "opening the shared editor in Alice's tab targets Alice");
	ChatFrameEditBox:SetText("reply to Alice"); M.fire("OnEnterPressed", ChatFrameEditBox);
	equals(sent[1].peer, "TabAlice", "the native send handler receives Alice as recipient");
	equals(sent[1].kind, "WHISPER", "normal text is a whisper");
	SELECTED_CHAT_FRAME = bob; FCF_SelectDockFrame(bob); ChatFrameEditBox:Show();
	ChatFrameEditBox:SetText("reply to Bob"); M.fire("OnEnterPressed", ChatFrameEditBox);
	equals(sent[2].peer, "TabBob", "switching tabs changes the recipient instead of retaining Alice");
	SELECTED_CHAT_FRAME = ChatFrame1; FCF_SelectDockFrame(ChatFrame1); ChatFrameEditBox:Show();
	equals(ChatFrameEditBox.chatType, "SAY", "General restores the ordinary editor mode");
	ChatFrameEditBox:SetText("normal chat"); M.fire("OnEnterPressed", ChatFrameEditBox);
	equals(sent[3].kind, "SAY", "General text is not accidentally sent to the last peer");
	SELECTED_CHAT_FRAME = alice; FCF_SelectDockFrame(alice); ChatFrameEditBox:Show();
	ChatFrameEditBox:SetText("/g explicit guild command"); M.fire("OnEnterPressed", ChatFrameEditBox);
	equals(sent[4].text, "/g explicit guild command", "slash commands reach the original parser unchanged");
	equals(originalShows, 4, "the editor's previous OnShow handler is called once per show");
	local n = table.getn(alice.messages);
	say("CHAT_MSG_WHISPER_INFORM", "reply echoed by the server", "TabAlice");
	equals(table.getn(alice.messages), n + 1, "sent whisper echo appears in its conversation");
	local count = originalEvents;
	M.fireEvent(alice, "CHAT_MSG_GUILD", "not a whisper", "Somebody");
	equals(originalEvents, count, "managed windows exclude unrelated native chat events");
	M.fireEvent(alice, "UPDATE_CHAT_WINDOWS");
	equals(originalEvents, count + 1, "native layout updates still reach the previous handler");
end);
step("whisper tabs: right-click player settings and whisper-only preferences", function()
	M.fire("OnClick", getglobal(alice:GetName() .. "Tab"), "RightButton");
	equals(M.menus[1].text, S.L.WhisperClose, "right-click offers Close first");
	equals(M.menus[2].text, S.L.WhisperSettings, "player settings remain available in the same menu");
	M.menus[2].func();
	equals(S.UI.current, "whispers", "right-click opens the main Whispers page");
	equals(S.WhispersTab.mode, "settings", "the player's whisper options open inside the main Whispers page");
	equals(S.SettingsTab.whisperPlayer, "TabAlice", "the clicked player is selected");
	local menus = S.SettingsTab.whisperMenus;
	menus.record.spamuraiOnPick("off");
	local before = S.Archive:recordCount();
	say("CHAT_MSG_WHISPER", "not saved for this player", "TabAlice");
	equals(S.Archive:recordCount(), before, "per-player whisper recording can be disabled");
	say("CHAT_MSG_GUILD", "still save this player's guild chat", "TabAlice");
	equals(S.Archive:recordCount(), before + 1, "whisper preferences do not disable guild history");
	menus.record.spamuraiOnPick("default");
	menus.tabs.spamuraiOnPick("off");
	SELECTED_CHAT_FRAME = bob; FCF_SelectDockFrame(bob);
	M.fire("OnClick", getglobal(alice:GetName() .. "Tab"), "RightButton");
	M.menus[1].func();
	equals(SELECTED_DOCK_FRAME, bob, "closing an inactive person tab preserves the active conversation");
	equals(table.getn(alice.messages), 0, "closed private chat buffers are cleared before slot reuse");
	say("CHAT_MSG_WHISPER", "no automatic player tab", "TabAlice");
	equals(S.WhisperTabs.windows.tabalice, nil, "auto-open can be disabled for just this player");
	check(S.WhisperTabs.windows.tabbob ~= nil, "another player's tab remains");
	alice = S.WhisperTabs.Open("TabAlice", true);
	check(alice ~= nil, "a conversation can still be opened manually");
	menus.tabs.spamuraiOnPick("default");
	menus.days.spamuraiOnPick(7);
	equals(S.Archive:person("TabAlice").w.days, 7, "per-player whisper retention is saved");
	menus.days.spamuraiOnPick("default");
	ChatFrameEditBox:Show(); ChatFrameEditBox:SetText("unsent private draft");
	M.fire("OnClick", getglobal(alice:GetName() .. "Tab"), "MiddleButton");
	equals(ChatFrameEditBox:GetText(), "", "closing the active conversation cannot reroute its draft to General");
	equals(S.WhisperTabs.windows.tabalice, nil, "middle-click closes the individual player tab");
	equals(SpamuraiWhisperTabs[alice:GetID()], nil, "closing removes restore ownership so the tab stays closed");
	S.WhisperTabs.Apply();
	equals(S.WhisperTabs.windows.tabalice, nil, "applying settings cannot reopen the closed conversation");
	alice = S.WhisperTabs.Open("TabAlice", true);
end);
step("whisper tabs: caps, stopped recording, failure isolation and reopening", function()
	local before = S.Archive:recordCount();
	S.SetSetting("capture.enabled", false);
	say("CHAT_MSG_WHISPER", "visible but not recorded", "TabAlice");
	equals(S.Archive:recordCount(), before, "display does not bypass a disabled recording preference");
	check(string.find(alice.messages[table.getn(alice.messages)], "visible but not recorded", 1, true), "the live conversation still works with recording off");
	S.SetSetting("capture.enabled", true);
	state[7].name, state[7].shown = "Another user window", true;
	equals(say("CHAT_MSG_WHISPER", "no free tab", "TabCarol"), "native-path", "full native slots still allow normal chat delivery");
	equals(state[7].name, "Another user window", "no user window is overwritten to make room");
	equals(S.WhisperTabs.windows.tabcarol, nil, "no unmanaged fallback tab is created");
	state[5].shown, state[5].docked, alice.isDocked = false, nil, nil;
	say("CHAT_MSG_WHISPER", "reopened incoming", "TabAlice");
	alice = S.WhisperTabs.windows.tabalice;
	equals(alice:GetID(), 5, "closing a person tab frees its slot for reopening");
	check(string.find(alice.messages[1], "saved incoming", 1, true), "reopening replays retained history");
	local matches = 0;
	for _, line in ipairs(alice.messages) do
		if string.find(line, "reopened incoming", 1, true) then matches = matches + 1; end
	end
	equals(matches, 1, "the reopening message is not duplicated by replay");
	local old = bob.AddMessage;
	bob.AddMessage = function() error("simulated renderer failure"); end;
	before = S.Archive:recordCount(); local errors = S.Status.errors;
	equals(say("CHAT_MSG_WHISPER", "renderer failed but message must survive", "TabBob"), "native-path", "renderer failure leaves normal chat working");
	equals(S.Archive:recordCount(), before + 1, "renderer failure does not lose or duplicate the archived message");
	equals(S.Status.errors, errors, "a conversation renderer error does not disable chat filtering");
	bob.AddMessage = old;
end);
step("whisper tabs: reload ownership and disabling preserve unrelated windows and archives", function()
	local before = S.Archive:recordCount();
	local loaded = S.Config.Load(S.Util.deepcopy(S.DB));
	equals(loaded.settings.ui.whisperTabs, true, "the opt-in setting survives a saved-database reload");
	nativeWindows(state);
	dofile(ROOT .. "Adapter/WhisperTabs.lua");
	S.WhisperTabs.Apply();
	alice, bob = S.WhisperTabs.windows.tabalice, S.WhisperTabs.windows.tabbob;
	check(alice and bob, "per-character ownership restores both conversations after reload");
	check(table.getn(alice.messages) > 0 and table.getn(bob.messages) > 0, "restored tabs replay saved whispers");
	equals(S.Archive:recordCount(), before, "history replay never becomes newly recorded chat");
	equals(state[7].name, "Another user window", "reload leaves unrelated windows untouched");
	SpamuraiWhisperTabs[7] = "Tampered";
	S.WhisperTabs.Apply();
	equals(SpamuraiWhisperTabs[7], nil, "a mismatched ownership entry cannot claim an existing user window");
	S.SetSetting("ui.whisperTabs", false); S.ApplySetting("ui.whisperTabs");
	equals(state[5].shown, false, "disabling closes Spamurai's Alice window");
	equals(state[6].shown, false, "disabling closes Spamurai's Bob window");
	check(state[1].shown and state[3].shown and state[4].shown and state[7].shown, "General, World, right chat and other user windows remain");
	equals(S.Archive:recordCount(), before, "closing tabs keeps the stored archive");
	equals(S.WhisperTabs.events.events.CHAT_MSG_WHISPER, nil, "disabling unregisters the extra listener");
	GetChatWindowInfo = nil;
	S.SetSetting("ui.whisperTabs", true);
	S.WhisperTabs.Apply();
	equals(S.WhisperTabs.Open("TabAlice", true), nil, "unsupported chat APIs degrade without raising an error");
end);
step("About: useful product information without internal test status or placeholders", function()
	S.UI.Show("about");
	local text = "";
	for _, child in ipairs(S.UI.pages.about.children) do
		if child.kind == "FontString" then text = text .. "\n" .. child:GetText(); end
	end
	check(string.find(text, S.L.DevelopedBy, 1, true), "About retains the developer credit");
	check(string.find(text, S.L.AboutFeatures, 1, true), "About describes the available features");
	check(not string.find(text, "MANUAL-TESTS", 1, true), "internal test filenames are absent");
	check(not string.find(text, "Not set yet", 1, true), "unset repository placeholders are absent");
	check(not string.find(text, "Not yet verified", 1, true), "internal verification commentary is absent");
end);
end;
