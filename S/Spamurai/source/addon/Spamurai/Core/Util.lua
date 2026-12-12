-- Small pure helpers shared by the core. No game API is used here.
local S = Spamurai;
local U = {};
S.Util = U;

function U.trim(s)
	if type(s) ~= "string" then return ""; end
	local _, first = string.find(s, "^%s*");
	local last = string.find(s, "%s*$");
	return string.sub(s, first + 1, last - 1);
end

-- Splits "a, b;c" into { "a", "b", "c" }. Empty pieces are dropped.
function U.split(s)
	local out = {};
	if type(s) ~= "string" then return out; end
	for piece in string.gfind(s, "([^,;\n]+)") do
		piece = U.trim(piece);
		if piece ~= "" then table.insert(out, piece); end
	end
	return out;
end

function U.join(list, separator)
	local out = "";
	for i = 1, table.getn(list) do
		if i > 1 then out = out .. separator; end
		out = out .. list[i];
	end
	return out;
end

-- True when list holds value. Player names keep their case; rule words and
-- channel names are compared without regard to case.
function U.listContains(list, value, ignoreCase)
	if type(list) ~= "table" or value == nil then return false; end
	for i = 1, table.getn(list) do
		local entry = list[i];
		if ignoreCase then
			if type(entry) == "string" and string.lower(entry) == string.lower(value) then return true; end
		elseif entry == value then
			return true;
		end
	end
	return false;
end

-- Adds value unless it is already there. Returns false when the list is full.
function U.listAdd(list, value, max)
	if U.listContains(list, value, true) then return true; end
	if max and table.getn(list) >= max then return false; end
	table.insert(list, value);
	return true;
end

function U.listRemove(list, value)
	for i = 1, table.getn(list) do
		if list[i] == value then
			table.remove(list, i);
			return true;
		end
	end
	return false;
end

function U.setOf(list, ignoreCase)
	local set = {};
	if type(list) ~= "table" then return set; end
	for i = 1, table.getn(list) do
		local entry = list[i];
		if ignoreCase then entry = string.lower(entry); end
		set[entry] = true;
	end
	return set;
end

function U.clamp(n, low, high)
	if n < low then return low; end
	if n > high then return high; end
	return n;
end

-- a modulo b. Lua 5.0 has no % operator.
function U.mod(a, b)
	return a - math.floor(a / b) * b;
end

-- value snapped to the grid low, low + step, low + 2 * step, ...
function U.snap(value, low, step)
	local steps = math.floor((value - low) / step + 0.5);
	local snapped = low + steps * step;
	-- drop the noise that floating point arithmetic leaves behind
	return tonumber(string.format("%.4f", snapped)) or snapped;
end

function U.deepcopy(source)
	if type(source) ~= "table" then return source; end
	local copy = {};
	for key, value in pairs(source) do copy[key] = U.deepcopy(value); end
	return copy;
end

-- Adds whatever is missing in target from defaults. Existing values are kept.
function U.copyDefaults(defaults, target)
	if type(target) ~= "table" then return defaults; end
	for key, value in pairs(defaults) do
		local current = target[key];
		if current == nil then
			target[key] = U.deepcopy(value);
		elseif type(value) == "table" and type(current) == "table" then
			U.copyDefaults(value, current);
		end
	end
	return target;
end

function U.count(t)
	local n = 0;
	if type(t) ~= "table" then return 0; end
	for _ in pairs(t) do n = n + 1; end
	return n;
end

-- The message as plain text: colour codes and link data go, the visible
-- link text stays. The stored message itself is never touched.
function U.plain(msg)
	if type(msg) ~= "string" then return ""; end
	local t = string.gsub(msg, "|c%x%x%x%x%x%x%x%x", "");
	t = string.gsub(t, "|H.-|h", "");
	t = string.gsub(t, "|h", "");
	t = string.gsub(t, "|r", "");
	t = string.gsub(t, "|%x", "");
	return t;
end

function U.truncate(s, max)
	if type(s) ~= "string" then return ""; end
	if string.len(s) <= max then return s; end
	if max <= 3 then return string.sub(s, 1, max); end
	return string.sub(s, 1, max - 3) .. "...";
end

-- Days since 1970-01-01 of a calendar date (Howard Hinnant's algorithm).
function U.dayNumber(year, month, day)
	if month <= 2 then year = year - 1; end
	local shifted = month + ((month > 2) and -3 or 9);
	local era = math.floor(year / 400);
	local yoe = year - era * 400;
	local doy = math.floor((153 * shifted + 2) / 5) + day - 1;
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy;
	return era * 146097 + doe - 719468;
end

-- The calendar date of a day number.
function U.civilFromDays(z)
	z = z + 719468;
	local era = math.floor(z / 146097);
	local doe = z - era * 146097;
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365);
	local year = yoe + era * 400;
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100));
	local mp = math.floor((5 * doy + 2) / 153);
	local day = doy - math.floor((153 * mp + 2) / 5) + 1;
	local month = mp + ((mp < 10) and 3 or -9);
	if month <= 2 then year = year + 1; end
	return year, month, day;
end

-- The local calendar day of a moment, as a day number.
function U.dayOf(t)
	local parts = S.Clock.date("*t", t);
	if type(parts) ~= "table" or not parts.year or not parts.month or not parts.day then return 0; end
	return U.dayNumber(parts.year, parts.month, parts.day);
end

function U.formatDate(day)
	local year, month, date = U.civilFromDays(day);
	return string.format("%04d-%02d-%02d", year, month, date);
end

-- "2006-12-09" (or 2006-12-09) as a day number, or nil when it is not a date.
function U.parseDate(text)
	if type(text) == "number" then
		local year, month, day = math.floor(text / 10000), U.mod(math.floor(text / 100), 100), U.mod(math.floor(text), 100);
		return U.parseDate(string.format("%04d-%02d-%02d", year, month, day));
	end
	if type(text) ~= "string" then return nil; end
	local _, _, year, month, day = string.find(U.trim(text), "^(%d%d%d%d)%-(%d%d)%-(%d%d)$");
	if not year then return nil; end
	year, month, day = tonumber(year), tonumber(month), tonumber(day);
	if month < 1 or month > 12 or day < 1 or day > 31 then return nil; end
	local number = U.dayNumber(year, month, day);
	local checkYear, checkMonth, checkDay = U.civilFromDays(number);
	if checkYear ~= year or checkMonth ~= month or checkDay ~= day then return nil; end
	return number;
end

function U.formatTime(t)
	local parts = S.Clock.date("*t", t);
	if type(parts) ~= "table" or not parts.hour then return "--:--"; end
	return string.format("%02d:%02d", parts.hour, parts.min);
end

function U.formatDateTime(t)
	local parts = S.Clock.date("*t", t);
	if type(parts) ~= "table" or not parts.year then return "????-??-?? --:--:--"; end
	return string.format("%04d-%02d-%02d %02d:%02d:%02d", parts.year, parts.month, parts.day, parts.hour, parts.min, parts.sec);
end

function U.formatDay(t)
	if type(t) ~= "number" then return "????-??-??"; end
	return U.formatDate(U.dayOf(t));
end
