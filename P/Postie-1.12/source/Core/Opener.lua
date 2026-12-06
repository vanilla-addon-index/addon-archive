-- The queue that empties the inbox one step at a time.  Pure logic: the game
-- is reached only through the api table, so this file runs in the tests too.
--
-- api.Count()                 mails in the inbox
-- api.Mail(index)             mail record or nil
-- api.TakeMoney(index)        take the money of a mail
-- api.TakeItem(index)         take the attachment of a mail
-- api.Delete(index)           delete a mail
-- api.HasFreeBagSpace()       true when a bag slot is free
-- api.Now()                   seconds
-- api.IsMailOpen()            true while the mailbox is open
-- api.IsBagFullError(msg)     the error means the bags are full
-- api.IsMailServerError(msg)  the error comes from the mail server
--
-- hooks, all optional: OnStart(), OnProgress(text), OnFinish(result)
--
-- Rules the queue lives by:
--  * one step at a time, and the next step waits until the server confirmed
--    the previous one (MAIL_INBOX_UPDATE) and the delay has passed
--  * mails are found again by sender, subject and kind before every step, so
--    a list that shifted after a deletion can never make it open the wrong mail
--  * letters (text with nothing to take) are never touched
--  * anything unexpected stops the queue
local P = Postie;
local O = {};
P.Opener = O;
O.__index = O;   -- Lua 5.0 does not look in the metatable itself

local MAX_ACTIONS_PER_MAIL = 6;
local MAX_STEPS_PER_TICK = 200;
local MODES = { all = true, money = true, items = true, selected = true };
local REASONS = {
	letter = "letters left unread",
	cod = "Cash on Delivery mails skipped",
	auction = "auction mails skipped",
	nothing = "mails had nothing to take in this mode",
	unselected = "mails not selected",
	hidden = "mails not shown in this tab",
};
local REASON_ORDER = { "letter", "cod", "auction", "nothing", "unselected", "hidden" };

function O:New(api, hooks)
	local o = setmetatable({}, self);
	o.api = api;
	o.hooks = hooks or {};
	o.state = "idle";
	o.pending = nil;
	o.stats = nil;
	o.result = nil;
	o.targets = nil;
	o.cursor = 1;
	o.nextAt = 0;
	o.opts = nil;
	return o;
end

function O:Hook(name, a1, a2)
	local fn = self.hooks[name];
	if fn then fn(a1, a2); end
end

function O:IsRunning()
	return self.state == "running";
end

function O:WantsMoney()
	return self.stats.mode ~= "items";
end

function O:WantsItems()
	return self.stats.mode ~= "money";
end

function O:SkippedText(stats)
	local parts = {};
	for _, reason in ipairs(REASON_ORDER) do
		local n = stats.skipped[reason] or 0;
		if n > 0 then
			local text = REASONS[reason];
			if n == 1 then
				text = string.gsub(text, "^letters", "letter");
				text = string.gsub(text, "mails", "mail");
			end
			table.insert(parts, string.format("%d %s", n, text));
		end
	end
	return table.concat(parts, ", ");
end

-- mode: "all", "money", "items" or "selected"
-- opts: skipCOD, skipAuction, deleteEmpty, delay, timeout, selection, filter
--       (filter: "auction" or "letters", to open only what that tab shows)
function O:Start(mode, opts)
	if self.state == "running" then return nil, "Already opening mail."; end
	mode = mode or "all";
	if not MODES[mode] then return nil, "Unknown mode: " .. tostring(mode); end
	if self.api.IsMailOpen and not self.api.IsMailOpen() then return nil, "Open the mailbox first."; end
	opts = opts or {};
	self.opts = {
		skipCOD = opts.skipCOD ~= false,
		skipAuction = opts.skipAuction and true or false,
		deleteEmpty = opts.deleteEmpty and true or false,
		delay = tonumber(opts.delay) or 0.5,
		timeout = tonumber(opts.timeout) or 4,
	};
	if self.opts.delay < 0.1 then self.opts.delay = 0.1; end
	if self.opts.timeout < 1 then self.opts.timeout = 1; end

	local now = self.api.Now();
	local list, count = P.Scanner.Scan(self.api);
	local targets, skipped = {}, {};
	-- from the end of the inbox, so removing a mail never moves one still to do
	for i = table.getn(list), 1, -1 do
		local m = list[i];
		local reason;
		local hidden = (mode ~= "selected") and opts.filter and not P.Filter.Matches(opts.filter, m);
		if hidden then
			-- On the Auction or Letters tab, only the mails shown there count
			reason = "hidden";
		elseif mode == "selected" then
			if opts.selection and opts.selection[P.Scanner.Key(m)] then
				reason = P.Scanner.Reason(m, "all", self.opts);
			else
				reason = "unselected";
			end
		else
			reason = P.Scanner.Reason(m, mode, self.opts);
		end
		if reason then
			skipped[reason] = (skipped[reason] or 0) + 1;
		else
			table.insert(targets, { key = P.Scanner.Key(m), index = m.index, subject = m.subject, actions = 0, done = false });
		end
	end
	self.stats = {
		mode = mode, inbox = count, total = table.getn(targets),
		processed = 0, money = 0, items = 0, letters = 0, emptied = 0, deleted = 0,
		skipped = skipped, started = now,
	};
	self.result = nil;
	self.pending = nil;
	self.targets = targets;
	self.cursor = 1;
	if table.getn(targets) == 0 then
		self.state = "idle";
		self:Finish("done", nil, now);
		return true;
	end
	self.state = "running";
	self.nextAt = now + 0.3;
	self:Hook("OnStart");
	return true;
end

function O:Progress()
	local s = self.stats;
	if s.total == 1 then return "1 mail"; end
	return string.format("%d of %d", s.processed, s.total);
end

function O:NextTarget()
	local targets = self.targets;
	while self.cursor <= table.getn(targets) do
		local target = targets[self.cursor];
		if target.done then
			self.cursor = self.cursor + 1;
		else
			local m = P.Scanner.Find(self.api, target.key, target.index);
			if m then return target, m; end
			-- gone: the server removed it once it was emptied
			self:Complete(target, nil);
			self.cursor = self.cursor + 1;
		end
	end
	return nil;
end

function O:Complete(target, m)
	target.done = true;
	local s = self.stats;
	s.processed = s.processed + 1;
	if m then
		if m.textCreated then s.letters = s.letters + 1; else s.emptied = s.emptied + 1; end
	end
	self:Hook("OnProgress", self:Progress());
end

function O:ChooseAction(m)
	if m.money > 0 and self:WantsMoney() then return "TakeMoney"; end
	if m.hasItem and self:WantsItems() then
		if self.opts.skipCOD and m.cod > 0 then return nil; end
		if self.api.HasFreeBagSpace and not self.api.HasFreeBagSpace() then
			self:Finish("failed", "Your bags are full. Make room and press Open All again.");
			return "stop";
		end
		return "TakeItem";
	end
	if self.opts.deleteEmpty and not m.textCreated then return "Delete"; end
	return nil;
end

function O:Apply(p)
	local s = self.stats;
	local m = P.Scanner.Find(self.api, p.target.key, p.target.index);
	if p.action == "TakeMoney" then
		if not m or m.money == 0 then s.money = s.money + (p.money or 0); end
	elseif p.action == "TakeItem" then
		if not m or not m.hasItem then s.items = s.items + 1; end
	elseif p.action == "Delete" then
		if not m then s.deleted = s.deleted + 1; end
	end
end

-- Called every frame while running.
function O:Tick(now)
	if self.state ~= "running" then return; end
	local p = self.pending;
	if p then
		if p.confirmed then
			p.target.silent = 0;
			self:Apply(p);
			self.pending = nil;
			self.nextAt = now + self.opts.delay;
		elseif now >= p.deadline then
			-- The server never confirmed this step.  Try again a moment
			-- later, but give up when it stays silent.
			p.target.silent = (p.target.silent or 0) + 1;
			if p.target.silent >= 3 then
				self:Finish("failed", "The server did not answer the last step. Close and reopen the mailbox, then try again.", now);
				return;
			end
			self.pending = nil;
			self.nextAt = now + 1;
		else
			return;
		end
	end
	if now < self.nextAt then return; end

	local steps = 0;
	while steps < MAX_STEPS_PER_TICK do
		steps = steps + 1;
		local target, m = self:NextTarget();
		if not target then
			self:Finish("done", nil, now);
			return;
		end
		if target.actions >= MAX_ACTIONS_PER_MAIL then
			self:Finish("failed", "A mail did not change after several tries. Stopped.", now);
			return;
		end
		local action = self:ChooseAction(m);
		if action == "stop" then return; end
			if action then
				-- Mark an unread mail as read before taking/deleting it so the
				-- server clears HasNewMail() instead of leaving the minimap icon on.
				if not m.wasRead and not target.markedRead and self.api.MarkRead then
					pcall(self.api.MarkRead, m.index);
					target.markedRead = true;
				end
				-- Remember the step before calling the game, so a confirmation
				-- that arrives during the call is not lost.
				local pending = { target = target, action = action, attempts = 0, deadline = now + self.opts.timeout, money = m.money };
			self.pending = pending;
			local ok, err = pcall(self.api[action], m.index);
			if not ok then
				self:Finish("failed", "The game refused a step (" .. tostring(err) .. "). Stopped.", now);
				return;
			end
			target.actions = target.actions + 1;
			self:Hook("OnProgress", self:Progress());
			return;
		end
		-- nothing left to take from this mail
		self:Complete(target, m);
	end
	self:Finish("failed", "Too many steps without progress. Stopped.", now);
end

function O:Finish(status, message, now)
	now = now or self.api.Now();
	local s = self.stats;
	self.state = status;
	self.pending = nil;
	self.result = { status = status, message = message, stats = s, elapsed = now - (s.started or now) };
	self:Hook("OnFinish", self.result);
end

function O:OnInboxUpdate()
	if self.pending then self.pending.confirmed = true; end
end

function O:OnError(message)
	if self.state ~= "running" then return; end
	local text = tostring(message or "");
	if self.api.IsBagFullError and self.api.IsBagFullError(text) then
		self:Finish("failed", "Your bags are full. Make room and press Open All again.");
	elseif self.api.IsMailServerError and self.api.IsMailServerError(text) then
		self:Finish("failed", "The mail server reported an error. Wait a moment, reopen the mailbox and try again.");
	else
		self:Finish("failed", "The game said: " .. text);
	end
end

function O:OnMailClosed()
	if self.state == "running" then self:Finish("aborted", "The mailbox was closed."); end
end

function O:Stop()
	if self.state == "running" then self:Finish("aborted", "Stopped by you."); end
end
