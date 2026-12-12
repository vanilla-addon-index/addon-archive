-- Help for the manual tests in the game.
--
-- FX.Run is a rehearsal with throw-away data: messages of a known age go into
-- a scratch archive that is never saved, the clean-up by age runs on that, and
-- the outcome is reported. Nothing of the player's archive is read or changed.
--
-- FX.PutOld and FX.RemoveOld do the same with back-dated messages of one
-- clearly named test person in the player's own archive, so that the clean-up
-- can be watched on really stored data and survives /reload.
local S = Spamurai;
local U = S.Util;
local FX = {};
S.Fixture = FX;

-- The test person of the back-dated messages (see FX.PutOld), and how many
-- days old they are made: around the seven days of General.
FX.TEST_NAME = "SpamuraiTest";
FX.AGES = { 8, 7, 6 };

-- The moment at that time of day on the day lying so many days before "today"
local function at(daysAgo, hour, minute, today)
	local year, month, day = U.civilFromDays(today - daysAgo);
	return S.Clock.time({ year = year, month = month, day = day, hour = hour, min = minute, sec = 0 });
end

-- Returns the lines of the report and true when every check held.
function FX.Run()
	local db = { realms = {} };
	local days = S.Config.Defaults().settings.retention.days;
	local archive = S.Store.Attach(db, "Fixture");
	local now = S.Clock.time();
	local today = U.dayOf(now);
	-- keep the clean-up that runs in passing from doing part of the work
	archive.lastPrune = now + 1;

	local function put(kind, sender, when, name)
		return archive:record({
			kind = kind, name = name, sender = sender, message = "fixture message for " .. sender,
			time = when, day = U.dayOf(when), char = "Fixture", recordNewPeople = true,
			caps = { personCap = 500, totalCap = 20000 }, days = days,
		});
	end

	local six = put("GENERAL", "Sixdays", at(6, 12, 0, today));
	local seven = put("GENERAL", "Sevendays", at(7, 12, 0, today));
	local night = put("GENERAL", "Beforemidnight", at(7, 23, 59, today));
	local morning = put("GENERAL", "Aftermidnight", at(6, 0, 1, today));
	local oldWhisper = put("WHISPER", "Oldwhisper", at(30, 12, 0, today));
	local whisper = put("WHISPER", "Whisper", at(29, 12, 0, today));
	local world = put("WORLD", "World", at(6, 12, 0, today), "World");
	archive:setPersonDays("Ownlimit", 3);
	local short = put("WHISPER", "Ownlimit", at(3, 12, 0, today));
	archive:setRecord("Skipped", false);
	put("WHISPER", "Skipped", at(0, 12, 0, today));

	local removed = archive:prune(now, days, true);
	local checks = {
		{ "a General message seven days old is gone", archive:get(seven) == nil },
		{ "a General message six days old is kept", archive:get(six) ~= nil },
		{ "one minute before midnight, seven days later: gone", archive:get(night) == nil },
		{ "one minute after midnight, six days later: kept", archive:get(morning) ~= nil },
		{ "a whisper thirty days old is gone", archive:get(oldWhisper) == nil },
		{ "a whisper twenty-nine days old is kept", archive:get(whisper) ~= nil },
		{ "a World message six days old is kept", archive:get(world) ~= nil },
		{ "a person's own limit of three days shortens the whisper's thirty days", archive:get(short) == nil },
		{ "a person set to skip was not stored", archive:person("Skipped") ~= nil and table.getn(archive:recordsOf("Skipped")) == 0 },
		{ "the scratch archive is not the player's", db ~= S.DB and db.realms.Fixture ~= nil },
	};
	local lines, good = {}, 0;
	for i = 1, table.getn(checks) do
		if checks[i][2] then
			good = good + 1;
			lines[table.getn(lines) + 1] = string.format(S.L.TestPass, checks[i][1]);
		else
			lines[table.getn(lines) + 1] = string.format(S.L.TestFail, checks[i][1]);
		end
	end
	table.insert(lines, 1, string.format(S.L.TestIntro, U.formatDateTime(now), removed));
	table.insert(lines, string.format(S.L.TestResult, good, table.getn(checks)));
	return lines, good == table.getn(checks);
end

-- Removes the test person with everything of them, so that neither an
-- earlier run nor a recording choice of the test person is in the way.
local function wipe(archive)
	archive:deletePerson(FX.TEST_NAME);
	archive.realm.people[FX.TEST_NAME] = nil;
	archive.peopleCount = U.count(archive.realm.people);
end

-- Puts back-dated test messages into the player's own archive: one per entry
-- of FX.AGES, all of the clearly named test person. The clean-up by age can
-- then be watched on really stored data, without waiting a week.
-- Returns how many were stored and General's limit in days, or nil and why not.
function FX.PutOld()
	local archive = S.Archive;
	if not archive then return nil; end
	if archive.readOnly then return nil, "readonly"; end
	local settings = S.DB.settings;
	local today = U.dayOf(S.Clock.time());
	local char = "?";
	if S.Init and type(S.Init.PlayerName) == "function" then char = S.Init.PlayerName() or "?"; end
	wipe(archive);
	-- the clean-up that runs in passing must not do part of the work
	archive.lastPrune = S.Clock.time();
	local stored = 0;
	for i = 1, table.getn(FX.AGES) do
		local age = FX.AGES[i];
		local when = at(age, 12, 0, today);
		local id = archive:record({
			kind = "GENERAL", sender = FX.TEST_NAME, message = string.format(S.L.TestOldMessage, age),
			time = when, day = U.dayOf(when), char = char,
			recordNewPeople = true, caps = settings.retention, days = settings.retention.days,
		});
		if id then stored = stored + 1; end
	end
	S.UI.Notify("fixture");
	return stored, settings.retention.days.GENERAL;
end

-- Removes the test person and everything of them. Returns how many went.
function FX.RemoveOld()
	local archive = S.Archive;
	if not archive or archive.readOnly then return 0; end
	local removed = archive:deletePerson(FX.TEST_NAME);
	wipe(archive);
	S.UI.Notify("fixture");
	return removed;
end
