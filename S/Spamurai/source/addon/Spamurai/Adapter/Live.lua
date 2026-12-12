-- One live chat message: what it is, who said it, and whether it is filtered
-- or stored. The hook in Adapter/ChatHook.lua calls here before the game's
-- own handling runs, once for every chat frame.
local S = Spamurai;
local A = {};
S.Live = A;

A.MAX_ERRORS = 5;            -- after this many in one session everything passes through
A.dedupe = S.Dedupe.New(8);
A.whisperAnonymous = {};

-- The moment of the message. The game's GetTime() stands still while the
-- frames are told about one event, which is what tells the callbacks for one
-- message apart from a message that is really sent again.
function A.GetTick()
	if type(GetTime) == "function" then return GetTime(); end
	return S.Clock.time();
end

-- What makes a callback "the same live message": the event, the moment (or
-- the line id where the game provides one), sender, text and channel. The
-- channel is part of it, so that the same text sent to two channels at once
-- is two messages, not one shown twice.
function A.Key(event, lineId, tick, sender, message, channel)
	return event .. "\001" .. tostring(lineId or tick) .. "\001" .. tostring(sender) .. "\001"
		.. tostring(message) .. "\001" .. tostring(channel);
end

-- pfUI and Prat pass item links between their users as {CLINK:...}. Only the
-- copy shown in the Spamurai window is turned into a real link.
function A.DisplayText(text)
	if type(text) ~= "string" or not string.find(text, "{CLINK:", 1, true) then return text; end
	text = string.gsub(text, "{CLINK:(%x+):([%d%-]+:[%d%-]+:[%d%-]+:[%d%-]+:[%d%-]+:[%d%-]+:[%d%-]+:[%d%-]+):([^}]-)}", "|c%1|Hitem:%2|h[%3]|h|r");
	text = string.gsub(text, "{CLINK:(%x+):([%d%-]+:[%d%-]+:[%d%-]+:[%d%-]+):([^}]-)}", "|c%1|Hitem:%2|h[%3]|h|r");
	return text;
end

A.ChannelEnv = {
	getChannelName = function(index)
		if type(GetChannelName) ~= "function" then return nil; end
		local ok, id, name = pcall(GetChannelName, index);
		if ok then return id, name; end
		return nil;
	end;
};

-- The game's own Ignore list is left alone and obeyed: nothing is filtered
-- or stored for someone on it.
local function isIgnored(sender)
	if type(IsIgnored) ~= "function" then return false; end
	local ok, ignored = pcall(IsIgnored, sender);
	return ok and ignored == true;
end

-- Reads the arguments the game handed over with the event and runs the
-- message through filter and archive. Returns true when it is filtered.
function A.Handle(event, kind, source)
	if S.Status.sessionDisabled or not S.Recorder then return false; end
	if not kind then return false; end
	local message, sender = arg1, arg2;
	if type(message) ~= "string" or message == "" then return false; end
	if type(sender) ~= "string" or sender == "" then return false; end

	local lineId = nil;
	if type(arg11) == "number" and arg11 > 0 then lineId = arg11; end
	local tick = A.GetTick();
	source = source or this;
	local channel = tostring(arg4) .. "/" .. tostring(arg8);
	-- Legacy whispers have no message ID, and GetTime can advance slightly
	-- between chat-frame callbacks. A distinct callback source joins the
	-- current delivery; the same source again starts a genuinely new PM.
	-- The short lifetime prevents an old partial delivery matching later.
	if kind == "WHISPER" and not lineId then
		local anonymous = source == nil;
		source = source or A.whisperAnonymous;
		local signature = A.Key(event, "whisper", 0, sender, message, channel);
		local wave = A.whisperWave;
		if wave and wave.signature == signature and tick >= wave.tick and tick - wave.tick < 0.2
			and (not wave.sources[source] or (anonymous and tick == wave.tick)) then
			wave.sources[source] = true;
			return wave.decision;
		end
		local suppress = A.Evaluate(event, kind, message, sender);
		A.whisperWave = { signature = signature, tick = A.GetTick(), sources = { [source] = true }, decision = suppress };
		return suppress;
	end
	local key = A.Key(event, lineId, tick, sender, message, channel);
	local known, decision = A.dedupe:lookup(key);
	if known then return decision == true; end

	local suppress = A.Evaluate(event, kind, message, sender);
	A.dedupe:remember(key, suppress);
	return suppress;
end

function A.Evaluate(event, kind, message, sender)
	if isIgnored(sender) then return false; end

	local settings = S.DB.settings;
	local resolved, display = kind, nil;
	if kind == "CHANNEL" then
		resolved, display = S.Channels.Classify(event, { channelName = arg4, channelBase = arg9, channelIndex = arg8 }, settings.channels, A.ChannelEnv);
	else
		display = S.Config.KIND_LABELS[kind];
	end
	if not resolved then return false; end
	if kind == "CHANNEL" then
		-- kept for /spamurai test args: how this client hands a channel over
		-- (FrameXML 1.12: arg4 the name with its number, arg7 the zone's id,
		-- arg8 the number, arg9 the name without the number, arg11 the line)
		A.lastChannel = { name = arg4, zone = arg7, index = arg8, base = arg9, lineId = arg11, kind = resolved };
	end

	local outgoing = (event == "CHAT_MSG_WHISPER_INFORM");
	local guild = nil;
	if resolved == "GUILD" or resolved == "OFFICER" then guild = S.Social.GuildName(); end

	local msg = {
		kind = resolved, name = display, sender = sender, message = message,
		time = S.Clock.time(), isSelf = outgoing or sender == S.Init.PlayerName(),
		gm = (arg6 == "GM"), guild = guild, out = outgoing,
		whisperWire = resolved == "WHISPER",
	};
	local decision, recordId = S.Recorder:handle(msg);
	if not decision and resolved == "WHISPER" and S.WhisperTabs then
		local ok, err = pcall(S.WhisperTabs.Deliver, msg, recordId);
		if not ok then S.WhisperTabs.Error(err); end
	end
	return decision ~= nil;
end

-- Called when anything in the hook failed. The message was shown; this only
-- keeps count and, at most once per kind of problem, says so. When the
-- session is paused that is said once as well, never once per message.
function A.OnError(err)
	local status = S.Status;
	status.errors = status.errors + 1;
	status.errorText = tostring(err);
	local paused = false;
	if status.errors >= A.MAX_ERRORS and not status.sessionDisabled then
		status.sessionDisabled = true;
		paused = true;
	end
	status.printed = status.printed or {};
	local key = string.sub(tostring(err), 1, 60);
	if not status.printed[key] and S.Util.count(status.printed) < 3 then
		status.printed[key] = true;
		if S.Print then S.Print(S.L.ErrorShown); end
		pcall(S.UI.Notify, "error");
	end
	if paused then
		if S.Print then S.Print(S.L.ErrorPaused); end
		pcall(S.UI.Notify, "error");
	end
end
