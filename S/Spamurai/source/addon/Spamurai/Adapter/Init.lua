-- Start-up, access to the settings, and the frame that listens to the game.
local S = Spamurai;
local U = S.Util;
local I = {};
S.Init = I;

I.playerName = nil;
I.realmName = nil;
I.store = nil;
I.repeatTracker = nil;
I.defaults = nil;
I.loaded = false;

function S.Print(text)
	local frame = DEFAULT_CHAT_FRAME;
	if frame and type(frame.AddMessage) == "function" then
		pcall(frame.AddMessage, frame, "|cff33ffccSpamurai|r: " .. tostring(text), 1, 1, 1);
	end
end

function I.PlayerName()
	local name = nil;
	if type(UnitName) == "function" then name = UnitName("player"); end
	if type(name) ~= "string" or name == "" then name = I.playerName; end
	I.playerName = name;
	return name;
end

function I.RealmName()
	local name = nil;
	if type(GetRealmName) == "function" then name = GetRealmName(); end
	if type(name) == "string" and name ~= "" then
		I.realmName = name;
	elseif not I.realmName then
		I.realmName = "?";
	end
	return I.realmName;
end

-- The archive of the realm being played. Account wide: every character of
-- this account on this realm writes into the same archive, and every record
-- says which character saw it. Other realms have their own archive.
function I.Store()
	local realm = I.RealmName();
	if not I.store or I.store.name ~= realm or I.store.db ~= S.DB then
		I.store = S.Store.Attach(S.DB, realm);
		S.Archive = I.store;
	end
	return I.store;
end

function S.Setting(path)
	if not S.DB then return S.Config.Get(I.defaults, path); end
	return S.Config.Get(S.DB.settings, path);
end

-- Every change made in the window goes through here, so that a value is
-- always inside its limits.
function S.SetSetting(path, value)
	local clean = S.Config.Sanitize(path, value, S.Config.Get(I.defaults, path));
	S.Config.Set(S.DB.settings, path, clean);
	return clean;
end

-- What a changed setting needs besides being saved.
function S.ApplySetting(path)
	if string.find(path, "^ui%.minimap") then
		if S.Minimap then S.Minimap.Apply(); end
	elseif path == "ui.windowScale" then
		if S.UI then S.UI.ApplyScale(); end
	elseif path == "ui.pfuiLook" then
		S.Print(S.L.ReloadNeeded);
	elseif path == "ui.whisperTabs" then
		if S.WhisperTabs then S.WhisperTabs.Apply(); end
	end
	S.UI.Notify(path);
end

function S.SetBypass(on)
	S.Slash.SetBypass(on, false);
end

-- The game's own word for the General channel in the player's language, so
-- that it counts as General without the player having to map it.
function I.AddLocalNames()
	local names = S.DB.settings.channels;
	local general = rawget(getfenv(0), "GENERAL");
	if type(general) == "string" then
		local name = U.trim(string.lower(general));
		if name ~= "" and not U.listContains(names.generalNames, name, true) then
			table.insert(names.generalNames, name);
		end
	end
end

-- Runs when the game has loaded Spamurai and its saved data.
function I.Load()
	if I.loaded then return; end
	I.loaded = true;
	local env = _G or getfenv(0);
	local saved = rawget(env, S.SAVED_NAME);
	local db, report = S.Config.Load(saved);
	S.DB = db;
	rawset(env, S.SAVED_NAME, db);
	I.defaults = S.Config.Defaults().settings;
	S.Status.readOnly = report.readOnly;
	S.Status.migratedFrom = report.migratedFrom;
	I.RealmName();
	I.PlayerName();
	I.store = nil;
	I.Store();
	S.Status.dropped = I.store.dropped or 0;

	I.repeatTracker = S.Filter.NewRepeat();
	S.Review = S.ReviewLog.New(S.ReviewLog.LIMIT);
	S.Recorder = S.Pipeline.New({
		settings = function() return S.DB.settings; end,
		store = function() return I.Store(); end,
		bypass = function() return S.Status.bypass == true; end,
		playerName = function() return I.PlayerName(); end,
		isFriend = S.Social.IsFriend,
		isGuildMember = S.Social.IsGuildMember,
		review = S.Review,
		repeatTracker = I.repeatTracker,
	});
	I.AddLocalNames();
	S.ChatHook.Install();
	S.UnitPopup.Install();
	S.Slash.Install();
end

-- Runs once the player is in the world.
function I.Login()
	I.PlayerName();
	if I.realmName == "?" then
		I.realmName = nil;
		I.store = nil;
		I.Store();
		S.Status.dropped = I.store.dropped or 0;
	end
	S.Status.pfui = (pfUI ~= nil and type(pfUI.api) == "table");
	S.Status.prat = (Prat ~= nil);
	S.Social.RequestRoster();
	S.Minimap.Create();
	if S.Status.readOnly then S.Print(S.L.NewerArchive); end
	if (S.Status.dropped or 0) > 0 then S.Print(string.format(S.L.DroppedRecords, S.Status.dropped)); end
	if not S.Status.hookInstalled then S.Print(S.L.NoHook); end
	if not S.Status.readOnly then
		S.Archive:prune(S.Clock.time(), S.DB.settings.retention.days, true);
	end
	S.UI.Notify("login");
	if S.WhisperTabs then S.WhisperTabs.Apply(); end
end

function I.OnEvent(event, arg)
	if event == "ADDON_LOADED" and arg == "Spamurai" then
		I.Load();
	elseif event == "PLAYER_LOGIN" then
		if not I.loaded then I.Load(); end
		I.Login();
	elseif event == "FRIENDLIST_UPDATE" then
		S.Social.RefreshFriends();
	elseif event == "GUILD_ROSTER_UPDATE" then
		S.Social.RefreshGuild();
	end
end

local frame = CreateFrame("Frame", "SpamuraiEvents", UIParent);
frame:RegisterEvent("ADDON_LOADED");
frame:RegisterEvent("PLAYER_LOGIN");
frame:RegisterEvent("FRIENDLIST_UPDATE");
frame:RegisterEvent("GUILD_ROSTER_UPDATE");
frame:SetScript("OnEvent", function()
	local ok, err = pcall(I.OnEvent, event, arg1);
	if not ok then
		pcall(S.Live.OnError, err);
	end
end);
