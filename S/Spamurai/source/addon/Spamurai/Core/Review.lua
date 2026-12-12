-- The short log of filtered messages. It lives in memory only: the last so
-- many filtered messages of this game session, with the reason and enough
-- information to allow the sender or switch the rule off.
local S = Spamurai;
local RV = {};
S.ReviewLog = RV;

RV.LIMIT = 200;
RV.MESSAGE = 200;            -- characters of the message that are kept

function RV.New(limit)
	local self = { limit = limit or RV.LIMIT, entries = {} };

	-- newest entry last
	function self:add(entry)
		table.insert(self.entries, entry);
		while table.getn(self.entries) > self.limit do
			table.remove(self.entries, 1);
		end
	end

	function self:count()
		return table.getn(self.entries);
	end

	function self:get(index)
		return self.entries[index];
	end

	-- false when there is no entry at that place: (table.remove with no
	-- place would silently take the newest entry, which is not what is meant)
	function self:remove(index)
		if type(index) ~= "number" or index < 1 or index > table.getn(self.entries) then return false; end
		return table.remove(self.entries, index) ~= nil;
	end

	function self:clear()
		self.entries = {};
	end

	return self;
end
