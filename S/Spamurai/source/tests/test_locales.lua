-- The add-on as a whole: every text that is used exists, no file uses
-- anything newer than Lua 5.0, and the helpers do what their name says.
local S = T.load();
local U = S.Util;
local L = S.L;

print("test_locales: every text the window shows exists")

local files = {
	"Spamurai.lua", "Core/Fixture.lua", "Adapter/Live.lua", "Adapter/WhisperTabs.lua", "Adapter/Social.lua", "Adapter/ChatHook.lua", "Adapter/UnitPopup.lua",
	"Adapter/Slash.lua", "Adapter/Init.lua", "UI/Skin.lua", "UI/Builders.lua", "UI/Main.lua", "UI/History.lua",
	"UI/ExportDialog.lua", "UI/Whispers.lua", "UI/Filters.lua", "UI/SettingsTab.lua", "UI/About.lua", "UI/Minimap.lua",
};
local used = 0;
local usedKeys = {};
for i = 1, table.getn(files) do
	local file = io.open(ROOT .. files[i], "r");
	if T.check(file ~= nil, files[i] .. " can be read") then
		local text = file:read("*a");
		file:close();
		-- a text in use: L.something or S.L.something, but not SL.something
		for before, key in string.gfind(text, "([^%w_])L%.([%a_][%w_]*)") do
			used = used + 1;
			usedKeys[key] = true;
			T.check(L[key] ~= nil, "the text L." .. key .. " used in " .. files[i] .. " exists");
		end
	end
end
T.check(used > 150, "the files use the shared texts (" .. used .. " uses)");
local texts = 0;
for key, value in pairs(L) do
	texts = texts + 1;
	T.check(type(value) == "string" and value ~= "", "the text L." .. key .. " is not empty");
	T.check(usedKeys[key] == true, "the text L." .. key .. " is defined and also used");
end
T.check(texts >= 190, "the texts are all in one place (" .. texts .. " defined)");
-- the game's own strings are not needed for the window: every label comes from L
local slash = io.open(ROOT .. "Adapter/Slash.lua", "r"):read("*a");
T.check(string.find(slash, "SL%.Run") ~= nil, "the slash commands live in their own table and are not mistaken for texts");

print("test_locales: nothing newer than Lua 5.0")

-- comments and strings removed, so that only code is left
local function code(text)
	local out = {};
	local i, length = 1, string.len(text);
	while i <= length do
		local two = string.sub(text, i, i + 1);
		local c = string.sub(text, i, i);
		if two == "--" then
			-- a comment: long or to the end of the line
			local _, stop = string.find(text, "%[%[.-%]%]", i);
			if string.sub(text, i + 2, i + 3) == "[[" then
				local a, b = string.find(text, "%]%]", i + 4);
				i = b and (b + 1) or (length + 1);
			else
				local a = string.find(text, "\n", i, true);
				i = a or (length + 1);
			end
		elseif c == '"' or c == "'" then
			local quote = c;
			i = i + 1;
			while i <= length do
				c = string.sub(text, i, i);
				if c == "\\" then
					i = i + 1;
				elseif c == quote then
					i = i + 1;
					break;
				end
				i = i + 1;
			end
		else
			table.insert(out, c);
			i = i + 1;
		end
	end
	return table.concat(out);
end

local all = files;
for i = 1, table.getn(all) do
	local file = io.open(ROOT .. all[i], "r");
	local text = file and file:read("*a") or "";
	if file then file:close(); end
	local source = code(text);
	local _, hash = string.find(source, "#", 1, true);
	T.check(hash == nil, all[i] .. " does not use the length operator # (not in Lua 5.0)");
	local _, varargs = string.find(source, "%.%.%.", 1, true);
	T.check(varargs == nil, all[i] .. " does not use the ... argument list");
	for name in string.gfind(source, "math%.huge") do
		T.check(false, all[i] .. " does not use math.huge (nil in Lua 5.0)");
	end
end
T.check(type(unpack) == "function", "unpack exists in Lua 5.0");

-- Lua 5.0 does not reject an escape it does not know: a backslash before a Q
-- silently becomes Q. A path written with single backslashes so passes the
-- syntax check and is wrong in the game. Every file of the table of contents
-- is therefore searched for an escape that Lua 5.0 does not know.
local BACKSLASH, NEWLINE = string.char(92), string.char(10);
local KNOWN = string.char(97, 98, 102, 110, 114, 116, 118, 34, 39);      -- a b f n r t v " '
local function unknownEscapes(text)
	local found, line, skip = {}, 1, false;
	for i = 1, string.len(text) do
		local c = string.sub(text, i, i);
		if skip then
			-- the second half of a doubled backslash: that is one escape
			skip = false;
		elseif c == NEWLINE then
			line = line + 1;
		elseif c == BACKSLASH then
			local after = string.sub(text, i + 1, i + 1);
			if after == BACKSLASH then
				skip = true;
			elseif string.find(KNOWN, after, 1, true) == nil and not string.find(after, "%d") then
				table.insert(found, { line = line, escape = c .. after });
			end
		end
	end
	return found;
end
local toc = io.open(ROOT .. "Spamurai.toc", "r");
local scanned = 0;
if T.check(toc ~= nil, "the table of contents can be read for the escape check") then
	local entry = toc:read();
	while entry do
		local _, _, name = string.find(entry, "^([^#%s][^\r\n]-)%s*$");
		if name and string.len(name) > 0 then
			local file = io.open(ROOT .. name, "r");
			local text = file and file:read("*a") or "";
			if file then file:close(); end
			local found = unknownEscapes(text);
			scanned = scanned + 1;
			T.check(table.getn(found) == 0, name .. " uses only escapes Lua 5.0 knows" .. (found[1] and (" (line " .. found[1].line .. ": " .. found[1].escape .. ")") or ""));
		end
		entry = toc:read();
	end
	toc:close();
end
T.check(scanned >= 20, "every file of the table of contents was searched (" .. scanned .. ")");
for _, name in ipairs({ "table.getn", "string.gfind", "string.find", "string.gsub", "math.atan2", "math.rad" }) do
	local _, _, object, member = string.find(name, "([%w]+)%.([%w]+)");
	local holder = _G[object];
	T.check(type(holder) == "table" and type(holder[member]) == "function", name .. " exists in Lua 5.0 and is used");
end
T.check(math.huge == nil and loadstring ~= nil and table.getn ~= nil, "this is the Lua 5.0 the tests mean");

print("test_locales: helpers")
T.equals(U.trim("  spaced  "), "spaced", "trim removes spaces at both ends");
T.equals(U.trim(""), "", "trim of nothing is nothing");
T.equals(U.trim(nil), "", "trim of no text is nothing");
T.equals(table.getn(U.split("a, b;c")), 3, "a list of names is split at commas and semicolons");
T.equals(table.getn(U.split("")), 0, "an empty list has no names");
T.equals(table.getn(U.split("a,,  ,b")), 2, "empty pieces are dropped");
T.equals(U.join(U.split("a, b;c"), ","), "a,b,c", "a list joins back together");
T.check(U.listContains({ "a", "b" }, "A", true) and not U.listContains({ "a", "b" }, "A"), "names can be compared without case");
T.check(U.listAdd({ "a" }, "a", 5) and table.getn({ "a" }) == 1, "a name is not added twice");
T.check(not U.listAdd({ "a" }, "b", 1), "a full list takes no more");
T.check(U.listRemove({ "a", "b" }, "a") and not U.listRemove({ "a", "b" }, "c"), "a name can be removed from a list");
T.equals(U.clamp(5, 1, 3), 3, "a number above the maximum is pulled back");
T.equals(U.snap(0.9000000001, 0.75, 0.05), 0.9, "a step value is snapped cleanly");
T.equals(U.snap(1000, 1000, 1000), 1000, "a step value on the grid stays");
T.check(U.snap(1234, 1000, 1000) == 1000 and U.snap(1999, 1000, 1000) == 2000, "a step value goes to the nearest step");
T.check(U.mod(7, 4) == 3 and U.mod(8, 4) == 0, "modulo works without the % operator");
T.equals(U.truncate("abcdefgh", 5), "ab...", "long text is cut short with dots");
T.equals(U.truncate("abc", 5), "abc", "short text is not cut");
T.equals(U.plain("|cff1eff00|Hitem:19019|h[Thunderfury]|h|r and |Hplayer:Alice|h[Alice]|h|r"), "[Thunderfury] and [Alice]", "plain text keeps the visible words of links");
local copy = U.deepcopy(L);
copy.Title = "changed";
T.equals(L.Title, "Spamurai", "a deep copy leaves the original alone");
local filled = U.copyDefaults({ a = { b = 1, c = 2 } }, { a = { c = 9 } });
T.check(filled.a.b == 1 and filled.a.c == 9, "missing defaults are added, existing values are kept");

print("test_locales: settings by path")
local settings = S.Config.Defaults().settings;
T.equals(S.Config.Get(settings, "filter.enabled"), true, "a setting is found by its path");
T.equals(S.Config.Get(settings, "retention.days.GENERAL"), 7, "General keeps seven days by default");
T.equals(S.Config.Get(settings, "filter.categories.lfg"), false, "looking for a group is not filtered by default");
T.equals(S.Config.Get(settings, "filter.channels.GUILD"), false, "guild chat is not filtered by default");
T.equals(S.Config.Get(settings, "capture.channels.OFFICER"), false, "officer chat is not recorded by default");
T.equals(S.Config.Get(settings, "retention.personCap"), 500, "five hundred messages per person by default");
T.equals(S.Config.Get(settings, "retention.totalCap"), 20000, "twenty thousand messages by default");
T.equals(S.Config.Get(settings, "there.is.nothing"), nil, "a setting that does not exist is nothing");
S.Config.Set(settings, "filter.channels.WORLD", false);
T.equals(settings.filter.channels.WORLD, false, "a setting is changed by its path");
S.Config.Set(settings, "a.new.setting", 3);
T.equals(settings.a.new.setting, 3, "a path is made where there was none");
local sanitized = S.Config.Sanitize("retention.totalCap", 7, 20000);
T.equals(sanitized, 1000, "a total limit below the minimum is pulled up");
T.equals(S.Config.Sanitize("ui.windowScale", 99, 1), 1.5, "the window scale is pulled back");
T.equals(S.Config.Sanitize("ui.windowX", 123.5, nil), 123.5, "the window place is a free number");
T.equals(S.Config.Sanitize("filter.enabled", "yes", true), true, "a switch that is not yes or no keeps its default");
