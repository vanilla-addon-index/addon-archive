-- Whole messages from the chat event to the archive: both whisper
-- directions, the same message in several frames, the filter with the quick
-- bypass, and what happens when a rule fails.
local S = T.start();
local U = S.Util;
local A = S.Archive;

local AD = "<ThunderClan> is now recruiting all classes! Whisper an officer for an invite.";

-- one message as every chat frame gets it: at one instant, `count` times
local function toFrames(count, event, message, sender, channelName, channelIndex, lineId, flag)
	local results = {};
	T.advance(1);
	local kind = T.args(event, message, sender, channelName, channelIndex, lineId, flag);
	for i = 1, count do results[i] = Spamurai.Live.Handle(event, kind) == true; end
	return results;
end

print("test_pipeline: whispers")
toFrames(3, "CHAT_MSG_WHISPER", "hi there, want to trade?", "Alice");
toFrames(3, "CHAT_MSG_WHISPER_INFORM", "sure, coming", "Alice");
local alice = A:recordsOf("Alice");
T.equals(table.getn(alice), 2, "an incoming and an outgoing whisper are two records, once each, however many frames show them");
T.check(alice[1].o == nil, "the incoming whisper is not marked as outgoing");
T.equals(alice[2].o, 1, "the outgoing whisper is marked as outgoing and stored with its recipient");
T.equals(A:personCount(), 1, "both directions belong to one person");

print("test_pipeline: the same message in several frames, and a real repeat")
toFrames(3, "CHAT_MSG_CHANNEL", "hello everyone, nice weather today in Elwynn", "Bob", "General - Stormwind City", 1);
T.equals(table.getn(A:recordsOf("Bob")), 1, "a message shown in three frames is stored once");
T.equals(S.Recorder.stats.seen, 3, "the pipeline saw each of the three messages once, not once per frame");
T.equals(S.Recorder.stats.recorded, 3, "and stored each once");
T.advance(40);
toFrames(2, "CHAT_MSG_CHANNEL", "hello again, the weather has changed", "Bob", "General - Stormwind City", 2);
T.equals(table.getn(A:recordsOf("Bob")), 2, "a new message later is a new record, even in another channel number");
toFrames(2, "CHAT_MSG_CHANNEL", "same words", "Cara", "General - Stormwind City", 1, 501);
toFrames(2, "CHAT_MSG_CHANNEL", "same words", "Cara", "General - Stormwind City", 1, 502);
T.equals(table.getn(A:recordsOf("Cara")), 2, "two messages with different line ids are two messages, even in the same instant");

-- the same text in two channels at one instant is two messages
T.advance(1);
T.args("CHAT_MSG_CHANNEL", "same text, two channels", "Dual", "General - Stormwind City", 1);
Spamurai.Live.Handle("CHAT_MSG_CHANNEL", "CHANNEL");
T.args("CHAT_MSG_CHANNEL", "same text, two channels", "Dual", "World", 4);
Spamurai.Live.Handle("CHAT_MSG_CHANNEL", "CHANNEL");
T.equals(table.getn(A:recordsOf("Dual")), 2, "the same text in General and World at once is stored twice, once per channel");

local same = toFrames(2, "CHAT_MSG_CHANNEL", AD, "Recruiter", "General - Stormwind City", 1);
T.check(same[1] == true and same[2] == true, "every frame gets the same decision for the same message");

print("test_pipeline: filtering")
T.equals(table.getn(A:recordsOf("Recruiter")), 0, "a filtered message is not stored");
T.equals(S.Review:count(), 1, "a filtered message is in the review log once, not once per frame");
local entry = S.Review:get(1);
T.equals(entry.sender, "Recruiter", "the review log names the sender");
T.equals(entry.key, "guildRecruit", "the review log names the rule");
T.equals(entry.text, "Guild recruitment", "the review log names the reason in words");

T.check(T.say("CHAT_MSG_CHANNEL", AD, "Recruiter", "World", 4) == true, "the same advertisement in World is filtered");
T.check(T.say("CHAT_MSG_YELL", AD, "Shouter") == true, "the same advertisement yelled is filtered");
T.check(T.say("CHAT_MSG_GUILD", AD, "Mate") == false, "in guild chat it is shown, because guild filtering is off");
T.equals(A:recordsOf("Mate")[1].k, "GUILD", "and it is stored as a guild message");
T.check(T.say("CHAT_MSG_WHISPER", AD, "Recruiter") == false, "whispered it is shown, because whisper filtering is off");
T.equals(table.getn(A:recordsOf("Recruiter")), 1, "the whisper of the sender is stored");

T.friends["Pal"] = true;
T.check(T.say("CHAT_MSG_CHANNEL", AD, "Pal", "General - Stormwind City", 1) == false, "a friend's advertisement is shown");
T.guildmates["Mate"] = true;
T.check(T.say("CHAT_MSG_CHANNEL", AD, "Mate", "General - Stormwind City", 1) == false, "a guild member's advertisement is shown");
T.check(T.say("CHAT_MSG_CHANNEL", AD, "Apollyx", "General - Stormwind City", 1) == false, "the player's own advertisement is shown");
T.equals(table.getn(A:recordsOf("Apollyx")), 1, "the player's own channel message is stored under the player");
T.check(T.say("CHAT_MSG_CHANNEL", AD, "TheGM", "General - Stormwind City", 1, nil, "GM") == false, "a game master's message is never filtered");

-- the game's Ignore list is obeyed
IsIgnored = function(name) return name == "Blocked"; end;
T.check(T.say("CHAT_MSG_WHISPER", "you cannot see this", "Blocked") == false, "an ignored player's message is not filtered");
T.equals(table.getn(A:recordsOf("Blocked")), 0, "an ignored player's message is not stored either");
IsIgnored = nil;

print("test_pipeline: quick bypass")
S.Status.bypass = true;
T.check(T.say("CHAT_MSG_CHANNEL", AD, "Recruiter", "General - Stormwind City", 1) == false, "with the bypass on nothing is filtered");
T.equals(table.getn(A:recordsOf("Recruiter")), 2, "with the bypass on the message is even stored");
S.Status.bypass = false;
T.check(T.say("CHAT_MSG_CHANNEL", "Raid recruitment: recruiting healers for BWL progress", "Recruiter", "General - Stormwind City", 1) == true, "with the bypass off the filter works again");

print("test_pipeline: capture is separate from filtering")
S.DB.settings.capture.enabled = false;
T.check(T.say("CHAT_MSG_WHISPER", "not stored", "NewPerson") == false, "with recording off a whisper is still shown");
T.check(A:person("NewPerson") == nil, "with recording off no person is added");
T.check(T.say("CHAT_MSG_CHANNEL", AD, "AnotherOne", "General - Stormwind City", 1) == true, "with recording off the filter still filters");
S.DB.settings.capture.enabled = true;
S.DB.settings.capture.channels.WORLD = false;
T.check(T.say("CHAT_MSG_CHANNEL", "just chatting in world", "Worldy", "World", 4) == false, "a channel that is not recorded is still shown");
T.check(A:person("Worldy") == nil, "a channel that is not recorded stores nothing");
T.check(T.say("CHAT_MSG_CHANNEL", AD, "Worldy", "World", 4) == true, "a channel that is not recorded is still filtered");
S.DB.settings.capture.channels.WORLD = true;
S.DB.settings.capture.channels.OFFICER = false;
T.check(T.say("CHAT_MSG_OFFICER", "officer talk", "Officer") == false and A:person("Officer") == nil, "officer chat is not recorded unless asked for");
S.DB.settings.capture.channels.OFFICER = true;
T.say("CHAT_MSG_OFFICER", "officer talk", "Officer");
T.equals(A:recordsOf("Officer")[1].k, "OFFICER", "officer chat is recorded on request, as its own channel");

local seenBefore = S.Recorder.stats.seen;
T.say("CHAT_MSG_COMBAT_XP_GAIN", "You gain 60 experience.");
T.say("CHAT_MSG_SYSTEM", "Saved.");
T.say("UI_INFO_MESSAGE", "Saved.");
T.equals(S.Recorder.stats.seen, seenBefore, "events that are not player messages never reach the pipeline");

print("test_pipeline: the review log stays short")
local small = S.ReviewLog.New(3);
for i = 1, 5 do small:add({ sender = "Spammer" .. i }); end
T.equals(small:count(), 3, "the review log keeps only its last few entries");
T.equals(small:get(1).sender, "Spammer3", "and those are the newest");
T.equals(small:get(3).sender, "Spammer5", "the newest is last");
small:remove(2);
T.equals(small:get(2).sender, "Spammer5", "an entry can be removed");
small:clear();
T.equals(small:count(), 0, "the log can be emptied");
local big = S.ReviewLog.New();
for i = 1, 250 do big:add({ sender = "x" .. i }); end
T.equals(big:count(), S.ReviewLog.LIMIT, "by default the review log holds the last 200 filtered messages");

print("test_pipeline: the hook into the chat frames")
dofile(ROOT .. "Adapter/ChatHook.lua");
local passed = 0;
ChatFrame_OnEvent = function(event) passed = passed + 1; return "original"; end;
T.check(S.ChatHook.Install(), "the hook installs when the client has ChatFrame_OnEvent");
T.equals(S.Status.hookMode, "ChatFrame_OnEvent", "the hook reports which function it wrapped");
T.equals(ChatFrame_OnEvent("CHAT_MSG_COMBAT_XP_GAIN"), "original", "a combat event goes on to the game's own handling");
T.equals(passed, 1, "the game's own handling ran once");

-- each call is a new instant with new arguments
local function setArguments(message, sender)
	T.advance(1);
	arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10, arg11 = message, sender, nil, "General - Stormwind City", nil, nil, 0, 1, "General - Stormwind City", nil, nil;
end

setArguments(AD, "Recruiter");
T.check(ChatFrame_OnEvent("CHAT_MSG_CHANNEL") == nil, "a filtered message is not handed on");
T.equals(passed, 1, "the game's own handling did not run for the filtered message");
setArguments("just a normal message in general", "Normal");
ChatFrame_OnEvent("CHAT_MSG_CHANNEL");
T.equals(passed, 2, "a normal message goes on to the game's own handling");

-- an add-on that hooked the same function before stays in the chain
local order = {};
ChatFrame_OnEvent = function(event) order[1] = "earlier add-on"; return "pre"; end;
S.ChatHook.active = false;
S.ChatHook.Install();
setArguments("another normal message", "Normal");
T.equals(ChatFrame_OnEvent("CHAT_MSG_CHANNEL"), "pre", "through Spamurai the function an earlier add-on put there is called");
T.equals(order[1], "earlier add-on", "and it runs after Spamurai looked at the message");
setArguments(AD, "Recruiter");
order[1] = nil;
T.check(ChatFrame_OnEvent("CHAT_MSG_CHANNEL") == nil and order[1] == nil, "a filtered message is not handed to the earlier add-on either");
setArguments("another normal message", "Normal");
ChatFrame_OnEvent("CHAT_MSG_CHANNEL");

-- an add-on that hooks after Spamurai wraps it, and both keep working
local outer = ChatFrame_OnEvent;
local wrapped = function(event) order[2] = "later add-on"; return outer(event); end;
ChatFrame_OnEvent = wrapped;
T.equals(ChatFrame_OnEvent("CHAT_MSG_CHANNEL"), "pre", "a later add-on's hook, Spamurai and the game's handling all run");
T.check(order[1] == "earlier add-on" and order[2] == "later add-on", "in that order");

-- when a rule fails the message is shown
local category = S.Filter.Category;
S.Filter.Category = function() error("boom"); end;
local errorsBefore = S.Status.errors;
setArguments(AD, "Recruiter");
T.equals(ChatFrame_OnEvent("CHAT_MSG_CHANNEL"), "pre", "when a rule fails the message goes on to the chat as usual");
T.equals(S.Status.errors, errorsBefore + 1, "the failure is counted");
T.equals(U.count(S.Status.printed), 1, "the first failure of a kind is reported once");
ChatFrame_OnEvent("CHAT_MSG_CHANNEL");
T.equals(U.count(S.Status.printed), 1, "the same failure is not reported again");
for i = 1, 10 do ChatFrame_OnEvent("CHAT_MSG_CHANNEL"); end
T.check(S.Status.sessionDisabled == true, "after repeated failures everything passes through for this session");
T.equals(S.Status.errors, S.Live.MAX_ERRORS, "counting stops at the point where it pauses");
setArguments("just talking", "Normal");
ChatFrame_OnEvent("CHAT_MSG_CHANNEL");
T.equals(order[1], "earlier add-on", "and the chat keeps working");
S.Filter.Category = category;
S.Status.sessionDisabled = false;

-- a client whose chat function is not recognised
S.ChatHook.active = false;
ChatFrame_OnEvent = nil;
ChatFrame_MessageEventHandler = nil;
T.check(S.ChatHook.Install() == false, "without a known chat function nothing is hooked");
T.equals(S.Status.hookInstalled, false, "and that is reported");
ChatFrame_MessageEventHandler = function(event) return "message handler"; end;
T.check(S.ChatHook.Install(), "a client with ChatFrame_MessageEventHandler is served the same way");
T.equals(S.Status.hookMode, "ChatFrame_MessageEventHandler", "the hook reports it");
setArguments(AD, "Recruiter");
T.check(ChatFrame_MessageEventHandler("CHAT_MSG_CHANNEL") == nil, "filtering works through the other function too");

print("test_pipeline: what a channel message looks like to /spamurai test args")
S.Status.sessionDisabled = false;
toFrames(1, "CHAT_MSG_CHANNEL", "hello there", "Someone", "1. General - Stormwind City", 3, 501);
local last = S.Live.lastChannel;
T.check(last ~= nil, "the last channel message is kept");
T.equals(last and last.name, "1. General - Stormwind City", "with the name as it came (arg4)");
T.equals(last and last.base, "General - Stormwind City", "and the name without its number (arg9)");
T.equals(last and last.index, 3, "the channel's number is arg8, not arg9");
T.equals(last and last.zone, 0, "the zone's id is arg7");
T.equals(last and last.lineId, 501, "the line id is arg11");
T.equals(last and last.kind, "GENERAL", "and what Spamurai made of it");
toFrames(1, "CHAT_MSG_WHISPER", "a whisper is not a channel message", "Someone");
T.check(S.Live.lastChannel == last, "a whisper does not overwrite it");
