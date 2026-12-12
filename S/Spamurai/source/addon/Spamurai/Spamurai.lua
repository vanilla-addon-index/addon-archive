-- Spamurai — Just chat. No BS.
-- Start of the add-on: the namespace everything else hangs on. Nothing here
-- touches the game, so the offline Lua 5.0.3 test runner can load the core
-- files without a client.
Spamurai = Spamurai or {};
local S = Spamurai;

S.VERSION = "0.2.3-beta.1";
S.TAGLINE = "Just chat. No BS.";
S.DEVELOPER = "Apollyx";
S.INTERFACE = 11200;
S.SAVED_NAME = "SpamuraiDB";

-- The logo is shipped as a power-of-two TGA; this client does not read the
-- original PNG. The minimap button uses one of the game's own icons.
S.LOGO_TEXTURE = "Interface\\AddOns\\Spamurai\\Media\\Logo.tga";
S.LOGO_ROWS = 342;                 -- of the 512 rows the picture has
S.LOGO_HEIGHT = 512;
S.MINIMAP_ICON = "Interface\\Icons\\INV_Sword_04";

-- The clocks are looked up once. The game provides time() and date(); plain
-- Lua only has them as os.time and os.date, and the tests replace them.
local env = _G or getfenv(0);
local function clock(name)
	if type(env[name]) == "function" then return env[name]; end
	-- WoW has no os table. Only inspect the standalone fallback after the
	-- client's global clock was checked; function arguments are eager in Lua.
	local hostOS = rawget(env, "os");
	if type(hostOS) == "table" and type(hostOS[name]) == "function" then
		return hostOS[name];
	end
	error("Spamurai: no " .. name .. " clock available");
end
S.Clock = { time = clock("time"), date = clock("date") };

-- Things that are only true while the game runs. The tests set what they need.
S.Status = {
	hookMode = nil,            -- name of the chat function that was hooked
	hookInstalled = false,
	pfui = false,
	prat = false,
	bypass = false,            -- quick bypass, never saved
	errors = 0,
	errorText = nil,
	sessionDisabled = false,   -- set after repeated errors: everything passes through
	dropped = 0,               -- malformed records removed while loading
	readOnly = false,          -- archive written by a newer Spamurai
	migratedFrom = nil,
};

-- Filled in while the game runs: the session log, the filter-to-archive
-- pipeline, the archive of this realm and the whole saved database.
S.Review = nil;
S.Recorder = nil;
S.Archive = nil;
S.DB = nil;

-- The window fills this in. Until it is built these do nothing, so that the
-- chat hook and the slash commands work with or without it.
S.UI = {
	Notify = function() end,
	Refresh = function() end,
};
S.Minimap = nil;
