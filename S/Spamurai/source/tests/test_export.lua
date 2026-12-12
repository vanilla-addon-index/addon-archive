-- Export: CSV that keeps a message together whatever it contains, readable
-- text grouped by day, the parts a long export is cut into, and the dates.
local S = T.start();
local U = S.Util;
local E = S.Export;
local A = S.Archive;

print("test_export: CSV fields")
T.equals(E.csvField("plain"), "plain", "a plain field stays as it is");
T.equals(E.csvField("a,b"), '"a,b"', "a field with a comma goes between quotes");
T.equals(E.csvField('He said "hi"'), '"He said ""hi"""', "quotes inside a field are doubled");
T.equals(E.csvField("line one\nline two"), '"line one\nline two"', "a line break inside a field stays inside quotes");
T.equals(E.csvField(nil), "", "nothing becomes an empty field");
T.equals(E.csvField(42), "42", "a number becomes text");

-- a tiny reader, to prove that what was written comes back as it was
local function parseCsv(text)
	local rows, row, field, quoted = {}, {}, "", false;
	local i, length = 1, string.len(text);
	while i <= length do
		local c = string.sub(text, i, i);
		if quoted then
			if c == '"' then
				if string.sub(text, i + 1, i + 1) == '"' then
					field = field .. '"';
					i = i + 1;
				else
					quoted = false;
				end
			else
				field = field .. c;
			end
		elseif c == '"' then
			quoted = true;
		elseif c == "," then
			table.insert(row, field);
			field = "";
		elseif c == "\n" then
			table.insert(row, field);
			table.insert(rows, row);
			row, field = {}, "";
		elseif c ~= "\r" then
			field = field .. c;
		end
		i = i + 1;
	end
	return rows;
end

print("test_export: a conversation as CSV")
T.at("2026-12-09 21:00:00");
local function store(kind, sender, message, extra)
	extra = extra or {};
	A:record({
		kind = kind, name = extra.name, sender = sender, message = message, time = T.now,
		day = U.dayOf(T.now), char = extra.char or "Apollyx", guild = extra.guild, out = extra.out,
		recordNewPeople = true, caps = S.DB.settings.retention, days = S.DB.settings.retention.days,
	});
	T.advance(61);
end
store("WHISPER", "Alice", 'He said "hi", then left');
store("WHISPER", "Alice", "line one\nline two", { out = true });
store("GENERAL", "Bob", "|cff1eff00|Hitem:19019|h[Thunderfury]|h|r for trade, cheap", { name = "General - Stormwind City" });
local ids = A:each();
local records = {};
for i = 1, table.getn(ids) do records[i] = A:get(ids[i]); end

local meta = { realm = "Netherforge", char = "Apollyx" };
local rows = parseCsv(E.csv(records, meta));
T.equals(table.getn(rows), 4, "three messages give three rows under one header");
T.equals(table.getn(rows[1]), 12, "the header has twelve columns");
T.equals(rows[1][12], "message (links)", "the last column holds the message with its links");
T.equals(table.getn(rows[2]), 12, "a row has twelve fields even when the message has commas");
T.equals(rows[2][2], "2026-12-09", "the date is its own field");
T.equals(rows[2][3], "21:00:00", "the time is its own field");
T.equals(rows[2][4], "Netherforge", "the realm is named");
T.equals(rows[2][5], "Apollyx", "the character that saw it is named");
T.equals(rows[2][6], "Alice", "the person is named");
T.equals(rows[2][7], "Alice", "the sender of an incoming whisper is the other person");
T.equals(rows[2][8], "In", "an incoming whisper says In");
T.equals(rows[2][11], 'He said "hi", then left', "the readable message comes back exactly");
T.equals(table.getn(rows[3]), 12, "a line break in a message does not make a new row");
T.equals(rows[3][7], "Apollyx", "the sender of an outgoing whisper is the character");
T.equals(rows[3][8], "Out", "an outgoing whisper says Out");
T.equals(rows[3][11], "line one\nline two", "the line break inside the message survives");
T.equals(rows[4][7], "Bob", "a channel message names who said it");
T.equals(rows[4][8], "Channel", "a channel message is neither in nor out");
T.equals(rows[4][9], "General - Stormwind City", "the channel is named as it was shown");
T.equals(rows[4][11], "[Thunderfury] for trade, cheap", "the readable column spells the link out");
T.equals(rows[4][12], "|cff1eff00|Hitem:19019|h[Thunderfury]|h|r for trade, cheap", "the link column keeps the usable link");

print("test_export: readable text")
local text = E.plain(records, meta, false);
local _, found = string.find(text, "In whisper from Alice: He said \"hi\", then left", 1, true);
T.check(found ~= nil, "the text says who whispered and what was said");
_, found = string.find(text, "Out whisper to Alice: line one", 1, true);
T.check(found ~= nil, "the text says to whom the player whispered");
_, found = string.find(text, "== 2026-12-09 ==", 1, true);
T.check(found ~= nil, "the text is grouped by day");
_, found = string.find(text, "|Hitem", 1, true);
T.check(found == nil, "without links the escape codes are gone");
_, found = string.find(text, "[Thunderfury] for trade, cheap", 1, true);
T.check(found ~= nil, "the words of a link stay");
_, found = string.find(text, "Messages: 3", 1, true);
T.check(found ~= nil, "the text says how many messages it holds");
local linked = E.plain(records, meta, true);
_, found = string.find(linked, "|cff1eff00|Hitem:19019|h[Thunderfury]|h|r", 1, true);
T.check(found ~= nil, "with links asked for the usable link is in the text");

T.at("2026-12-11 08:30:00");
store("GUILD", "Mate", "guild message with a guild", { guild = "ThunderClan" });
local lastIds = A:each();
local guildRows = parseCsv(E.csv({ A:get(lastIds[table.getn(lastIds)]) }, meta));
T.equals(table.getn(guildRows), 2, "a guild message gives one row under the header");
T.equals(guildRows[2][10], "ThunderClan", "the row names the guild the message belonged to");
T.equals(guildRows[2][8], "Channel", "a guild message is neither in nor out");
local allIds = A:each();
local all = {};
for i = 1, table.getn(allIds) do all[i] = A:get(allIds[i]); end
local twoDays = E.plain(all, meta, false);
local _, first = string.find(twoDays, "== 2026-12-09 ==", 1, true);
local _, second = string.find(twoDays, "== 2026-12-11 ==", 1, true);
T.check(first ~= nil and second ~= nil and second > first, "two days give two day headings in order");
_, found = string.find(twoDays, "Guild <ThunderClan> | Mate:", 1, true);
T.check(found ~= nil, "a guild message names the guild it belonged to");

print("test_export: a date range")
local fromDay, toDay = U.parseDate("2026-12-10"), U.parseDate("2026-12-31");
local ranged = A:each(function(rec) return S.Store.Match(rec, { fromDay = fromDay, toDay = toDay }); end);
T.equals(table.getn(ranged), 1, "the range holds the message of the eleventh only");
local rangeRecords = { A:get(ranged[1]) };
_, found = string.find(E.plain(rangeRecords, meta, false), "Messages: 1", 1, true);
T.check(found ~= nil, "the export says how many messages the range holds");
local searched = A:each(function(rec) return S.Store.Match(rec, { query = "whispered words" }); end);
T.equals(table.getn(searched), 0, "a search for words that nobody wrote finds nothing");
searched = A:each(function(rec) return S.Store.Match(rec, { query = "thunderfury" }); end);
T.equals(table.getn(searched), 1, "a search finds a message through the words of its link");
searched = A:each(function(rec) return S.Store.Match(rec, { kind = "WHISPER" }); end);
T.equals(table.getn(searched), 2, "a search can be limited to a channel");
T.check(S.Store.Match(records[1], { person = "Alice" }) and not S.Store.Match(records[1], { person = "Bob" }), "a search can be limited to a person");

print("test_export: long exports come in parts")
local parts = E.chunks(string.rep("a", 15000));
T.equals(table.getn(parts), 3, "15000 letters give three parts");
T.equals(table.concat(parts), string.rep("a", 15000), "the parts together are the whole text");
for i = 1, table.getn(parts) do
	T.check(string.len(parts[i]) <= E.CHUNK, "part " .. i .. " is not longer than the limit");
end
local letters = string.rep("\195\169", 4000);
parts = E.chunks(letters);
T.equals(table.concat(parts), letters, "text with two-byte letters survives the cutting");
for i = 1, table.getn(parts) do
	T.equals(U.mod(string.len(parts[i]), 2), 0, "part " .. i .. " does not end inside a two-byte letter");
end
T.equals(table.getn(E.chunks("")), 0, "nothing gives no parts");
T.equals(table.getn(E.chunks("short")), 1, "short text is one part");

print("test_export: dates")
T.equals(U.parseDate("2026-12-09"), U.parseDate("2026-12-09"), "the same date parses the same");
T.check(U.parseDate("2026-12-09") ~= nil, "a date in the box's format parses");
T.equals(U.parseDate("2026-13-01"), nil, "there is no thirteenth month");
T.equals(U.parseDate("2026-02-30"), nil, "there is no thirtieth of February");
T.equals(U.parseDate("2006-13-01"), nil, "a month without a zero in front is not accepted by the box");
T.equals(U.parseDate("later"), nil, "a word is not a date");
T.equals(U.parseDate(""), nil, "nothing is not a date");
T.equals(U.parseDate(20261209), U.parseDate("2026-12-09"), "a date as a number of eight digits parses too");
T.check(U.parseDate("2024-02-29") ~= nil and U.parseDate("2023-02-29") == nil, "the twenty-ninth of February exists only in leap years");
T.equals(U.formatDate(U.parseDate("2026-12-09")), "2026-12-09", "a day number turns back into its date");
T.check(U.parseDate("2026-12-10") - U.parseDate("2026-12-09") == 1, "consecutive days are one apart");
T.check(U.parseDate("2027-01-01") - U.parseDate("2026-12-31") == 1, "across a year too");
T.equals(U.parseDate("2024-03-01") - U.parseDate("2024-02-28"), 2, "the leap day counts");
T.equals(U.parseDate("2023-03-01") - U.parseDate("2023-02-28"), 1, "and in another year it is not there");
local parts2 = os.date("*t", T.now);
T.equals(U.dayOf(T.now), U.dayNumber(parts2.year, parts2.month, parts2.day), "the day of a moment is the day of its calendar date");
