-- The archive of one realm: what is stored, for how long, and what goes first.
--
-- Layout inside the SavedVariables (version 1):
--   realms[realm] = {
--     nextId, count, order = { id, ... }, head, tail,
--     people = { [name] = { r = false, days = 30, ids = { id, ... }, n, last } },
--     msgs = { [id] = { i, t, d, k, s, m, c, n, g, o } },
--   }
-- A record: i id, t time, d day number, k channel kind, s person, m message,
-- c character that saw it, n channel name as shown, g guild, o 1 when an
-- outgoing whisper. Each message is stored once, whatever shows it.
local S = Spamurai;
local U = S.Util;
local ST = {};
S.Store = ST;

ST.MAX_PEOPLE = 3000;       -- beyond this, empty person entries are dropped
ST.PRUNE_INTERVAL = 60;     -- seconds between the cleanups by age
ST.COMPACT_AFTER = 1024;    -- gaps in the id list before it is rebuilt

local Store = {};
Store.__index = Store;

local function validRecord(id, rec)
	if type(id) ~= "number" or type(rec) ~= "table" then return false; end
	if type(rec.t) ~= "number" or type(rec.d) ~= "number" then return false; end
	if type(rec.s) ~= "string" or rec.s == "" then return false; end
	if type(rec.m) ~= "string" or type(rec.k) ~= "string" or rec.k == "" then return false; end
	if rec.i ~= nil and rec.i ~= id then return false; end
	return true;
end

-- Checks a realm loaded from disk and rebuilds its indexes from the records
-- themselves. Returns how many malformed records had to be dropped.
function ST.Repair(realm)
	local dropped = 0;
	local msgs = {};
	if type(realm.msgs) == "table" then
		for id, rec in pairs(realm.msgs) do
			if validRecord(id, rec) then
				msgs[id] = rec;
			else
				dropped = dropped + 1;
			end
		end
	end
	realm.msgs = msgs;

	local order = {};
	local nextId = tonumber(realm.nextId) or 1;
	for id in pairs(msgs) do
		table.insert(order, id);
		if id >= nextId then nextId = id + 1; end
	end
	table.sort(order);
	realm.order = order;
	realm.head = 1;
	realm.tail = table.getn(order);
	realm.count = realm.tail;
	realm.nextId = nextId;

	-- per-person lists are rebuilt from the records, so they cannot drift
	local people = {};
	if type(realm.people) == "table" then
		for name, person in pairs(realm.people) do
			if type(name) == "string" and type(person) == "table" then
				people[name] = person;
			else
				dropped = dropped + 1;
			end
		end
	end
	local withMessages = {};
	for i = 1, realm.tail do
		local rec = msgs[order[i]];
		local name = rec.s;
		local person = people[name];
		if not person then
			person = {};
			people[name] = person;
		end
		if not withMessages[name] then
			withMessages[name] = {};
			person.ids = withMessages[name];
		end
		table.insert(person.ids, rec.i or order[i]);
	end
	for name, person in pairs(people) do
		if not withMessages[name] then person.ids = {}; end
		person.n = table.getn(person.ids);
		if type(person.r) ~= "boolean" then person.r = nil; end
		if type(person.w) == "table" then
			local w = person.w;
			person.w = {};
			if type(w.tabs) == "boolean" then person.w.tabs = w.tabs; end
			if type(w.record) == "boolean" then person.w.record = w.record; end
			local days = tonumber(w.days);
			if days and days >= 1 and days <= S.Config.RANGES.day[2] then person.w.days = math.floor(days); end
			if not next(person.w) then person.w = nil; end
		else person.w = nil; end
		person.days = tonumber(person.days);
		if person.days and (person.days < 1 or person.days > S.Config.RANGES.day[2]) then person.days = nil; end
	end
	realm.people = people;
	return dropped;
end

-- Binds the archive of one realm, creating or repairing it when needed.
function ST.Attach(db, realmName)
	local self = setmetatable({}, Store);
	self.db = db;
	self.name = realmName;
	self.readOnly = db.readOnly == true;
	self.lastPrune = nil;
	if type(db.realms[realmName]) ~= "table" then
		db.realms[realmName] = { nextId = 1, count = 0, order = {}, head = 1, tail = 0, people = {}, msgs = {} };
	end
	self.realm = db.realms[realmName];
	self.dropped = ST.Repair(self.realm);
	self.peopleCount = U.count(self.realm.people);
	return self;
end

-- The gaps that removed records left in the id list are rebuilt now and then.
function Store:compact()
	local realm = self.realm;
	if realm.head <= ST.COMPACT_AFTER or realm.head * 2 <= realm.tail then return; end
	local fresh = {};
	for i = realm.head, realm.tail do
		local id = realm.order[i];
		if id and realm.msgs[id] then table.insert(fresh, id); end
	end
	realm.order = fresh;
	realm.head = 1;
	realm.tail = table.getn(fresh);
end

-- Too many people known without a message: drop the oldest plain entry.
function Store:boundPeople(keep)
	if self.peopleCount <= ST.MAX_PEOPLE then return; end
	local oldestName, oldestTime = nil, nil;
	for name, person in pairs(self.realm.people) do
		if name ~= keep and person.n == 0 and person.r ~= false and person.days == nil and not person.w then
			local last = person.last or 0;
			if not oldestTime or last < oldestTime then oldestName, oldestTime = name, last; end
		end
	end
	if oldestName then
		self.realm.people[oldestName] = nil;
		self.peopleCount = self.peopleCount - 1;
	end
end

function Store:person(name)
	return self.realm.people[name];
end

function Store:get(id)
	return self.realm.msgs[id];
end

function Store:personCount()
	return self.peopleCount;
end

function Store:recordCount()
	return self.realm.count;
end

-- Every stored message of one person, oldest first.
function Store:recordsOf(name)
	local person = self.realm.people[name];
	local out = {};
	if not person or not person.ids then return out; end
	for i = 1, table.getn(person.ids) do
		local rec = self.realm.msgs[person.ids[i]];
		if rec then table.insert(out, rec); end
	end
	return out;
end

-- The names known for this realm with their counts, in alphabetical order.
function Store:peopleList()
	local list = {};
	for name, person in pairs(self.realm.people) do
		table.insert(list, { name = name, n = person.n or 0, last = person.last, record = person.r, days = person.days });
	end
	table.sort(list, function(a, b) return a.name < b.name; end);
	return list;
end

-- Ids of the stored messages that pass the test, in arrival order.
function Store:each(predicate)
	local realm = self.realm;
	local out = {};
	for i = realm.head, realm.tail do
		local id = realm.order[i];
		local rec = id and realm.msgs[id];
		if rec and (not predicate or predicate(rec)) then table.insert(out, id); end
	end
	return out;
end

-- Guilds seen in guild messages, with the number of messages, largest first.
function Store:guilds()
	local counts = {};
	for _, id in ipairs(self:each(function(rec) return rec.g ~= nil; end)) do
		local rec = self.realm.msgs[id];
		counts[rec.g] = (counts[rec.g] or 0) + 1;
	end
	local list = {};
	for name, n in pairs(counts) do table.insert(list, { name = name, n = n }); end
	table.sort(list, function(a, b)
		if a.n ~= b.n then return a.n > b.n; end
		return a.name < b.name;
	end);
	return list;
end

-- How many stored messages each logical channel has.
function Store:countsByKind()
	local counts = {};
	for _, id in ipairs(self:each()) do
		local rec = self.realm.msgs[id];
		counts[rec.k] = (counts[rec.k] or 0) + 1;
	end
	return counts;
end

function Store:delete(id)
	local realm = self.realm;
	local rec = realm.msgs[id];
	if not rec then return false; end
	realm.msgs[id] = nil;
	realm.count = realm.count - 1;
	local person = realm.people[rec.s];
	if person and person.ids then
		for i = 1, table.getn(person.ids) do
			if person.ids[i] == id then
				table.remove(person.ids, i);
				break;
			end
		end
		person.n = table.getn(person.ids);
	end
	return true;
end

-- Removes the oldest stored message there is. Returns false when none is left.
function Store:removeOldest()
	local realm = self.realm;
	local index = realm.head;
	while index <= realm.tail and not realm.msgs[realm.order[index]] do index = index + 1; end
	if index > realm.tail then return false; end
	local id = realm.order[index];
	realm.order[index] = nil;
	realm.head = index + 1;
	return self:delete(id);
end

-- Count limits: the oldest messages go first, for the person and for everyone.
function Store:enforceCaps(person, caps)
	local personCap = tonumber(caps.personCap) or 500;
	local totalCap = tonumber(caps.totalCap) or 20000;
	local guard = 0;
	while person.n > personCap and person.ids[1] and guard < 100000 do
		guard = guard + 1;
		if not self:delete(person.ids[1]) then break; end
	end
	guard = 0;
	while self.realm.count > totalCap and guard < 100000 do
		guard = guard + 1;
		if not self:removeOldest() then break; end
	end
	self:compact();
end

-- Stores one message once. Returns its id, or nil and why not.
--   input: kind, name, sender, message, time, day, char, guild, out,
--          recordNewPeople, caps = settings.retention, days = settings.retention.days
-- A person that is not recorded ("skip") stays that way; a person that is
-- not known is only added when new people are recorded automatically.
function Store:record(input)
	if self.readOnly then return nil, "readonly"; end
	local realm = self.realm;
	local name = input.sender;
	if type(name) ~= "string" or name == "" then return nil, "invalid"; end
	if type(input.message) ~= "string" or input.message == "" then return nil, "invalid"; end
	local person = realm.people[name];
	if person and person.r == false then return nil, "skip"; end
	if input.kind == "WHISPER" and person and person.w and person.w.record == false then return nil, "skip"; end
	if not person and not input.recordNewPeople then return nil, "nonew"; end

	local id = realm.nextId;
	realm.nextId = id + 1;
	local rec = { i = id, t = input.time, d = input.day, k = input.kind, s = name, m = input.message, c = input.char };
	if input.kind == "WHISPER" and input.whisperWire then rec.wv = 1; end
	if input.name then rec.n = input.name; end
	if input.guild then rec.g = input.guild; end
	if input.out then rec.o = 1; end
	realm.msgs[id] = rec;
	realm.tail = realm.tail + 1;
	realm.order[realm.tail] = id;
	realm.count = realm.count + 1;

	if not person then
		person = { ids = {}, n = 0 };
		realm.people[name] = person;
		self.peopleCount = self.peopleCount + 1;
		self:boundPeople(name);
	end
	person.ids = person.ids or {};
	table.insert(person.ids, id);
	person.n = table.getn(person.ids);
	person.last = input.time;

	self:enforceCaps(person, input.caps or {});
	self:prune(input.time, input.days, false);
	return id;
end

-- Cleanup by age. A message goes when its calendar day is this many days old:
-- the channel's limit, or the person's own limit when that is shorter.
-- Runs at most once a minute unless forced.
function Store:prune(now, days, force)
	days = days or {};
	if not force and self.lastPrune and (now - self.lastPrune) < ST.PRUNE_INTERVAL then return 0; end
	self.lastPrune = now;
	local realm = self.realm;
	if self.readOnly or realm.count == 0 then return 0; end
	local today = U.dayOf(now);
	local expired = {};
	for i = realm.head, realm.tail do
		local id = realm.order[i];
		local rec = id and realm.msgs[id];
		if rec then
			local limit = tonumber(days[rec.k]) or 30;
			local person = realm.people[rec.s];
			if rec.k == "WHISPER" and person and person.w and person.w.days then limit = person.w.days; end
			local own = person and tonumber(person.days);
			if own then limit = math.min(limit, own); end
			if (today - rec.d) >= limit then table.insert(expired, id); end
		end
	end
	for i = 1, table.getn(expired) do self:delete(expired[i]); end
	self:compact();
	return table.getn(expired);
end

-- Every stored message of a person, or only those on the days fromDay..toDay.
-- The person's recording choice and limit are kept.
function Store:deletePerson(name, fromDay, toDay)
	if self.readOnly then return 0; end
	local person = self.realm.people[name];
	if not person or not person.ids then return 0; end
	local ids = {};
	for i = 1, table.getn(person.ids) do ids[i] = person.ids[i]; end
	local removed = 0;
	for i = 1, table.getn(ids) do
		local rec = self.realm.msgs[ids[i]];
		if rec and (not fromDay or rec.d >= fromDay) and (not toDay or rec.d <= toDay) then
			if self:delete(ids[i]) then removed = removed + 1; end
		end
	end
	self:compact();
	return removed;
end

-- Everything on this realm. Recording choices are kept.
function Store:deleteEverything()
	if self.readOnly then return 0; end
	local realm = self.realm;
	local removed = realm.count;
	realm.msgs = {};
	realm.order = {};
	realm.head = 1;
	realm.tail = 0;
	realm.count = 0;
	for _, person in pairs(realm.people) do
		person.ids = {};
		person.n = 0;
	end
	return removed;
end

-- The person's recording choice: true, false, or nil to follow the default.
function Store:setRecord(name, record)
	if self.readOnly then return false; end
	local person = self.realm.people[name];
	if not person then
		person = { ids = {}, n = 0 };
		self.realm.people[name] = person;
		self.peopleCount = self.peopleCount + 1;
		self:boundPeople(name);
	end
	if record == true or record == false then person.r = record; else person.r = nil; end
	return true;
end

-- The person's own limit in days, or nil to use the channel's. The person
-- is added when needed, so that a limit can be chosen before a message.
function Store:setPersonDays(name, days)
	if self.readOnly then return false; end
	local person = self.realm.people[name];
	if not person then
		person = { ids = {}, n = 0 };
		self.realm.people[name] = person;
		self.peopleCount = self.peopleCount + 1;
		self:boundPeople(name);
	end
	days = tonumber(days);
	if days and days >= 1 and days <= S.Config.RANGES.day[2] then person.days = days; else person.days = nil; end
	return true;
end

-- True when a message would be recorded for this person right now.
function Store:isRecorded(name, recordNewPeople)
	local person = self.realm.people[name];
	if person and person.r == false then return false; end
	if not person and not recordNewPeople then return false; end
	return true;
end

-- Whisper-specific preferences leave public-channel capture untouched.
function Store:setWhisperPreference(name, key, value)
	if self.readOnly or type(name) ~= "string" or name == "" or string.len(name) > 64 then return false; end
	if key ~= "tabs" and key ~= "record" and key ~= "days" then return false; end
	if key == "days" then
		value = tonumber(value);
		if value and (value < 1 or value > S.Config.RANGES.day[2]) then return false; end
		if value then value = math.floor(value); end
	elseif value ~= nil and type(value) ~= "boolean" then return false; end
	local person = self.realm.people[name];
	if not person then
		if value == nil then return true; end
		if self.peopleCount >= ST.MAX_PEOPLE then return false; end
		person = { ids = {}, n = 0 };
		self.realm.people[name] = person; self.peopleCount = self.peopleCount + 1;
	end
	person.w = person.w or {};
	person.w[key] = value;
	if not next(person.w) then person.w = nil; end
	return true;
end

function Store:stats()
	return { records = self.realm.count, people = self.peopleCount, readOnly = self.readOnly };
end

-- A test for stored messages, used by the window for searching:
--   query (text in the message or the sender), kind, guild, fromDay, toDay
function ST.Match(rec, filter)
	if not filter then return true; end
	if filter.kind and filter.kind ~= "ALL" and rec.k ~= filter.kind then return false; end
	if filter.guild and rec.g ~= filter.guild then return false; end
	if filter.fromDay and rec.d < filter.fromDay then return false; end
	if filter.toDay and rec.d > filter.toDay then return false; end
	if filter.person and rec.s ~= filter.person then return false; end
	local query = filter.query;
	if query and query ~= "" then
		if string.find(string.lower(rec.s), query, 1, true) then return true; end
		return string.find(string.lower(U.plain(rec.m)), query, 1, true) ~= nil;
	end
	return true;
end
