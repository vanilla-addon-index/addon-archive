-- Filter rules: what is an advertisement, what is ordinary conversation,
-- and in what order exemptions and rules are applied.
local S = T.load();
local F = S.Filter;
local U = S.Util;

print("test_filter: categories")

-- advertisements, and the category each one fits
local ads = {
	{ "<ThunderClan> is now recruiting all classes! Whisper an officer for an invite.", "guildRecruit" },
	{ "New guild LFM, need healers and tanks. PST for invite.", "guildRecruit" },
	{ "We are a friendly leveling guild looking for more members", "guildRecruit" },
	{ "Join our guild! Bank, tabard and raid team.", "guildRecruit" },
	{ "G U I L D  R E C R U I T I N G  all classes", "guildRecruit" },
	{ "Now recruiting! All classes welcome, whisper me.", "guildRecruit" },
	{ "Recruiting members for our raid team", "raidAd" },
	{ "LFM MC need 2 tanks and 3 healers, 19:00", "raidAd" },
	{ "WTS Onyxia mount run, 50g", "raidAd" },
	{ "Selling ZG runs, whisper me", "raidAd" },
	{ "Hosting MC/Ony this sunday, be there", "raidAd" },
	{ "Raid recruitment: LF healers for BWL progress", "raidAd" },
	{ "L F M  M O L T E N  C O R E  horde side", "raidAd" },
	{ "|cff1eff00|Hitem:19019|h[Thunderfury, Blessed Blade of the Windseeker]|h|r LFM", "lfg" },
};
for i = 1, table.getn(ads) do
	local matches = F.Category(ads[i][1]);
	T.check(matches[ads[i][2]] == true, "advertisement " .. i .. " fits " .. ads[i][2] .. ": " .. ads[i][1]);
end

-- ordinary conversation that mentions guild, raid or recruiting
local talk = {
	"anyone know a guild that's recruiting?",
	"I just joined a guild",
	"how do I leave my guild?",
	"what guild are you in?",
	"I got recruited by a guild yesterday",
	"is there any guild recruiting?",
	"looking for a guild that raids on fridays",
	"LF guild",
	"the raid is tonight, bring potions",
	"our raid got delayed",
	"guild raids are on wednesday",
	"can anyone tell me the time of the raid?",
	"raid tonight?",
	"lfm?",
	"anyone lfg?",
	"where is the quest giver for this?",
	"lol",
	"wts [Linen Cloth] 20s a stack",
	"WTS [Onyxia Scale Cloak] 5g",
	"Selling raid consumables: potions and flasks",
	"my guild bank tab is full",
	"how much does the guild tabard cost?",
	"selfmade bandages for everyone",
};
for i = 1, table.getn(talk) do
	local matches = F.Category(talk[i]);
	local found = nil;
	for key in pairs(matches) do found = key; end
	T.check(found == nil, "conversation " .. i .. " fits no category: " .. talk[i] .. (found and (" (was " .. found .. ")") or ""));
end

-- the original message is never changed: matching works on a copy
local original = "|cff1eff00|Hitem:19019|h[Thunderfury]|h|r LFM MC";
local before = original;
F.Category(original);
T.equals(original, before, "matching does not alter the original message");
T.equals(U.plain(original), "[Thunderfury] LFM MC", "plain copy keeps the visible link text");

print("test_filter: decisions")

local function settings()
	return U.deepcopy(S.Config.Defaults().settings.filter);
end

local function decide(message, cfg, extra)
	extra = extra or {};
	return F.Decide({
		kind = extra.kind or "GENERAL", sender = extra.sender or "Spammer", message = message,
		time = extra.time or 1000000, isSelf = extra.isSelf, gm = extra.gm, settings = cfg,
		isFriend = extra.isFriend, isGuildMember = extra.isGuildMember, repeatCheck = extra.repeatCheck,
	});
end

local ad = "<ThunderClan> is now recruiting all classes! Whisper an officer for an invite.";
local cfg = settings();
T.equals(decide(ad, cfg).key, "guildRecruit", "a guild advertisement is filtered by default");

cfg = settings();
cfg.enabled = false;
T.check(decide(ad, cfg) == nil, "the master switch off: nothing is filtered");

cfg = settings();
cfg.channels.GENERAL = false;
T.check(decide(ad, cfg) == nil, "the General channel switched off: nothing filtered there");
T.equals(decide(ad, cfg, { kind = "WORLD" }).key, "guildRecruit", "the World channel is independent of General");

cfg = settings();
T.check(decide(ad, cfg, { kind = "GUILD" }) == nil, "guild chat is not filtered by default");
T.check(decide(ad, cfg, { kind = "WHISPER" }) == nil, "whispers are not filtered by default");
T.check(decide(ad, cfg, { kind = "OFFICER" }) == nil, "officer chat is not filtered by default");
cfg.channels.GUILD = true;
T.equals(decide(ad, cfg, { kind = "GUILD" }).key, "guildRecruit", "guild chat is filtered once it is switched on");

cfg = settings();
T.check(decide(ad, cfg, { isSelf = true }) == nil, "the player's own messages are never filtered");
T.check(decide(ad, cfg, { gm = true }) == nil, "messages of a game master are never filtered");

-- allowed players come before every rule
cfg = settings();
cfg.allowed = { "Spammer" };
T.check(decide(ad, cfg) == nil, "an allowed player is not filtered");
cfg.allowed = { "SomeoneElse" };
T.equals(decide(ad, cfg).key, "guildRecruit", "another allowed player does not help the sender");

cfg = settings();
cfg.allowed = { "Spammer" };
cfg.allowFriends = true;
T.check(decide(ad, cfg, { isFriend = function() return true; end }) == nil, "allow list and friend exemption together");
cfg.allowed = {};
T.check(decide(ad, cfg, { isFriend = function() return true; end }) == nil, "a friend is not filtered when friends are exempt");
cfg.allowFriends = false;
T.equals(decide(ad, cfg, { isFriend = function() return true; end }).key, "guildRecruit", "the friend exemption can be switched off");
cfg = settings();
T.check(decide(ad, cfg, { isGuildMember = function() return true; end }) == nil, "a guild member is not filtered when the guild is exempt");
cfg.allowGuild = false;
T.equals(decide(ad, cfg, { isGuildMember = function() return true; end }).key, "guildRecruit", "the guild exemption can be switched off");

-- categories are chosen by the player
cfg = settings();
T.check(decide("LFG DM", cfg) == nil, "looking for a group is shown when that category is off (the default)");
cfg.categories.lfg = true;
T.equals(decide("LFG DM", cfg).key, "lfg", "looking for a group is filtered once that category is on");
cfg = settings();
cfg.categories.guildRecruit = false;
T.check(decide(ad, cfg) == nil, "a guild advertisement is shown when its category is off");
cfg.categories.raidAd = false;
T.check(decide("LFM MC need 2 tanks", cfg) == nil, "a raid advertisement is shown when its category is off");
cfg = settings();
local both = "Guild recruiting raid members for our BWL team";
T.equals(decide(both, cfg).key, "guildRecruit", "a message that fits two categories names the first one");
cfg.categories.guildRecruit = false;
T.equals(decide(both, cfg).key, "raidAd", "a message that fits two categories names the other one when the first is off");

-- custom phrases are plain text, never patterns
cfg = settings();
cfg.categories.guildRecruit = false;
cfg.categories.raidAd = false;
cfg.blockWords = { "thunderfury" };
T.equals(decide("WTS |cff1eff00|Hitem:19019|h[Thunderfury]|h|r cheap", cfg).key, "custom", "a custom phrase is found in the plain copy of the message");
cfg.blockWords = { "50%(g" };
T.check(decide("buy now 50%(g today", cfg) ~= nil, "a phrase with pattern characters is matched as plain text");
T.check(decide("buy 50xyg today", cfg) == nil, "a phrase with pattern characters is not taken as a pattern");
cfg.blockWords = { "%d+", "%s", "%a", ".", "-" };
T.check(decide("no magic 42 here", cfg) == nil, "a phrase that would be a pattern is not used as one");
T.check(decide("hello [world] (test) 123", cfg) == nil, "pattern metacharacters in a phrase do not break the chat");
cfg.blockWords = { "([" };
T.check(decide("hello [world] (test) 123", cfg) == nil, "an unusable pattern is just a phrase that nothing contains");

-- the same long message again from the same sender
cfg = settings();
local tracker = F.NewRepeat();
local check = function(sender, text, time, window) return tracker:check(sender, text, time, window); end;
local long = "selling stacks of linen cloth at five silver each, meet me at the stormwind bank";
T.check(decide(long, cfg, { time = 1000, repeatCheck = check }) == nil, "the first copy of a message is shown");
T.equals(decide(long, cfg, { time = 1010, repeatCheck = check }).key, "repeated", "the same long message again inside the window is filtered");
T.check(decide(long, cfg, { time = 1010, sender = "Other", repeatCheck = check }) == nil, "another sender saying the same is not a repeat of the first");
T.check(decide("lol", cfg, { time = 1000, repeatCheck = check }) == nil, "a short line is shown");
T.check(decide("lol", cfg, { time = 1005, repeatCheck = check }) == nil, "a short line said again is still shown");
cfg.categories.repeated = false;
T.check(decide(long, cfg, { time = 1015, repeatCheck = check }) == nil, "the repeat rule can be switched off");
cfg = settings();
cfg.repeatWindow = 5;
local tracker2 = F.NewRepeat();
local check2 = function(sender, text, time, window) return tracker2:check(sender, text, time, window); end;
decide(long, cfg, { time = 2000, repeatCheck = check2 });
T.equals(decide(long, cfg, { time = 2004, repeatCheck = check2 }).key, "repeated", "inside the configured window");
decide(long, cfg, { time = 2004, repeatCheck = check2 });
T.check(decide(long, cfg, { time = 2010, repeatCheck = check2 }) == nil, "outside the configured window the message is shown again");

-- the repeat tracker stays small
local small = F.NewRepeat(10);
for i = 1, 40 do small:check("Sender" .. i, "message " .. i, 1000, 30); end
T.check(small.count <= 10, "the repeat tracker holds at most its number of senders (" .. small.count .. ")");
local many = F.NewRepeat();
for i = 1, 50 do many:check("One", "different message number " .. i, 1000 + i, 30); end
T.check(table.getn(many.senders.One.list) <= many.perSender, "the repeat tracker keeps only the last few messages per sender");
many:check("One", "old", 5000, 30);
many:cleanup(5000 + 31, 30);
T.check(many.senders.Two == nil and many.senders.One == nil, "senders that have been silent for the window are forgotten");
