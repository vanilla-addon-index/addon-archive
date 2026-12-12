-- Runs the Spamurai core tests with the real Lua 5.0.3 interpreter.
--   lua50.exe tests/run.lua        from the build kit's root
-- No game API exists here: the pure files are loaded as they are, with a
-- clock the tests control.
local script = arg and arg[0] or "";
local here = string.gsub(script, "[^\\/]+$", "");
if here == script then here = ""; end
ROOT = here .. "../addon/Spamurai/";

-- T is global: the test files are loaded with dofile and use it directly.
T = { pass = 0, fail = 0, now = 0, failures = {} };
T.ROOT = ROOT;
_G = _G or getfenv(0);

local CORE = {
	"Spamurai.lua", "Core/Util.lua", "Core/Config.lua", "Core/Channels.lua", "Core/Filter.lua",
	"Core/Dedupe.lua", "Core/Store.lua", "Core/Export.lua", "Core/Review.lua", "Core/Pipeline.lua", "Core/Fixture.lua",
	"Adapter/Live.lua", "Adapter/Social.lua", "Locales/enUS.lua",
};

function T.check(condition, message)
	if condition then
		T.pass = T.pass + 1;
	else
		T.fail = T.fail + 1;
		T.failures[T.fail] = message;
		print("FAIL: " .. message);
	end
	return condition;
end

function T.equals(got, expected, message)
	if got == expected then return T.check(true, message); end
	return T.check(false, message .. " (got " .. tostring(got) .. ", expected " .. tostring(expected) .. ")");
end

-- "2026-12-09 21:30" or "2026-12-09 21:30:15": sets the clock the add-on sees
function T.at(text)
	local _, _, year, month, day, hour, minute = string.find(text, "^(%d+)-(%d+)-(%d+) (%d+):(%d+)");
	T.now = os.time({ year = tonumber(year), month = tonumber(month), day = tonumber(day), hour = tonumber(hour), min = tonumber(minute), sec = 0 });
	return T.now;
end

function T.advance(seconds)
	T.now = T.now + seconds;
	return T.now;
end

-- a fresh add-on with a fresh database
function T.load()
	Spamurai = {};
	for i = 1, table.getn(CORE) do dofile(ROOT .. CORE[i]); end
	local S = Spamurai;
	-- the clock says T.now; asked to turn a date into a moment it really does,
	-- as the game's time() does when it is given a table
	S.Clock.time = function(table)
		if type(table) == "table" then return os.time(table); end
		return T.now;
	end;
	S.Init = { PlayerName = function() return "Apollyx"; end };
	local db = S.Config.Load(nil);
	S.DB = db;
	T.at("2026-12-09 12:00:00");
	return S;
end

-- the add-on bound to one realm, with a pipeline wired to fake friends and guild
function T.start(realm)
	local S = T.load();
	S.Archive = S.Store.Attach(S.DB, realm or "Netherforge");
	S.repeatTracker = S.Filter.NewRepeat();
	S.Review = S.ReviewLog.New();
	T.friends = {};
	T.guildmates = {};
	S.Recorder = S.Pipeline.New({
		settings = function() return S.DB.settings; end,
		store = function() return S.Archive; end,
		bypass = function() return S.Status.bypass == true; end,
		playerName = function() return "Apollyx"; end,
		isFriend = function(name) return T.friends[name] == true; end,
		isGuildMember = function(name) return T.guildmates[name] == true; end,
		review = S.Review,
		repeatTracker = S.repeatTracker,
	});
	return S;
end

-- Sets the arguments the way the game hands them to a chat frame. For a
-- channel message that is (FrameXML 1.12.1, ChatFrame.lua): arg4 the
-- channel's name with its number in front, arg7 the zone's id, arg8 the
-- channel's number, arg9 the name without the number, arg11 the line id.
-- Returns the logical channel kind of the event (nil for no message).
function T.args(event, message, sender, channelName, channelIndex, lineId, flag)
	arg1, arg2, arg3, arg4, arg5 = message, sender, nil, channelName, nil;
	arg6, arg7, arg8, arg9, arg10, arg11 = flag, nil, nil, nil, nil, lineId;
	if Spamurai.Channels.EVENT_KIND[event] == "CHANNEL" then
		local spoken = nil;
		if type(channelName) == "string" then spoken = string.gsub(channelName, "^%d+%.%s*", ""); end
		arg7, arg8, arg9 = 0, channelIndex, spoken;
	end
	return Spamurai.Channels.EVENT_KIND[event];
end

-- One message as the game hands it to a chat frame, one second after the
-- previous one. Returns true when it would be filtered.
function T.say(event, message, sender, channelName, channelIndex, lineId, flag)
	T.advance(1);
	local kind = T.args(event, message, sender, channelName, channelIndex, lineId, flag);
	return Spamurai.Live.Handle(event, kind) == true;
end

-- a copy of a saved database, as it comes back after logout and login
function T.reload(S)
	local saved = Spamurai.Util.deepcopy(S.DB);
	local db = Spamurai.Config.Load(saved);
	Spamurai.DB = db;
	Spamurai.Archive = Spamurai.Store.Attach(db, S.Archive.name);
	return db;
end

-- Reads the table of contents and loads every file in it: the same syntax
-- check the client performs when the add-on is loaded.
function T.syntax()
	local path = ROOT .. "Spamurai.toc";
	local file = io.open(path, "r");
	if not file then return T.check(false, "Spamurai.toc can be read"); end
	local count, bad = 0, 0;
	local line = file:read();
	while line do
		local _, _, name = string.find(line, "^([^#%s][^\r\n]-)%s*$");
		if name and string.len(name) > 0 then
			count = count + 1;
			local chunk, err = loadfile(ROOT .. name);
			if not chunk then
				bad = bad + 1;
				print("SYNTAX FAIL " .. name .. ": " .. tostring(err));
			end
		end
		line = file:read();
	end
	file:close();
	T.check(count >= 20, "the table of contents lists the add-on's files (found " .. count .. ")");
	T.equals(bad, 0, "every file in the table of contents loads under Lua 5.0.3");
	return bad;
end

local function report()
	print("");
	print(string.format("Lua %s: %d assertions passed, %d failed", _VERSION, T.pass, T.fail));
end

T.syntax();
dofile(here .. "test_filter.lua");
dofile(here .. "test_channels.lua");
dofile(here .. "test_store.lua");
dofile(here .. "test_whisperprefs_core.lua");
dofile(here .. "test_pipeline.lua");
dofile(here .. "test_export.lua");
dofile(here .. "test_locales.lua");
report();
if T.fail > 0 then os.exit(1); end
