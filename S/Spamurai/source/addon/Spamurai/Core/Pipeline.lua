-- One live message from filter to archive. Pure code: everything that
-- depends on the game comes in through env.
local S = Spamurai;
local U = S.Util;
local P = {};
S.Pipeline = P;

-- env:
--   settings()            the settings as they are now
--   store()               the archive of this realm
--   bypass()              true while the quick bypass is on
--   playerName()          name of the character playing
--   isFriend(name), isGuildMember(name)
--   review                the review log
--   repeatTracker         the repeat tracker from S.Filter.NewRepeat
function P.New(env)
	local self = { stats = { seen = 0, recorded = 0, suppressed = 0, skipped = 0 } };

	local function repeatCheck(sender, text, time, window)
		return env.repeatTracker:check(sender, text, time, window);
	end

	-- msg: kind, name, sender, message, time, isSelf, gm, guild, out
	-- Returns the reason table when the message was filtered, else nil.
	function self:handle(msg)
		local recordId = nil;
		self.stats.seen = self.stats.seen + 1;
		local settings = env.settings();

		-- 1. the filter, only for the channels it is switched on for
		local decision = nil;
		local filter = settings.filter;
		if filter.enabled and not env.bypass() and filter.channels[msg.kind] == true then
			decision = S.Filter.Decide({
				kind = msg.kind, sender = msg.sender, message = msg.message, time = msg.time,
				isSelf = msg.isSelf, gm = msg.gm, settings = filter,
				isFriend = env.isFriend, isGuildMember = env.isGuildMember,
				repeatCheck = repeatCheck,
			});
		end
		if decision then
			self.stats.suppressed = self.stats.suppressed + 1;
			env.review:add({
				t = msg.time, sender = msg.sender, kind = msg.kind, name = msg.name,
				key = decision.key, text = decision.text, message = U.truncate(msg.message, S.ReviewLog.MESSAGE),
			});
			return decision;
		end

		-- 2. the archive; channel for channel, never for what was filtered
		local capture = settings.capture;
		if capture.enabled and capture.channels[msg.kind] == true then
			local id = env.store():record({
				kind = msg.kind, name = msg.name, sender = msg.sender, message = msg.message,
				time = msg.time, day = U.dayOf(msg.time), char = env.playerName(), guild = msg.guild, out = msg.out,
				whisperWire = msg.whisperWire,
				recordNewPeople = capture.recordNewPeople,
				caps = settings.retention, days = settings.retention.days,
			});
			if id then
				recordId = id;
				self.stats.recorded = self.stats.recorded + 1;
			else
				self.stats.skipped = self.stats.skipped + 1;
			end
		else
			self.stats.skipped = self.stats.skipped + 1;
		end
		return nil, recordId;
	end

	return self;
end
