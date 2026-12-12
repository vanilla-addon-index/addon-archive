-- /spamurai and the short /spamu. They open the window when the icon is
-- hidden, and switch the quick bypass.
local S = Spamurai;
local U = S.Util;
local SL = {};
S.Slash = SL;

function SL.Install()
	local env = _G or getfenv(0);
	env.SLASH_SPAMURAI1 = "/spamurai";
	env.SLASH_SPAMURAI2 = "/spamu";
	if type(env.SlashCmdList) ~= "table" then return false; end
	env.SlashCmdList["SPAMURAI"] = SL.Run;
	return true;
end

function SL.Run(msg)
	local ok, err = pcall(SL.Execute, msg or "");
	if not ok then S.Print(S.L.ErrorCommand); end
end

function SL.SetBypass(on, quiet)
	S.Status.bypass = on == true;
	if not quiet then
		if S.Status.bypass then
			S.Print(S.L.BypassOn);
		else
			S.Print(S.L.BypassOff);
		end
	end
	S.UI.Notify("bypass");
end

function SL.Status()
	local status = S.Status;
	local archive = S.Archive;
	S.Print(string.format(S.L.StatusVersion, S.VERSION));
	if status.hookInstalled then
		S.Print(string.format(S.L.StatusHook, status.hookMode or "?"));
	else
		S.Print(S.L.NoHook);
	end
	if status.readOnly then S.Print(S.L.NewerArchive); end
	if archive then
		local stats = archive:stats();
		S.Print(string.format(S.L.StatusCounts, stats.records, stats.people));
	end
	if status.bypass then S.Print(S.L.BypassOn); end
end

-- /spamurai test: the clean-up by age, rehearsed with throw-away data
function SL.Test()
	if type(GetBuildInfo) == "function" then
		local ok, version, build, date = pcall(GetBuildInfo);
		if ok and version then S.Print(string.format(S.L.TestBuild, tostring(version), tostring(build), tostring(date))); end
	end
	if S.Status.hookInstalled then
		S.Print(string.format(S.L.StatusHook, S.Status.hookMode or "?"));
	else
		S.Print(S.L.NoHook);
	end
	local lines, good = S.Fixture.Run();
	for i = 1, table.getn(lines) do S.Print(lines[i]); end
	return good;
end

-- /spamurai test args: how this client hands a channel message over
function SL.TestArgs()
	local last = S.Live.lastChannel;
	if not last then S.Print(S.L.TestNoArgs); return false; end
	local function show(value)
		if type(value) == "string" then return "'" .. value .. "'"; end
		return tostring(value);
	end
	S.Print(string.format(S.L.TestArgs, show(last.name), show(last.base), tostring(last.index), tostring(last.zone), tostring(last.lineId), tostring(last.kind)));
	return true;
end

-- /spamurai test old: back-dated test messages in the player's own archive,
-- for the manual check of the clean-up by age
function SL.TestOld()
	local stored, generalDays, why = S.Fixture.PutOld();
	if not stored then
		if why == "readonly" then S.Print(S.L.NewerArchive); else S.Print(S.L.TestOldNone); end
		return false;
	end
	local FX = S.Fixture;
	local ages = "";
	for i = 1, table.getn(FX.AGES) do
		if i > 1 then ages = ages .. ", "; end
		ages = ages .. FX.AGES[i];
	end
	local kept = 0;
	for i = 1, table.getn(FX.AGES) do
		if FX.AGES[i] < generalDays then kept = kept + 1; end
	end
	S.Print(string.format(S.L.TestOldPut, stored, FX.TEST_NAME, ages));
	S.Print(string.format(S.L.TestOldExpect, generalDays, kept, stored - kept));
	return true;
end

-- /spamurai test clean: the test person and everything of them goes away
function SL.TestClean()
	local removed = S.Fixture.RemoveOld();
	S.Print(string.format(S.L.TestOldRemoved, S.Fixture.TEST_NAME, removed));
end

function SL.Execute(msg)
	local trimmed = U.trim(msg);
	local command, rest = trimmed, "";
	local space = string.find(trimmed, "%s");
	if space then
		command = string.sub(trimmed, 1, space - 1);
		rest = U.trim(string.sub(trimmed, space + 1));
	end
	command = string.lower(command);

	if command == "" or command == "toggle" then
		S.UI.Toggle();
	elseif command == "history" or command == "h" then
		S.UI.Show("history");
		if rest ~= "" then S.HistoryTab.FindPerson(rest); end
	elseif command == "filters" or command == "f" then
		S.UI.Show("filters");
	elseif command == "settings" or command == "s" or command == "config" then
		S.UI.Show("settings");
	elseif command == "about" then
		S.UI.Show("about");
	elseif command == "whispers" then
		if rest == "on" or rest == "off" then
			S.SetSetting("ui.whisperTabs", rest == "on"); S.ApplySetting("ui.whisperTabs");
		else S.Print(S.L.WhisperHelp); end
	elseif command == "whisper" then
		S.WhisperTabs.Open(rest, true);
	elseif command == "center" then
		S.UI.Show(); S.UI.ResetPosition();
	elseif command == "copy" then
		S.UI.Show("history");
		if rest~="" then
			local people=S.Archive and S.Archive:peopleList() or {};
			for _,person in ipairs(people) do if string.lower(person.name)==string.lower(rest) then S.HistoryTab.CopyPlayer(person.name); return; end end
			S.Print(string.format(S.L.PersonNotFound,rest));
		else S.HistoryTab.CopyPlayer(); end
	elseif command == "bypass" then
		if rest == "on" then SL.SetBypass(true);
		elseif rest == "off" then SL.SetBypass(false);
		else SL.SetBypass(not S.Status.bypass); end
	elseif command == "status" then
		SL.Status();
	elseif command == "test" then
		if rest == "args" then
			SL.TestArgs();
		elseif rest == "old" then
			SL.TestOld();
		elseif rest == "clean" then
			SL.TestClean();
		else
			SL.Test();
		end
	elseif command == "help" then
		S.Print(S.L.Help1);
		S.Print(S.L.Help2);
		S.Print(S.L.Help3);
		S.Print(S.L.Help4);
		S.Print(S.L.WhisperHelp);
	else
		S.Print(S.L.ErrorCommand);
	end
end
