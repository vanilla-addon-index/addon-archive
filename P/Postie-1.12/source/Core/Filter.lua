-- Choosing which mails the inbox list shows.  Pure logic.
--
-- The Auction and Letters tabs show the game's own inbox list with only one
-- kind of mail in it.  The tab numbers match the tab buttons in UI/Tabs.lua.
local P = Postie;
local FL = {};
P.Filter = FL;

FL.TABS = {
	{ id = "auction", label = "Auction", tab = 3 },
	{ id = "letters", label = "Letters", tab = 4 },
};

function FL.IsValid(name)
	for _, t in ipairs(FL.TABS) do
		if t.id == name then return true; end
	end
	return false;
end

function FL.TabToName(tab)
	for _, t in ipairs(FL.TABS) do
		if t.tab == tab then return t.id; end
	end
	return nil;
end

-- true when the mail belongs in this list.  nil means every mail.
function FL.Matches(name, m)
	if name == "auction" then return P.Scanner.IsAuction(m); end
	if name == "letters" then return m.textCreated and true or false; end
	return true;
end

-- Inbox positions of the mails that pass, in inbox order.
function FL.List(api, name)
	local out = {};
	local list = P.Scanner.Scan(api);
	for _, m in ipairs(list) do
		if FL.Matches(name, m) then table.insert(out, m.index); end
	end
	return out;
end

-- The page to show for a list, never beyond its last page.
function FL.Page(list, page, perPage)
	local count = table.getn(list);
	local last = 1;
	if count > 0 then last = math.ceil(count / perPage); end
	if not page or page < 1 then page = 1; end
	if page > last then page = last; end
	return page, last;
end
