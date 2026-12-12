-- Export of a selection of stored messages as text the player can copy.
-- Pure code. The game's own add-on Lua cannot write files, so the text goes
-- into an edit box; the window shows it in parts when it is long.
local S = Spamurai;
local U = S.Util;
local E = {};
S.Export = E;

E.CHUNK = 7000;

-- A CSV field. Quotes are doubled, and a field with a comma, quote or line
-- break goes between quotes, so the message stays one field.
function E.csvField(value)
	value = tostring(value or "");
	if string.find(value, '[",\r\n]') then
		return '"' .. string.gsub(value, '"', '""') .. '"';
	end
	return value;
end

local function channelText(rec)
	local label = S.Config.KIND_LABELS[rec.k] or rec.k;
	if rec.n and rec.n ~= "" then return rec.n; end
	return label;
end

local function senderOf(rec)
	if rec.o == 1 then return rec.c or "?"; end
	return rec.s;
end

local function directionOf(rec)
	if rec.k ~= "WHISPER" then return "Channel"; end
	if rec.o == 1 then return "Out"; end
	return "In";
end

-- One line per message with all the columns. meta = { realm = ..., char = ... }
function E.csv(records, meta)
	meta = meta or {};
	local out = { "id,date,time,realm,character,person,sender,direction,channel,guild,message (text),message (links)\r\n" };
	for i = 1, table.getn(records) do
		local rec = records[i];
		local parts = S.Clock.date("*t", rec.t);
		local date = "????-??-??";
		local time = "--:--:--";
		if type(parts) == "table" and parts.year then
			date = string.format("%04d-%02d-%02d", parts.year, parts.month, parts.day);
			time = string.format("%02d:%02d:%02d", parts.hour, parts.min, parts.sec);
		end
		local fields = {
			rec.i or (i + 1000000), date, time, meta.realm or "", rec.c or "", rec.s, senderOf(rec),
			directionOf(rec), channelText(rec), rec.g or "", U.plain(rec.m), rec.m,
		};
		for f = 1, table.getn(fields) do
			if f > 1 then table.insert(out, ","); end
			table.insert(out, E.csvField(fields[f]));
		end
		table.insert(out, "\r\n");
	end
	return table.concat(out);
end

-- Readable text, grouped by day. Links are kept when asked for, otherwise the
-- plain words are written out.
function E.plain(records, meta, keepLinks)
	meta = meta or {};
	local out = {};
	table.insert(out, "Spamurai " .. S.VERSION .. " - " .. S.TAGLINE .. "\n");
	table.insert(out, "Realm: " .. (meta.realm or "?") .. "   Character: " .. (meta.char or "?") .. "\n");
	table.insert(out, "Messages: " .. table.getn(records) .. "\n\n");
	local lastDay = nil;
	for i = 1, table.getn(records) do
		local rec = records[i];
		local day = U.formatDay(rec.t);
		if day ~= lastDay then
			table.insert(out, "== " .. day .. " ==\n");
			lastDay = day;
		end
		local message = rec.m;
		if not keepLinks then message = U.plain(rec.m); end
		local who = "(" .. (rec.c or "?") .. ") ";
		local line;
		if rec.k == "WHISPER" then
			if rec.o == 1 then
				line = who .. "Out whisper to " .. rec.s .. ": ";
			else
				line = who .. "In whisper from " .. rec.s .. ": ";
			end
		elseif rec.g and rec.g ~= "" then
			line = who .. channelText(rec) .. " <" .. rec.g .. "> | " .. senderOf(rec) .. ": ";
		else
			line = who .. channelText(rec) .. " | " .. senderOf(rec) .. ": ";
		end
		table.insert(out, "[" .. U.formatDateTime(rec.t) .. "] " .. line .. message .. "\n");
	end
	return table.concat(out);
end

-- Cuts text into parts the edit box can hold. Returns the parts.
function E.chunks(text)
	local parts = {};
	local length = string.len(text);
	local start = 1;
	while start <= length do
		local stop = math.min(start + E.CHUNK - 1, length);
		-- do not cut inside a multi-byte letter or an escape sequence
		if stop < length then
			local guard = 0;
			while stop > start and guard < 8 and string.byte(string.sub(text, stop, stop)) >= 128 do
				stop = stop - 1;
				guard = guard + 1;
			end
			local pipe = string.find(string.sub(text, math.max(start, stop - 12), stop), "|", 1, true);
			if pipe and stop - (math.max(start, stop - 12) + pipe - 1) < 12 then
				stop = math.max(start, stop - 12) + pipe - 2;
			end
		end
		table.insert(parts, string.sub(text, start, stop));
		start = stop + 1;
	end
	return parts;
end
