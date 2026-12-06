-- Reading the inbox and deciding what a mail is.  Pure logic.
local P = Postie;
local S = {};
P.Scanner = S;

-- Subjects of auction house mail, as named in Blizzard's GlobalStrings.
local AUCTION_SUBJECTS = {
	"AUCTION_SOLD_MAIL_SUBJECT",
	"AUCTION_EXPIRED_MAIL_SUBJECT",
	"AUCTION_OUTBID_MAIL_SUBJECT",
	"AUCTION_REMOVED_MAIL_SUBJECT",
	"AUCTION_WON_MAIL_SUBJECT",
};

local function escape(text)
	return string.gsub(text, "([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1");
end

function S.Scan(api)
	local list = {};
	local count = api.Count() or 0;
	for index = 1, count do
		local m = api.Mail(index);
		if m then
			m.index = index;
			table.insert(list, m);
		end
	end
	return list, count;
end

-- A letter: text and nothing to take.  Postie never touches these.
function S.IsLetter(m)
	return m.textCreated and not m.hasItem and m.money <= 0;
end

-- Auction mail is recognised by its subject, so no extra query is needed.
function S.IsAuction(m)
	local subject = m.subject or "";
	local globals = getfenv(0);
	for _, name in ipairs(AUCTION_SUBJECTS) do
		local template = globals[name];
		if template then
			local prefix = string.gsub(template, "%%s", "");
			if string.find(subject, "^" .. escape(prefix)) then return true; end
		end
	end
	return string.find(string.lower(m.sender or ""), "auction house", 1, 1) ~= nil;
end

-- Identifies a mail across refreshes.  Money and items are left out because
-- they change while the mail is being emptied.
function S.Key(m)
	return (m.sender or "") .. "\1" .. (m.subject or "") .. "\1" .. (m.textCreated and "T" or "N");
end

-- nil when the mail may be handled in this mode, otherwise the reason not to.
function S.Reason(m, mode, opts)
	if S.IsLetter(m) then return "letter"; end
	local money = (mode == "all" or mode == "money");
	local items = (mode == "all" or mode == "items");
	if m.money > 0 and money then
		-- taking money is always safe
	elseif m.hasItem and items then
		if m.cod > 0 and opts.skipCOD then return "cod"; end
	else
		return "nothing";
	end
	if opts.skipAuction and S.IsAuction(m) then return "auction"; end
	return nil;
end

-- The mail with this key, looking at the remembered index first.
function S.Find(api, key, preferIndex)
	local count = api.Count() or 0;
	if preferIndex and preferIndex >= 1 and preferIndex <= count then
		local m = api.Mail(preferIndex);
		if m and S.Key(m) == key then return m; end
	end
	for index = 1, count do
		local m = api.Mail(index);
		if m and S.Key(m) == key then return m; end
	end
	return nil;
end
