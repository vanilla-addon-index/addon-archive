-- The archive: storing once, per-person choices, deletion, count limits,
-- the seven-day limit by calendar day, realms, and loading old or damaged
-- saved data.
local S = T.start();
local U = S.Util;
local ST = S.Store;
local A = S.Archive;

local function put(archive, sender, message, kind, extra)
	extra = extra or {};
	T.advance(extra.step or 1);
	return archive:record({
		kind = kind or "GENERAL", name = extra.name, sender = sender, message = message or ("message from " .. sender),
		time = T.now, day = U.dayOf(T.now), char = extra.char or "Apollyx", guild = extra.guild, out = extra.out,
		recordNewPeople = S.DB.settings.capture.recordNewPeople,
		caps = S.DB.settings.retention, days = S.DB.settings.retention.days,
	});
end

print("test_store: storing")
T.equals(A:recordCount(), 0, "a new archive is empty");
local first = put(A, "Alice", "hello there");
T.check(first ~= nil, "a message is stored");
T.equals(A:recordCount(), 1, "one message stored");
local alice = A:recordsOf("Alice");
T.equals(table.getn(alice), 1, "the message is listed under its person");
T.equals(alice[1].s, "Alice", "the record names the person");
T.equals(alice[1].m, "hello there", "the record keeps the message as it was");
T.equals(alice[1].k, "GENERAL", "the record names the channel");
T.equals(alice[1].c, "Apollyx", "the record names the character that saw it");
T.equals(alice[1].d, U.dayOf(T.now), "the record carries its day");
T.equals(table.getn(A:recordsOf("Nobody")), 0, "a person without messages has an empty list");

put(A, "Alice", "same words");
put(A, "Alice", "same words");
T.equals(table.getn(A:recordsOf("Alice")), 3, "two messages with the same text are two records");

local withName = put(A, "Alice", "in stormwind", "GENERAL", { name = "General - Stormwind City" });
T.equals(A:get(withName).n, "General - Stormwind City", "the channel name as shown is stored with the message");
local out = put(A, "Alice", "an outgoing whisper", "WHISPER", { out = true });
T.equals(A:get(out).o, 1, "an outgoing whisper is marked as outgoing");
put(A, "Mate", "guild talk", "GUILD", { guild = "ThunderClan" });
put(A, "Mate", "later guild talk", "GUILD", { guild = "Sea Wolves" });
T.equals(A:recordsOf("Mate")[1].g, "ThunderClan", "a guild message records which guild it belonged to");
T.equals(A:recordsOf("Mate")[2].g, "Sea Wolves", "after a guild change new messages carry the new guild");
local guilds = A:guilds();
T.equals(table.getn(guilds), 2, "both guilds are listed in the guild view");

print("test_store: recording choices")
A:setRecord("Bob", false);
local id, why = put(A, "Bob", "not for me");
T.check(id == nil and why == "skip", "a person set to skip is not recorded");
T.equals(table.getn(A:recordsOf("Bob")), 0, "nothing is stored for a skipped person");
local before = table.getn(A:recordsOf("Alice"));
A:setRecord("Alice", false);
put(A, "Alice", "still not stored");
T.equals(table.getn(A:recordsOf("Alice")), before, "stopping the recording keeps the earlier messages");
A:setRecord("Alice", true);
put(A, "Alice", "stored again");
T.equals(table.getn(A:recordsOf("Alice")), before + 1, "recording can be started again for the same person");

S.DB.settings.capture.recordNewPeople = false;
local newbie, reason = put(A, "Newbie");
T.check(newbie == nil and reason == "nonew", "a new person is not recorded when that is switched off");
T.check(A:person("Newbie") == nil, "switching off new people does not leave empty person records behind");
put(A, "Alice", "known people are still recorded");
T.equals(table.getn(A:recordsOf("Alice")), before + 2, "a person that is already known keeps being recorded");
S.DB.settings.capture.recordNewPeople = true;

print("test_store: deleting")
put(A, "Carol", "one"); put(A, "Carol", "two"); put(A, "Carol", "three");
A:setPersonDays("Carol", 14);
A:setRecord("Carol", false);
T.equals(A:deletePerson("Carol"), 3, "all messages of a person are deleted");
T.equals(table.getn(A:recordsOf("Carol")), 0, "nothing is left for the person");
T.equals(A:person("Carol").r, false, "deleting does not reset the person's skip choice");
T.equals(A:person("Carol").days, 14, "deleting does not reset the person's own limit");

T.at("2026-12-01 12:00:00"); put(A, "Dave", "first day");
T.at("2026-12-05 12:00:00"); put(A, "Dave", "fifth day");
T.at("2026-12-09 12:00:00"); put(A, "Dave", "ninth day");
T.equals(A:deletePerson("Dave", U.parseDate("2026-12-02"), U.parseDate("2026-12-08")), 1, "a date range removes only the messages inside it");
T.equals(table.getn(A:recordsOf("Dave")), 2, "the messages outside the range stay");

print("test_store: count limits")
local personCap = S.DB.settings.retention.personCap;
S.DB.settings.retention.personCap = 50;
for i = 1, 60 do put(A, "Elle", "message number " .. i); end
local elle = A:recordsOf("Elle");
T.equals(table.getn(elle), 50, "a person keeps at most the per-person limit");
T.equals(elle[1].m, "message number 11", "the oldest messages of the person go first");
S.DB.settings.retention.personCap = personCap;

local totalCap = S.DB.settings.retention.totalCap;
S.DB.settings.retention.totalCap = 1000;
A:setRecord("Zed", false);
for p = 1, 30 do
	for i = 1, 50 do put(A, "Person" .. p, "filler " .. i); end
end
T.equals(A:recordCount(), 1000, "the archive never grows past the total limit");
T.check(A:get(first) == nil, "the oldest message of all is the first to go when the total limit is reached");
T.equals(A:person("Zed").r, false, "a skipped person stays skipped after messages were removed for the count limit");
S.DB.settings.retention.totalCap = totalCap;

print("test_store: limits survive logout and login")
local countBefore = A:recordCount();
T.reload(S);
A = S.Archive;
T.equals(A:recordCount(), countBefore, "every record is back after reload");
T.equals(A:person("Zed").r, false, "a skipped person is still skipped after reload");
local afterReload, skipReason = put(A, "Zed");
T.check(afterReload == nil and skipReason == "skip", "a skipped person is still skipped in practice after reload");
local newest = put(A, "Alice", "after the reload");
T.check(A:get(newest) ~= nil and newest ~= first, "new records get their own id after reload");
T.check(table.getn(A:recordsOf("Elle")) <= 50, "the per-person limit still holds after reload");

print("test_store: seven days, by calendar day")
S = T.start("Days");
A = S.Archive;
local days = S.DB.settings.retention.days;
T.at("2026-12-02 23:59:00"); local late = put(A, "Anna", "late at night", "GENERAL");
T.at("2026-12-03 00:01:00"); local early = put(A, "Anna", "early in the morning", "GENERAL");
T.at("2026-12-09 12:00:00");
T.equals(A:prune(T.now, days, true), 1, "after seven days the General message of that day is gone");
T.check(A:get(late) == nil, "a message from seven days ago is pruned");
T.check(A:get(early) ~= nil, "a message from six days ago is kept");
-- one minute either side of midnight are different days
T.at("2026-12-09 23:59:00"); local night = put(A, "Anna", "just before midnight", "GENERAL");
T.check(A:get(early) ~= nil, "at 23:59 on the ninth the message of the third is still there, six days old");
T.at("2026-12-10 00:01:00"); local morning = put(A, "Anna", "just after midnight", "GENERAL");
T.check(A:get(early) == nil, "two minutes later a new day began: the message of the third went by itself, seven days old");
T.at("2026-12-16 23:59:00");
T.equals(A:prune(T.now, days, true), 1, "at 23:59 on the sixteenth the message of the ninth is gone");
T.check(A:get(night) == nil and A:get(morning) ~= nil, "a message from seven days ago is pruned, one from six days ago is kept");
T.at("2026-12-17 00:01:00");
T.equals(A:prune(T.now, days, true), 1, "one minute later the message of the tenth goes");
T.check(A:get(morning) == nil, "the day is what counts, not the hours: two minutes made a whole day");

T.at("2026-12-09 12:00:00");
local world = put(A, "Walter", "world message", "WORLD", { name = "World" });
local yell = put(A, "Yara", "a yell", "YELL");
local whisper = put(A, "Wilma", "a whisper", "WHISPER");
T.at("2026-12-17 00:01:00");
T.equals(A:prune(T.now, days, true), 2, "World and Yell use the same seven days");
T.check(A:get(world) == nil and A:get(yell) == nil, "World and Yell messages are pruned after seven days");
T.check(A:get(whisper) ~= nil, "a whisper is still there after eight days");
T.at("2027-01-08 12:00:00");
T.equals(A:prune(T.now, days, true), 1, "a whisper goes after thirty days");

print("test_store: the shorter limit applies")
T.at("2026-12-09 12:00:00");
A:setPersonDays("Pia", 90);
T.equals(A:person("Pia").days, 90, "a limit can be chosen for a person who has no messages yet");
local piaGeneral = put(A, "Pia", "general message", "GENERAL");
local piaWhisper = put(A, "Pia", "whisper message", "WHISPER");
T.at("2026-12-17 12:00:00");
A:prune(T.now, days, true);
T.check(A:get(piaGeneral) == nil, "a person's longer limit does not extend General's seven days");
T.check(A:get(piaWhisper) ~= nil, "and it does keep the person's whispers beyond eight days");

T.at("2026-12-09 12:00:00");
A:setPersonDays("Quin", 3);
T.equals(A:person("Quin").days, 3, "the person's shorter limit is stored");
local quinWhisper = put(A, "Quin", "whisper message", "WHISPER");
local quinGeneral = put(A, "Quin", "general message", "GENERAL");
T.at("2026-12-12 12:00:00");
A:prune(T.now, days, true);
T.check(A:get(quinWhisper) == nil, "a person's shorter limit shortens the whisper's thirty days");
T.check(A:get(quinGeneral) == nil, "a person's shorter limit applies to every channel of that person");

A:setPersonDays("Rosa", 30);
T.at("2026-12-09 12:00:00");
local rosaGeneral = put(A, "Rosa", "general message", "GENERAL");
T.at("2026-12-17 12:00:00");
A:prune(T.now, days, true);
T.check(A:get(rosaGeneral) == nil, "a person's limit of thirty days does not keep a General message for thirty days");
T.equals(A:prune(T.now, days, false), 0, "without forcing, the cleanup does not run again right away");

print("test_store: realms")
local other = S.Store.Attach(S.DB, "OtherRealm");
T.equals(other:recordCount(), 0, "another realm has its own, empty archive");
T.at("2026-12-09 12:00:00");
put(other, "Anna", "same name, other realm", "WHISPER");
T.equals(table.getn(other:recordsOf("Anna")), 1, "the person exists on the other realm");
T.equals(table.getn(A:recordsOf("Anna")), 0, "but not in the first realm's archive any more than before");
T.check(other ~= A and other.realm ~= A.realm, "the two archives are separate tables");

print("test_store: damaged and old saved data")
S = T.start("Repair");
A = S.Archive;
put(A, "Alice", "good record");
local realm = A.realm;
realm.msgs[9001] = { i = 9001 };
realm.msgs[9002] = { i = 9002, t = 5, d = 5, k = "GENERAL", s = 42, m = "no person" };
table.insert(A:person("Alice").ids, 424242);
A:person("Alice").n = 2;
T.reload(S);
A = S.Archive;
T.equals(A.dropped, 2, "two malformed records were dropped and counted");
T.equals(A:recordCount(), 1, "the good record survived");
T.equals(table.getn(A:recordsOf("Alice")), 1, "the person's list was rebuilt from the records");
T.equals(A:person("Alice").ids[1], A:recordsOf("Alice")[1].i, "the person's list holds only records that exist");
local nextId = put(A, "Alice", "after repair");
T.check(nextId > 1 and A:get(nextId) ~= nil, "new records continue after the repaired ones");

-- a database saved by a newer Spamurai is left alone
S = T.start("Future");
A = S.Archive;
put(A, "Alice", "kept");
S.DB.version = 99;
S.DB.realms.Future.marker = "untouched";
T.reload(S);
A = S.Archive;
T.check(A.readOnly == true, "an archive from a newer version is read only");
T.equals(A:recordCount(), 1, "its records can still be read");
local refused, whyNot = put(A, "Alice", "not written");
T.check(refused == nil and whyNot == "readonly", "nothing is written into it");
T.equals(A:deletePerson("Alice"), 0, "nothing is deleted from it");
T.equals(A:deleteEverything(), 0, "not even everything");

-- an unversioned database from before versions were written
local old = {
	settings = { filter = { enabled = false, repeatWindow = 99 } },
	realms = {
		Old = {
			nextId = 3, count = 1, order = { 1 }, people = { Gone = { ids = { 1 } } },
			msgs = { [1] = { i = 1, t = 1000000, d = 19000, k = "WHISPER", s = "Oldie", m = "old message", c = "Apollyx" } },
		},
	},
};
local db, report = S.Config.Load(old);
T.equals(report.migratedFrom, 0, "an unversioned database is reported as migrated");
T.equals(db.version, S.Config.SCHEMA, "and brought to the current version");
T.check(db.settings.filter.enabled == false, "the setting the player made is kept");
T.equals(db.settings.filter.repeatWindow, 100, "a valid number is kept, on the grid of its steps");
T.equals(db.settings.retention.personCap, 500, "a missing setting gets its default");
local oldStore = S.Store.Attach(db, "Old");
T.equals(oldStore:recordCount(), 1, "the old record is still there");
T.equals(table.getn(oldStore:recordsOf("Oldie")), 1, "the person's list was rebuilt for it");
T.check(oldStore:person("Gone") ~= nil, "an entry without messages is kept for its choices");
local migratedId = put(oldStore, "Oldie", "new message");
T.equals(migratedId, 3, "ids continue after the old ones");

-- settings with values that make no sense
local odd, _ = S.Config.Load({ version = 1, settings = {
	retention = { days = { GENERAL = 5000 }, personCap = "abc", totalCap = 5 },
	filter = { repeatWindow = 1, channels = "garbage", categories = { lfg = "yes" }, allowed = "nope", blockWords = { "A", "A", 42, "  b  " } },
	ui = { windowScale = 9, minimap = 1 },
} });
local oddSettings = odd.settings;
T.equals(oddSettings.retention.days.GENERAL, 365, "a day limit beyond the maximum is pulled back");
T.equals(oddSettings.retention.personCap, 500, "a limit that is not a number gets its default");
T.equals(oddSettings.retention.totalCap, 1000, "a limit below the minimum is pulled up");
T.equals(oddSettings.filter.repeatWindow, 5, "the repeat window stays inside its limits");
T.check(type(oddSettings.filter.channels) == "table" and oddSettings.filter.channels.GENERAL == true, "channel switches that are not a table get the defaults");
T.check(oddSettings.filter.categories.lfg == false, "a switch that is not true or false gets its default");
T.equals(table.getn(oddSettings.filter.allowed), 0, "a list that is not a list is emptied");
T.equals(table.getn(oddSettings.filter.blockWords), 2, "a list loses doubles and things that are not text");
T.equals(oddSettings.filter.blockWords[1], "a", "custom phrases are kept in lower case");
T.equals(oddSettings.ui.windowScale, 1.5, "the window scale stays inside its limits");
T.check(oddSettings.ui.minimap == true, "a switch that is a number gets its default");
local fresh, freshReport = S.Config.Load("garbage");
T.check(freshReport.fresh and type(fresh.realms) == "table", "saved data that is not a table gives a fresh start");

print("test_store: person entries stay bounded")
S = T.start("Crowd");
A = S.Archive;
local realMax = S.Store.MAX_PEOPLE;
S.Store.MAX_PEOPLE = 5;
for i = 1, 8 do put(A, "Empty" .. i, "soon gone " .. i); end
A:setRecord("Excluded", false);
A:deleteEverything();
T.equals(A:personCount(), 9, "eight empty entries and one skipped person");
for i = 1, 4 do put(A, "New" .. i, "hello " .. i); end
T.equals(A:personCount(), 9, "adding people drops empty entries without choices, so the count does not grow");
T.check(A:person("Empty1") == nil, "the oldest empty entry without a choice is the one that goes");
T.check(A:person("Excluded") ~= nil, "a skipped person is never dropped from the list");
T.check(A:person("New4") ~= nil, "the people with messages are all there");
S.Store.MAX_PEOPLE = realMax;

print("test_store: the self-test with throw-away data")
local own = S.Archive:recordCount();
local lines, good = S.Fixture.Run();
T.check(good, "the self-test's checks hold on this machine's clock");
for i = 1, table.getn(lines) do
	T.check(string.find(lines[i], "FAIL", 1, true) == nil, "self-test line " .. i .. ": " .. lines[i]);
end
T.equals(table.getn(lines), 12, "a line per check, the introduction and the result");
S.Fixture.Run();
T.equals(S.Archive:recordCount(), own, "the self-test leaves the archive alone");
T.check(S.DB.realms.Fixture == nil, "and puts nothing into the saved database");

print("test_store: back-dated test messages in the player's own archive")
local name = S.Fixture.TEST_NAME;
local ownPeople = S.Archive:personCount();
own = S.Archive:recordCount();
S.Archive:setRecord(name, false);
local stored, generalDays, why = S.Fixture.PutOld();
T.check(stored == 3 and generalDays == 7 and why == nil, "three back-dated test messages are stored, and General's limit is reported");
local testMessages = S.Archive:recordsOf(name);
T.equals(table.getn(testMessages), 3, "all three are there before the clean-up, whatever was chosen for the test person before");
T.check(testMessages[1].d == U.dayOf(T.now) - 8 and testMessages[3].d == U.dayOf(T.now) - 6, "dated eight and six days back");
T.equals(testMessages[1].c, "Apollyx", "marked with the character that put them there");
T.check(testMessages[1].m ~= testMessages[2].m, "and a text that tells them apart");
T.check(S.Archive:recordCount() == own + 3, "the player's own messages are untouched");
S.Archive:prune(T.now, S.DB.settings.retention.days, false);
T.equals(table.getn(S.Archive:recordsOf(name)), 3, "the clean-up in passing leaves them alone for the moment");
T.reload(S);
S.Archive:prune(T.now, S.DB.settings.retention.days, true);
local left = S.Archive:recordsOf(name);
T.equals(table.getn(left), 1, "the forced clean-up, after a reload, removes the ones eight and seven days old");
T.equals(left[1].d, U.dayOf(T.now) - 6, "and keeps the one six days old");
T.equals(S.Fixture.PutOld(), 3, "putting them again starts from the beginning");
T.equals(table.getn(S.Archive:recordsOf(name)), 3, "with nothing left over from the run before");
T.equals(S.Fixture.RemoveOld(), 3, "the test person's messages can all be removed again");
T.check(S.Archive:person(name) == nil, "together with the test person");
T.equals(S.Archive:recordCount(), own, "so that the archive is as it was");
T.equals(S.Archive:personCount(), ownPeople, "in messages and in people");
S = T.start("Elsewhere");
S.DB.readOnly = true;
S.Archive = S.Store.Attach(S.DB, "Elsewhere");
stored, why = S.Fixture.PutOld();
T.check(stored == nil and why == "readonly", "nothing is put into an archive written by a newer Spamurai");
T.equals(S.Fixture.RemoveOld(), 0, "and nothing is removed from it");
