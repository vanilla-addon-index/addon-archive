-- Which logical channel a chat message belongs to. The answer comes from the
-- message itself: the channel name and number the game hands over with the
-- event. Never from the name of a chat tab, and never from a fixed number.
local S = Spamurai;
local U = S.Util;
local CH = {};
S.Channels = CH;

-- Chat events and the logical channel each one carries. For CHAT_MSG_CHANNEL
-- the name decides between GENERAL, WORLD and OTHER.
CH.EVENT_KIND = {
	CHAT_MSG_WHISPER = "WHISPER",
	CHAT_MSG_WHISPER_INFORM = "WHISPER",
	CHAT_MSG_SAY = "SAY",
	CHAT_MSG_YELL = "YELL",
	CHAT_MSG_PARTY = "PARTY",
	CHAT_MSG_PARTY_LEADER = "PARTY",
	CHAT_MSG_RAID = "RAID",
	CHAT_MSG_RAID_LEADER = "RAID",
	CHAT_MSG_RAID_WARNING = "RAID",
	CHAT_MSG_BATTLEGROUND = "RAID",
	CHAT_MSG_BATTLEGROUND_LEADER = "RAID",
	CHAT_MSG_GUILD = "GUILD",
	CHAT_MSG_OFFICER = "OFFICER",
	CHAT_MSG_CHANNEL = "CHANNEL",
};

CH.KINDS = { "WHISPER", "GENERAL", "WORLD", "YELL", "SAY", "PARTY", "RAID", "GUILD", "OFFICER", "OTHER" };

-- "1. General - Stormwind City" becomes "General"; "World" stays "World".
-- The zone behind the dash changes with every zone, the base name does not.
function CH.BaseName(name)
	if type(name) ~= "string" then return nil; end
	name = U.trim(string.gsub(name, "^%d+%.%s*", ""));
	local cut = string.find(name, "%s+%-%s+") or string.find(name, "%-%a");
	if cut then name = string.sub(name, 1, cut - 1); end
	name = U.trim(name);
	if name == "" then return nil; end
	return name;
end

local function matchesName(base, names)
	if not base then return false; end
	return U.listContains(names, base, true);
end

-- Decides the logical channel of one message.
--   event   the chat event name
--   info    what the game hands over with a channel message (FrameXML 1.12):
--             channelName  arg4, "1. General - Stormwind City"
--             channelBase  arg9, the name without the number in front
--             channelIndex arg8, the channel's number
--   cfg     settings.channels (the configured names)
--   env     { getChannelName = function(index) ... end }  the last resort
-- Returns kind, display name. kind is nil for events that carry no player
-- message (system, combat, errors, add-on traffic): those are left alone.
function CH.Classify(event, info, cfg, env)
	local kind = CH.EVENT_KIND[event];
	if not kind then return nil, nil; end
	if kind ~= "CHANNEL" then return kind, nil; end

	info = info or {};
	cfg = cfg or {};
	local generalNames = cfg.generalNames or {};
	local worldNames = cfg.worldNames or {};
	local raw = info.channelName;
	if type(raw) ~= "string" then raw = nil; end
	local spoken = info.channelBase;
	if type(spoken) ~= "string" then spoken = nil; end

	-- the name with the number first; without it when that is missing
	local base = CH.BaseName(raw) or CH.BaseName(spoken);
	local result = nil;
	if matchesName(base, generalNames) then
		result = "GENERAL";
	elseif matchesName(base, worldNames) then
		result = "WORLD";
	end

	-- Only when the message came without any name is the game asked what
	-- the channel's number stands for. A name that is there and not mapped is
	-- not guessed at: it is another channel until the player maps it.
	if not base and env and type(env.getChannelName) == "function" and type(info.channelIndex) == "number" then
		local ok, _, other = pcall(env.getChannelName, info.channelIndex);
		if ok and type(other) == "string" then
			base = CH.BaseName(other);
			if matchesName(base, generalNames) then
				result = "GENERAL";
			elseif matchesName(base, worldNames) then
				result = "WORLD";
			end
		end
	end

	local display = raw or spoken;
	if type(display) ~= "string" or display == "" then display = nil; end
	if not display then
		display = base or "Channel";
	end
	return result or "OTHER", display;
end
