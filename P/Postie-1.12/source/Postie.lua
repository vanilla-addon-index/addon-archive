-- Postie 0.2.8: mailbox helper for the 1.12.1 client.
-- Lua 5.0 only: no "#" length operator, no "%" operator, no "..." inside
-- function bodies, no select, no string.gmatch.  Varargs go through the
-- global "arg" table and events through the globals "event" and "arg1".
--
-- This file holds the namespace and helpers that need nothing from the game,
-- so it can be loaded by the offline tests.
if Postie ~= nil then
	error("Postie namespace already exists; refusing to overwrite it.");
end
Postie = {
	version = "0.2.8",
	db = nil,
	defaults = {
		delay = 0.5,          -- seconds between two steps
		timeout = 4,          -- seconds to wait for the server after one step
		skipCOD = true,       -- never pay for a Cash on Delivery item automatically
		skipAuction = false,  -- leave auction house mail alone
		deleteEmpty = false,  -- delete emptied mails if the server keeps them
		confirmCOD = true,    -- ask before sending an item Cash on Delivery
		guildOnlineOnly = false,
		friendsOnlineOnly = false,
		pfuiLook = true,      -- Postie's own buttons and menus get pfUI's look when pfUI is there (after the next /reload)
		soundOn = true,       -- play a sound when mail arrives
		sound = "mail.mp3",   -- which file, one of P.Sound.FILES
	},
};
local P = Postie;

function P.Copy(value)
	if type(value) ~= "table" then return value; end
	local out = {};
	for k, v in pairs(value) do out[k] = P.Copy(v); end
	return out;
end

-- Fills in settings that are missing.  Values the player already has are kept.
function P.InitDB()
	if type(PostieDB) ~= "table" then PostieDB = {}; end
	if type(PostieDB.settings) ~= "table" then PostieDB.settings = {}; end
	for name, value in pairs(P.defaults) do
		if PostieDB.settings[name] == nil then PostieDB.settings[name] = value; end
	end
	if type(PostieDB.favorites) ~= "table" then PostieDB.favorites = {}; end
	if type(PostieDB.chars) ~= "table" then PostieDB.chars = {}; end
	local delay = tonumber(PostieDB.settings.delay);
	if not delay or delay < 0.1 or delay > 10 then PostieDB.settings.delay = P.defaults.delay; end
	local timeout = tonumber(PostieDB.settings.timeout);
	if not timeout or timeout < 1 or timeout > 30 then PostieDB.settings.timeout = P.defaults.timeout; end
	P.db = PostieDB;
end

function P.Setting(name)
	if P.db then return P.db.settings[name]; end
	return P.defaults[name];
end

-- Settings only.  Favorites and the list of characters are kept.
function P.ResetSettings()
	if not P.db then return; end
	for name in pairs(P.db.settings) do P.db.settings[name] = nil; end
	for name, value in pairs(P.defaults) do P.db.settings[name] = value; end
end

function P.Print(message)
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffPostie:|r " .. tostring(message));
	end
end

function P.FormatMoney(copper)
	copper = math.floor(tonumber(copper) or 0);
	local gold = math.floor(copper / 10000);
	local rest = copper - gold * 10000;
	local silver = math.floor(rest / 100);
	local coins = rest - silver * 100;
	if gold > 0 then return string.format("%dg %02ds %02dc", gold, silver, coins); end
	if silver > 0 then return string.format("%ds %02dc", silver, coins); end
	return string.format("%dc", coins);
end

function P.Words(text)
	local out = {};
	for word in string.gfind(text or "", "%S+") do table.insert(out, word); end
	return out;
end

function P.NormalizeName(name)
	return (string.gsub(name or "", "^%s*(.-)%s*$", "%1"));
end

function P.Favorites()
	local list = {};
	if not P.db then return list; end
	for name in pairs(P.db.favorites) do table.insert(list, name); end
	table.sort(list);
	return list;
end

function P.IsFavorite(name)
	return P.db ~= nil and P.db.favorites[name] == true;
end

function P.AddFavorite(name)
	name = P.NormalizeName(name);
	if name == "" then return false, "Type a name first."; end
	if string.len(name) > 12 then return false, "A character name has at most 12 letters."; end
	if P.IsFavorite(name) then return false, name .. " is already a favorite."; end
	P.db.favorites[name] = true;
	return true, name .. " added to your favorites.";
end

function P.RemoveFavorite(name)
	name = P.NormalizeName(name);
	if not P.db then return false, "Settings are not loaded yet."; end
	if P.db.favorites[name] then
		P.db.favorites[name] = nil;
		return true, name .. " removed from your favorites.";
	end
	local lower = string.lower(name);
	for candidate in pairs(P.db.favorites) do
		if string.lower(candidate) == lower then
			P.db.favorites[candidate] = nil;
			return true, candidate .. " removed from your favorites.";
		end
	end
	return false, name .. " is not a favorite.";
end

-- Other characters of this account on the same realm and faction.
function P.Alts(currentName)
	local list = {};
	if not P.db then return list; end
	for _, info in pairs(P.db.chars) do
		if info.name and info.name ~= currentName then table.insert(list, info.name); end
	end
	table.sort(list);
	return list;
end

function P.Plural(count, singular, plural)
	if count == 1 then return string.format("%d %s", count, singular); end
	return string.format("%d %s", count, plural or singular .. "s");
end
