-- Where Spamurai meets the chat frames.
--
-- In this client every chat frame answers an event through the global
-- ChatFrame_OnEvent, once per frame per message. Spamurai wraps that
-- function: it looks at each message first, and when the message is
-- filtered it does not hand it on. Everything else goes on exactly as
-- before, through whatever other add-ons such as Prat have put in front
-- of it or behind it.
--
-- pfUI is not in this chain: it wraps AddMessage of each chat frame and
-- replays its saved history through AddMessage. Spamurai never looks
-- there, so replayed lines and rendered lines cannot become new messages.
local S = Spamurai;
local H = {};
S.ChatHook = H;

-- In order of preference. A client that uses the later
-- ChatFrame_MessageEventHandler is served the same way.
H.TARGETS = { "ChatFrame_OnEvent", "ChatFrame_MessageEventHandler" };

function H.Handle(event)
	-- anything that is not a player message goes straight on
	if S.Channels.EVENT_KIND[event] == nil then return false; end
	return S.Live.Handle(event, S.Channels.EVENT_KIND[event]) == true;
end

function H.Install()
	if H.active then return true; end
	local env = _G or getfenv(0);
	for i = 1, table.getn(H.TARGETS) do
		local name = H.TARGETS[i];
		local original = env[name];
		if type(original) == "function" then
			local wrapper = function(event)
				local ok, suppress = pcall(H.Handle, event);
				if not ok then
					pcall(S.Live.OnError, suppress);
					return original(event);
				end
				if suppress == true then return nil; end
				return original(event);
			end
			H.original, H.wrapper, H.name = original, wrapper, name;
			env[name] = wrapper;
			H.active = true;
			S.Status.hookInstalled = true;
			S.Status.hookMode = name;
			return true;
		end
	end
	S.Status.hookInstalled = false;
	S.Status.hookMode = nil;
	return false;
end
