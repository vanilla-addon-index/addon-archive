-- Decides whether one message is an advertisement. Pure code: no game API.
--
-- Every rule needs two signals at once, so that a message that merely
-- mentions a word such as guild or raid is left alone. Matching is done on a
-- separate copy of the message; the stored message is never changed.
local S = Spamurai;
local U = S.Util;
local F = {};
S.Filter = F;

-- Short lines are ordinary chatter even when someone says them twice.
F.REPEAT_MIN_LENGTH = 24;

F.LABELS = {
	guildRecruit = "Guild recruitment",
	raidAd = "Raid advertisement",
	lfg = "LFG/LFM",
	repeated = "Repeated message",
	custom = "Custom phrase",
};

local function strip(msg)
	local t = string.gsub(msg, "|c%x%x%x%x%x%x%x%x", "");
	t = string.gsub(t, "|H.-|h", "");
	t = string.gsub(t, "|h", "");
	t = string.gsub(t, "|r", "");
	t = string.gsub(t, "|%x", "");
	return t;
end

-- Lower case, single spaces, and only letters, digits and apostrophes left.
function F.Tokens(msg)
	if type(msg) ~= "string" then return ""; end
	return U.trim(string.gsub(string.lower(strip(msg)), "[^%a%d']+", " "));
end

-- Letters and digits only. "g u i l d" and "g.u.i.l.d" both become "guild".
function F.Skeleton(msg)
	if type(msg) ~= "string" then return ""; end
	return string.gsub(string.lower(strip(msg)), "[^%a%d]", "");
end

-- Lower case with single spaces and without colour codes. Used for custom
-- phrases and for recognising a repeated message.
function F.Normalize(msg)
	if type(msg) ~= "string" then return ""; end
	return U.trim(string.gsub(string.lower(strip(msg)), "%s+", " "));
end

local function plainHas(text, part)
	return string.find(text, part, 1, true) ~= nil;
end

local function anyPhrase(text, phrases)
	for i = 1, table.getn(phrases) do
		if plainHas(text, phrases[i]) then return true; end
	end
	return false;
end

-- any word that begins with the prefix ("raids", "raiding", "raiders")
local function wordBeginsWith(tokens, prefix)
	local length = string.len(prefix);
	for word in string.gfind(tokens, "%S+") do
		if string.sub(word, 1, length) == prefix then return true; end
	end
	return false;
end

local function wordIs(tokens, words)
	for word in string.gfind(tokens, "%S+") do
		if U.listContains(words, word) then return true; end
	end
	return false;
end

-- A short keyword such as "lfg": as its own word, or spelled out as "l f g".
-- Hidden inside a longer word ("selfmade") it means nothing.
local function keyword(tokens, skeleton, word)
	if wordIs(tokens, { word }) then return true; end
	if not plainHas(skeleton, word) then return false; end
	for token in string.gfind(tokens, "%S+") do
		if string.len(token) > string.len(word) and plainHas(token, word) then return false; end
	end
	return true;
end

local MEMBER_SEEKING = {
	"lookingformore", "lookingformembers", "lookingformember", "lookingforplayers", "lookingforpeople",
	"lfmembers", "lfmember", "needmembers", "needmore", "seekingmembers", "lfraiders", "lookingforraiders",
	"lfplayers", "lookingforactive", "lookingforfriendly", "lookingfornewmembers", "lfguildies",
};
local JOIN_PHRASES = { "joinus", "joinmyguild", "joinourguild", "jointheguild", "joinmynewguild", "joinournewguild", "invitesareopen", "invitesopen" };
local SEEKER_PHRASES = {
	"lookingforaguild", "lookingforguild", "lookingfornewguild", "lfaguild", "needaguild", "needguild",
	"wantaguild", "guildtojoin", "aguildtojoin", "recommendaguild", "recommendguild", "recommendanyguild",
	"knowaguild", "knowanyguild", "knowofaguild", "anyguild", "whichguild", "whatguild", "guildshouldi",
	"guildcani", "howdoijoin", "howtojoin", "leaveguild", "leavinguild", "createguild", "startaguild",
	"makeaguild", "guildareyouin", "guildyouin",
};
local SEEKING_VERBS = { "know", "knows", "recommend", "recommends", "recommendation", "recommendations", "suggest", "suggests", "suggestion", "suggestions" };
local ASKING_WORDS = { "anyone", "anybody", "any1", "ne1", "someone", "somebody" };
local RAID_CONTENT = { "mc", "ony", "onyxia", "bwl", "zg", "aq20", "aq40", "aq", "naxx", "naxxramas", "onyxiaslair" };
local RAID_CONTENT_SKELETON = { "moltencore", "blackwing", "zulgurub", "ahnqiraj", "naxxramas", "onyxia" };
local RUN_WORDS = { "run", "runs", "carry", "carrying", "mount", "mounts", "loot", "fresh", "clear", "boost", "spot", "spots" };
local LFG_PHRASES = { "lookingforgroup", "lookingforagroup", "needagroup", "needgroup", "lfgroup", "lookingforparty", "needparty", "lookingforaparty", "needadps", "needmore" };

-- What the message says. Each field is one signal, not yet a decision.
function F.Analyze(msg)
	if type(msg) ~= "string" then return nil; end
	local tokens = F.Tokens(msg);
	local skeleton = F.Skeleton(msg);
	local a = {};

	a.guild = wordBeginsWith(tokens, "guild") or plainHas(skeleton, "guild");
	a.raid = wordBeginsWith(tokens, "raid");
	a.lfm = keyword(tokens, skeleton, "lfm");
	a.lfg = keyword(tokens, skeleton, "lfg");

	-- "recruiting", "recruitment", "recruits": not "I got recruited"
	a.recruit = false;
	for word in string.gfind(tokens, "%S+") do
		if word ~= "recruited" and string.sub(word, 1, 7) == "recruit" then a.recruit = true; end
	end
	if not a.recruit and plainHas(skeleton, "recruit") and not plainHas(skeleton, "recruited") then a.recruit = true; end

	a.members = anyPhrase(skeleton, MEMBER_SEEKING) or anyPhrase(skeleton, JOIN_PHRASES);
	a.raidContent = wordIs(tokens, RAID_CONTENT) or anyPhrase(skeleton, RAID_CONTENT_SKELETON);
	a.sell = wordBeginsWith(tokens, "wts") or wordBeginsWith(tokens, "sell") or wordIs(tokens, { "sale" });
	a.host = wordBeginsWith(tokens, "host") or wordBeginsWith(tokens, "forming") or wordBeginsWith(tokens, "organiz");
	a.run = wordIs(tokens, RUN_WORDS);
	a.callToAction = wordBeginsWith(tokens, "whisper") or wordBeginsWith(tokens, "wisper")
		or wordBeginsWith(tokens, "invit") or wordBeginsWith(tokens, "appl") or wordBeginsWith(tokens, "contact")
		or wordIs(tokens, { "pst", "pm", "tell" });

	-- a question that asks something is conversation; an ad asks and then
	-- tells you what to do ("Want to join? Whisper me")
	local lower = string.lower(strip(msg));
	a.question = string.find(lower, "%?%s*[%]\"']*$") ~= nil;
	-- someone looking for a guild, or asking around: not an advertisement
	a.seeker = anyPhrase(skeleton, SEEKER_PHRASES)
		or (string.sub(skeleton, -7) == "lfguild")
		or (wordIs(tokens, SEEKING_VERBS) and (a.guild or a.raid or a.recruit))
		or (a.question and wordIs(tokens, ASKING_WORDS));
	a.ordinary = (a.question and not a.callToAction) or a.seeker;
	return a;
end

-- The categories a message fits, as a table { guildRecruit = true, ... }.
-- What is then actually filtered depends on the categories the user switched on.
function F.Category(msg)
	local a = F.Analyze(msg);
	local out = {};
	if not a or a.ordinary then return out; end

	-- a guild that says LFM is looking for members, not for a group
	if (a.guild and (a.recruit or a.members or (a.lfm and not a.raid)))
		or (a.recruit and not a.guild and not a.raid) then
		out.guildRecruit = true;
	end
	if (a.raid and (a.lfm or a.recruit or a.members or a.host or (a.sell and (a.raidContent or a.run))))
		or ((a.lfm or a.lfg) and a.raidContent)
		or (a.host and a.raidContent)
		or (a.sell and a.raidContent and a.run) then
		out.raidAd = true;
	end
	if a.lfm or a.lfg or anyPhrase(F.Skeleton(msg), LFG_PHRASES) then
		out.lfg = true;
	end
	return out;
end

-- Remembers what each sender said, to catch the same long message again
-- within a short window. Bounded: so many senders, so many messages each.
function F.NewRepeat(maxSenders)
	local tracker = { senders = {}, count = 0, max = maxSenders or 300, perSender = 6 };

	function tracker:cleanup(now, window)
		for sender, bucket in pairs(self.senders) do
			if (now - bucket.newest) > window then
				self.senders[sender] = nil;
				self.count = self.count - 1;
			end
		end
	end

	function tracker:reset()
		self.senders = {};
		self.count = 0;
	end

	-- true when this sender said this text before, inside the window
	function tracker:check(sender, text, now, window)
		window = window or 30;
		local bucket = self.senders[sender];
		if not bucket then
			if self.count >= self.max then self:cleanup(now, window); end
			if self.count >= self.max then return false; end
			bucket = { seen = {}, list = {}, newest = now };
			self.senders[sender] = bucket;
			self.count = self.count + 1;
		end
		bucket.newest = now;
		local before = bucket.seen[text];
		if not before then
			table.insert(bucket.list, text);
			bucket.seen[text] = now;
			if table.getn(bucket.list) > self.perSender then
				local old = table.remove(bucket.list, 1);
				bucket.seen[old] = nil;
			end
			return false;
		end
		bucket.seen[text] = now;
		return (now - before) <= window;
	end

	return tracker;
end

-- The whole filter for one message.
--   input: kind, sender, message, time, isSelf, gm, settings (settings.filter),
--          isFriend(name), isGuildMember(name), repeatCheck(sender, text, time, window)
-- Returns nil (show it) or { key, text } with the reason it was filtered.
function F.Decide(input)
	local cfg = input.settings or {};
	local channels = cfg.channels or {};
	local categories = cfg.categories or {};

	-- 1. filtering is simply off for this message
	if cfg.enabled == false then return nil; end
	if channels[input.kind] ~= true then return nil; end
	if input.isSelf or input.gm then return nil; end
	local sender = input.sender;
	local message = input.message;
	if type(sender) ~= "string" or sender == "" or type(message) ~= "string" or message == "" then return nil; end

	-- 2. allowed players and exemptions come before every rule
	if U.listContains(cfg.allowed, sender) then return nil; end
	if cfg.allowFriends and type(input.isFriend) == "function" and input.isFriend(sender) then return nil; end
	if cfg.allowGuild and type(input.isGuildMember) == "function" and input.isGuildMember(sender) then return nil; end

	-- 3. the categories, most specific first; only switched-on ones filter
	local matches = F.Category(message);
	for i = 1, table.getn(S.Config.CATEGORIES) do
		local key = S.Config.CATEGORIES[i];
		if key ~= "repeated" and matches[key] and categories[key] then
			return { key = key, text = F.LABELS[key] };
		end
	end

	-- 4. custom phrases: plain text only, never a pattern
	local normalized = F.Normalize(message);
	local phrases = cfg.blockWords or {};
	for i = 1, table.getn(phrases) do
		local phrase = phrases[i];
		if phrase ~= "" and string.find(normalized, phrase, 1, true) then
			return { key = "custom", text = F.LABELS.custom .. ": " .. phrase };
		end
	end

	-- 5. the same long message again from the same sender inside the window
	if categories.repeated and type(input.repeatCheck) == "function" then
		if string.len(normalized) >= F.REPEAT_MIN_LENGTH
			and input.repeatCheck(sender, normalized, input.time, cfg.repeatWindow or 30) then
			return { key = "repeated", text = F.LABELS.repeated };
		end
	end
	return nil;
end
