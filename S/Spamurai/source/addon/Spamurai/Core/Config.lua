-- Settings: the defaults, and the loading of a saved database in a way that
-- never throws valid data away. Pure code, no game API.
local S = Spamurai;
local U = S.Util;
local C = {};
S.Config = C;

-- Version of the saved layout. Raise it when the layout changes and add the
-- matching step to C.MIGRATIONS.
C.SCHEMA = 1;

-- Logical channels, in the order the window shows them.
C.KINDS = { "WHISPER", "GENERAL", "WORLD", "YELL", "SAY", "PARTY", "RAID", "GUILD", "OFFICER", "OTHER" };
C.KIND_LABELS = {
	WHISPER = "Whispers", GENERAL = "General", WORLD = "World", YELL = "Yell", SAY = "Say",
	PARTY = "Party", RAID = "Raid", GUILD = "Guild", OFFICER = "Officer", OTHER = "Other channels",
};

-- Channels the filter can be switched on for. The last three are off by default.
C.FILTER_KINDS = { "GENERAL", "WORLD", "YELL", "GUILD", "WHISPER", "OFFICER" };
C.CATEGORIES = { "guildRecruit", "raidAd", "lfg", "repeated" };

-- Limits of settings: nothing is unlimited in this version.
C.RANGES = {
	repeatWindow = { 5, 120 },
	personCap = { 50, 2000 },
	totalCap = { 1000, 50000 },
	day = { 1, 365 },
	windowScale = { 0.75, 1.5 },
};
C.LIST_MAX = { allowed = 200, blockWords = 100, channelNames = 30 };

function C.Defaults()
	return {
		version = C.SCHEMA,
		settings = {
			filter = {
				enabled = true,
				channels = { GENERAL = true, WORLD = true, YELL = true, GUILD = false, WHISPER = false, OFFICER = false },
				categories = { guildRecruit = true, raidAd = true, lfg = false, repeated = true },
				repeatWindow = 30,
				allowFriends = true,
				allowGuild = true,
				allowed = {},
				blockWords = {},
			},
			channels = {
				generalNames = { "general" },
				worldNames = { "world" },
			},
			capture = {
				enabled = true,
				recordNewPeople = true,
				channels = {
					WHISPER = true, GENERAL = true, WORLD = true, YELL = true, SAY = true,
					PARTY = true, RAID = true, GUILD = true, OFFICER = false, OTHER = false,
				},
			},
			retention = {
				days = {
					GENERAL = 7, WORLD = 7, YELL = 7, WHISPER = 30, GUILD = 30,
					OFFICER = 30, SAY = 30, PARTY = 30, RAID = 30, OTHER = 30,
				},
				personCap = 500,
				totalCap = 20000,
			},
			ui = {
				historySort = "recent",
				whisperTabs = false,
				minimap = true,
				minimapAngle = 205,
				pfuiLook = true,
				windowScale = 1,
				windowX = nil,
				windowY = nil,
			},
		},
		realms = {},
	};
end

-- "a.b.c" into { "a", "b", "c" }
function C.Split(path)
	local out = {};
	for piece in string.gfind(path, "([^.]+)") do table.insert(out, piece); end
	return out;
end

function C.Get(root, path)
	local node = root;
	local pieces = C.Split(path);
	for i = 1, table.getn(pieces) do
		if type(node) ~= "table" then return nil; end
		node = node[pieces[i]];
	end
	return node;
end

function C.Set(root, path, value)
	local pieces = C.Split(path);
	local node = root;
	for i = 1, table.getn(pieces) - 1 do
		local key = pieces[i];
		if type(node[key]) ~= "table" then node[key] = {}; end
		node = node[key];
	end
	node[pieces[table.getn(pieces)]] = value;
	return value;
end

-- What a setting may become after it was changed in the window.
local function sanitizeValue(path, value, fallback)
	local range = nil;
	local _, _, key = string.find(path, "([%w]+)$");
	if key == "repeatWindow" or key == "personCap" or key == "totalCap" or key == "windowScale" then
		range = C.RANGES[key];
	end
	if type(value) == "boolean" or type(fallback) == "boolean" then
		if type(value) == "boolean" then return value; end
		return fallback;
	end
	if range then
		local n = tonumber(value);
		if not n then return fallback; end
		return U.snap(U.clamp(n, range[1], range[2]), range[1], (key == "windowScale") and 0.05 or ((key == "repeatWindow") and 5 or ((key == "personCap") and 50 or 1000)));
	end
	return value;
end

-- Keeps a setting inside its limits. Used for every change made in the window.
function C.Sanitize(path, value, fallback)
	return sanitizeValue(path, value, fallback);
end

-- A list of short strings, without doubles, bounded in length and size.
local function cleanList(value, max, maxLength, ignoreCase)
	local out = {};
	if type(value) == "table" then
		for i = 1, table.getn(value) do
			local entry = value[i];
			if type(entry) == "string" then
				entry = U.trim(entry);
				if ignoreCase then entry = string.lower(entry); end
				if entry ~= "" and table.getn(out) < max then
					if not U.listContains(out, entry) then table.insert(out, entry); end
				end
			end
		end
	end
	for i = 1, table.getn(out) do
		if string.len(out[i]) > maxLength then out[i] = string.sub(out[i], 1, maxLength); end
	end
	return out;
end

local function fixBoolean(node, key, fallback)
	if type(node[key]) ~= "boolean" then node[key] = fallback; end
end

local function fixNumber(node, key, range, step, fallback)
	local n = tonumber(node[key]);
	if not n or n ~= n then
		node[key] = fallback;
	else
		node[key] = U.snap(U.clamp(n, range[1], range[2]), range[1], step);
	end
end

local function fixKindFlags(node, defaults)
	for i = 1, table.getn(C.KINDS) do
		local kind = C.KINDS[i];
		fixBoolean(node, kind, defaults[kind] == true);
	end
end

function C.SanitizeSettings(settings, defaults)
	settings = settings or {};
	defaults = defaults or C.Defaults().settings;
	local filter = settings.filter;
	if type(filter) ~= "table" then filter = {}; settings.filter = filter; end
	fixBoolean(filter, "enabled", true);
	if type(filter.channels) ~= "table" then filter.channels = U.deepcopy(defaults.filter.channels); end
	fixKindFlags(filter.channels, defaults.filter.channels);
	if type(filter.categories) ~= "table" then filter.categories = U.deepcopy(defaults.filter.categories); end
	for i = 1, table.getn(C.CATEGORIES) do
		fixBoolean(filter.categories, C.CATEGORIES[i], defaults.filter.categories[C.CATEGORIES[i]] == true);
	end
	fixNumber(filter, "repeatWindow", C.RANGES.repeatWindow, 5, defaults.filter.repeatWindow);
	fixBoolean(filter, "allowFriends", true);
	fixBoolean(filter, "allowGuild", true);
	filter.allowed = cleanList(filter.allowed, C.LIST_MAX.allowed, 60);
	filter.blockWords = cleanList(filter.blockWords, C.LIST_MAX.blockWords, 60, true);

	local channels = settings.channels;
	if type(channels) ~= "table" then channels = {}; settings.channels = channels; end
	channels.generalNames = cleanList(channels.generalNames, C.LIST_MAX.channelNames, 40, true);
	channels.worldNames = cleanList(channels.worldNames, C.LIST_MAX.channelNames, 40, true);

	local capture = settings.capture;
	if type(capture) ~= "table" then capture = {}; settings.capture = capture; end
	fixBoolean(capture, "enabled", true);
	fixBoolean(capture, "recordNewPeople", true);
	if type(capture.channels) ~= "table" then capture.channels = U.deepcopy(defaults.capture.channels); end
	fixKindFlags(capture.channels, defaults.capture.channels);

	local retention = settings.retention;
	if type(retention) ~= "table" then retention = {}; settings.retention = retention; end
	if type(retention.days) ~= "table" then retention.days = {}; end
	for i = 1, table.getn(C.KINDS) do
		local kind = C.KINDS[i];
		fixNumber(retention.days, kind, C.RANGES.day, 1, defaults.retention.days[kind]);
	end
	fixNumber(retention, "personCap", C.RANGES.personCap, 50, defaults.retention.personCap);
	fixNumber(retention, "totalCap", C.RANGES.totalCap, 1000, defaults.retention.totalCap);

	local ui = settings.ui;
	if type(ui) ~= "table" then ui = {}; settings.ui = ui; end
	fixBoolean(ui, "minimap", true);
	fixBoolean(ui, "whisperTabs", false);
	if ui.historySort ~= "name" then ui.historySort = "recent"; end
	fixNumber(ui, "minimapAngle", { -180, 180 }, 1, defaults.ui.minimapAngle);
	fixBoolean(ui, "pfuiLook", true);
	fixNumber(ui, "windowScale", C.RANGES.windowScale, 0.05, defaults.ui.windowScale);
	if ui.windowX ~= nil then ui.windowX = tonumber(ui.windowX); end
	if ui.windowY ~= nil then ui.windowY = tonumber(ui.windowY); end
	return settings;
end

-- Steps that bring a database of version N to version N + 1.
C.MIGRATIONS = {
	-- unversioned to 1: make sure the two sections exist; nothing is moved
	[1] = function(db)
		if type(db.settings) ~= "table" then db.settings = {}; end
		if type(db.realms) ~= "table" then db.realms = {}; end
	end,
};

-- Returns the database to use and a report of what loading had to do.
-- Nothing valid is removed: missing fields are filled in, values outside
-- their limits are pulled back in, and archives are left alone.
function C.Load(db)
	local report = { fresh = false, migratedFrom = nil, readOnly = false };
	if type(db) ~= "table" then
		report.fresh = true;
		return C.Defaults(), report;
	end
	local version = tonumber(db.version);
	if version and version > C.SCHEMA then
		-- written by a newer Spamurai: fill in settings, never touch archives
		report.readOnly = true;
		db.readOnly = true;
		db.settings = C.SanitizeSettings(U.copyDefaults(C.Defaults().settings, db.settings));
		return db, report;
	end
	if not version then version = 0; end
	if version < C.SCHEMA then
		report.migratedFrom = version;
		for step = version + 1, C.SCHEMA do
			local migrate = C.MIGRATIONS[step];
			if migrate then migrate(db); end
		end
	end
	db.readOnly = nil;
	db.version = C.SCHEMA;
	db.settings = C.SanitizeSettings(U.copyDefaults(C.Defaults().settings, db.settings));
	if type(db.realms) ~= "table" then db.realms = {}; end
	return db, report;
end

-- Settings only. Stored messages and per-person choices are kept.
function C.ResetSettings(db)
	if type(db) == "table" then db.settings = C.Defaults().settings; end
end
