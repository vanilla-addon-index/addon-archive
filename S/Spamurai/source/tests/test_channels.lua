-- Channel mapping: which logical channel a message belongs to, taken from
-- the message itself and never from a tab title or a fixed channel number.
local S = T.load();
local CH = S.Channels;

print("test_channels: base names")

local names = {
	{ "General - Stormwind City", "General" },
	{ "General - Ironforge", "General" },
	{ "1. General - Orgrimmar", "General" },
	{ "12. General - Thunder Bluff", "General" },
	{ "General", "General" },
	{ "  General  ", "General" },
	{ "World", "World" },
	{ "4. World", "World" },
	{ "World-Chat", "World" },
	{ "Allgemein - Sturmwind", "Allgemein" },
	{ "Trade - Ironforge", "Trade" },
	{ "LookingForGroup - Ironforge", "LookingForGroup" },
	{ "my custom channel", "my custom channel" },
};
for i = 1, table.getn(names) do
	T.equals(CH.BaseName(names[i][1]), names[i][2], "base name of \"" .. names[i][1] .. "\"");
end
T.equals(CH.BaseName(nil), nil, "no channel name gives no base name");
T.equals(CH.BaseName("   "), nil, "a blank channel name gives no base name");
T.equals(CH.BaseName(42), nil, "a channel name that is not text gives no base name");

print("test_channels: classification")

local cfg = S.Config.Defaults().settings.channels;
-- what the game answers when asked what a channel number stands for
local names = { [1] = "General - Darnassus", [2] = "Trade - Ironforge", [6] = "World" };
local env = { getChannelName = function(index) return index, names[index]; end };
local function classify(event, channelName, channelIndex, settings, environment)
	return CH.Classify(event, { channelName = channelName, channelIndex = channelIndex, tabTitle = "World" }, settings or cfg, environment or env);
end

local kind, display = classify("CHAT_MSG_CHANNEL", "General - Stormwind City", 1);
T.equals(kind, "GENERAL", "\"General - Stormwind City\" is General");
T.equals(display, "General - Stormwind City", "the channel name as shown is kept");

-- the channel number changes when channels are joined or left, and from
-- zone to zone: the answer may not depend on it
for _, index in ipairs({ 1, 2, 3, 4, 7, 10 }) do
	local a = classify("CHAT_MSG_CHANNEL", "General - Ironforge", index);
	local b = classify("CHAT_MSG_CHANNEL", "General - Stormwind City", index);
	T.check(a == "GENERAL" and b == "GENERAL", "General is General at channel number " .. index .. " in either zone");
end

kind = classify("CHAT_MSG_CHANNEL", "4. World", 4);
T.equals(kind, "WORLD", "\"4. World\" is World");
kind = classify("CHAT_MSG_CHANNEL", "wOrLd", 4);
T.equals(kind, "WORLD", "World is found regardless of case");
kind = classify("CHAT_MSG_CHANNEL", "Trade - Ironforge", 2);
T.equals(kind, "OTHER", "Trade is another channel");
kind = classify("CHAT_MSG_CHANNEL", "my custom channel", 5);
T.equals(kind, "OTHER", "an unknown custom channel is another channel");

-- the tab a message is shown in has no say
local plain = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "Trade - Ironforge", channelIndex = 2 }, cfg, env);
local inWorldTab = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "Trade - Ironforge", channelIndex = 2, tabTitle = "World", frame = "ChatFrame3" }, cfg, env);
T.equals(inWorldTab, plain, "a tab named World does not make a Trade message a World message");
T.equals(inWorldTab, "OTHER", "a Trade message in a tab named World is still another channel");

-- custom and localized names are mapped, not guessed
local custom = { generalNames = { "general", "allgemein" }, worldNames = { "world", "mundo", "global chat" } };
kind = classify("CHAT_MSG_CHANNEL", "Allgemein - Sturmwind", 1, custom);
T.equals(kind, "GENERAL", "a localized General name that was configured is General");
kind = classify("CHAT_MSG_CHANNEL", "Mundo", 3, custom);
T.equals(kind, "WORLD", "a localized World name that was configured is World");
kind = classify("CHAT_MSG_CHANNEL", "Global Chat", 3, custom);
T.equals(kind, "WORLD", "a custom World name is World regardless of case");
kind = classify("CHAT_MSG_CHANNEL", "Allgemein - Sturmwind", 1, cfg);
T.equals(kind, "OTHER", "without the mapping a localized name is not guessed to be General");

-- when the name is missing the game is asked what the number stands for;
-- the number itself is still not the answer
local asked = 0;
local asking = { getChannelName = function(index) asked = asked + 1; return index, "World"; end };
kind = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "", channelIndex = 6 }, cfg, asking);
T.equals(kind, "WORLD", "an empty name is replaced by what the game says the channel is called");
T.equals(asked, 1, "the game was asked once");
asked = 0;
CH.Classify("CHAT_MSG_CHANNEL", { channelName = "General - Stormwind City", channelIndex = 1 }, cfg, asking);
T.equals(asked, 0, "the game is not asked when the name already says it");
kind = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "", channelIndex = 6 }, cfg, { getChannelName = function(index) return 6, ""; end });
T.equals(kind, "OTHER", "nothing to go by gives another channel");
kind = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "", channelIndex = 6 }, cfg, { getChannelName = function(index) error("not available"); end });
T.equals(kind, "OTHER", "a failing lookup does not break the decision");

-- the arguments as FrameXML 1.12.1 reads them: arg4 the name with its
-- number, arg9 the name without it, arg8 the number. The number is asked
-- about only when there is no name at all.
asked = 0;
kind = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "", channelBase = "General - Stormwind City", channelIndex = 1 }, cfg, asking);
T.equals(kind, "GENERAL", "the name without its number (arg9) is enough when arg4 is missing");
T.equals(asked, 0, "and nothing is asked");
kind, display = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "", channelBase = "World", channelIndex = 4 }, cfg, asking);
T.equals(kind, "WORLD", "arg9 alone is classified like arg4");
T.equals(display, "World", "and is what is shown as the channel");
kind = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "1. Trade - Ironforge", channelBase = "Trade - Ironforge", channelIndex = 2 }, cfg, asking);
T.equals(kind, "OTHER", "arg4 comes first where both are there");
asked = 0;
kind = CH.Classify("CHAT_MSG_CHANNEL", { channelName = "", channelBase = "4", channelIndex = 4 }, cfg, asking);
T.equals(kind, "OTHER", "a bare number where the name belongs is not a name to go by");
T.equals(asked, 0, "and it is not tried as a channel number either");

print("test_channels: other events")

local events = {
	{ "CHAT_MSG_WHISPER", "WHISPER" }, { "CHAT_MSG_WHISPER_INFORM", "WHISPER" },
	{ "CHAT_MSG_SAY", "SAY" }, { "CHAT_MSG_YELL", "YELL" },
	{ "CHAT_MSG_PARTY", "PARTY" }, { "CHAT_MSG_PARTY_LEADER", "PARTY" },
	{ "CHAT_MSG_RAID", "RAID" }, { "CHAT_MSG_RAID_LEADER", "RAID" }, { "CHAT_MSG_RAID_WARNING", "RAID" },
	{ "CHAT_MSG_GUILD", "GUILD" }, { "CHAT_MSG_OFFICER", "OFFICER" },
	{ "CHAT_MSG_SYSTEM", nil }, { "CHAT_MSG_COMBAT_FACTION_CHANGE", nil }, { "CHAT_MSG_CHANNEL_NOTICE", nil },
	{ "CHAT_MSG_CHANNEL_JOIN", nil }, { "CHAT_MSG_CHANNEL_LEAVE", nil }, { "CHAT_MSG_MONSTER_SAY", nil },
	{ "CHAT_MSG_SPELL_SELF_DAMAGE", nil }, { "CHAT_MSG_LOOT", nil }, { "CHAT_MSG_ADDON", nil },
	{ "UI_INFO_MESSAGE", nil }, { "PLAYER_ENTERING_WORLD", nil },
};
for i = 1, table.getn(events) do
	local a, b = CH.Classify(events[i][1], { channelName = "World" }, cfg, env);
	T.check(a == events[i][2] and b == nil, events[i][1] .. " is " .. (events[i][2] or "no player message") .. " and gets no channel name");
end
