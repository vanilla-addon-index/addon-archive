-- Tells the callbacks of one live message apart from a message that was
-- really sent again. The game asks every chat frame about the same message,
-- one frame after the other, so several callbacks belong to one message.
local S = Spamurai;
local D = {};
S.Dedupe = D;

-- A small ring of the last few keys with the decision taken for each.
function D.New(size)
	local d = { size = size or 8, keys = {}, values = {}, used = 0, cursor = 0 };

	-- seen before: true and the value remembered for it
	function d:lookup(key)
		for i = 1, self.used do
			if self.keys[i] == key then return true, self.values[i]; end
		end
		return false, nil;
	end

	function d:remember(key, value)
		self.cursor = S.Util.mod(self.cursor, self.size) + 1;
		local slot = self.cursor;
		self.keys[slot] = key;
		self.values[slot] = value;
		if slot > self.used then self.used = slot; end
	end

	function d:reset()
		self.keys = {}; self.values = {}; self.used = 0; self.cursor = 0;
	end

	return d;
end
