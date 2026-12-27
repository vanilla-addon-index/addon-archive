-------------------------------------------------------------------------------
-- UBER ratings. Riders and drivers review each other after every ride, and
-- every player's score starts at 3.0.
--
-- Reviews travel on the ride channel and are only taken from the player who
-- wrote them (the game names the sender, and that cannot be faked). The writer
-- must have been on the ride with the player they review, and each ride gets
-- one review from each side. Each writer sends
-- their own recent reviews again after logging in, so players who were away
-- catch up over time.
-------------------------------------------------------------------------------
local U = UBER
local Ratings = {}
U.Ratings = Ratings

U.Try("Ratings.lua", function()

local Comm = U.Comm

local P = { a = 6, b = 180, c = .5, d = 8, e = .5, f = 3, g = 365, h = .75 }
local RESEND_MAX = 40
local RESEND_DAYS = 120

local function Book(target)
	local db = U.db.reviews
	if not db[target] then db[target] = {} end
	return db[target]
end

local cache = {}
-- a new review changes how much its writer's other reviews count too, so start over
local function Dirty()
	cache = {}
end
Ratings.Invalidate = Dirty

-- db.reviews[target][reviewer][rideId] = { s = stars, t = time, v = how sure we are of the ride, o = role, p = paid, x = trade }
--   v = 2: both arrival codes seen, 1: the ride was seen but not confirmed, 0: a ride this client never saw
--   p = 1 / 0: the driver's answer to "Was full payment made?" (reviews of riders only).
--   A "no" counts that review as 1 star, whatever stars were picked.
-- One review per ride. Several rides between the same two players all count,
-- but each older one counts half as much as the one after it, so two friends
-- trading rides can't pile up votes.
local PAIR_KEEP = 10

local function Count(name)
	local n = 0
	local b = U.db.reviews[name]
	if b then for k in pairs(b) do n = n + 1 end end
	return n
end

local function Weight(reviewer, rv, now)
	local w = P.c + (1 - P.c) * math.min(1, Count(reviewer) / P.d)
	if rv.v == 1 then w = w * P.h elseif rv.v ~= 2 then w = w * P.e end
	local age = (now - (rv.t or now)) / 86400
	if age > 0 then w = w * math.pow(.5, age / P.b) end
	return w
end

-- one reviewer's reviews of one player, newest first
local function Sorted(rides)
	local list = {}
	for id, rv in pairs(rides) do table.insert(list, rv) end
	table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
	return list
end

local function Counts(name, reviewer, rides, rv)
	if rv.p ~= 0 then return true end
	if rv.x == 1 then return false end
	local id
	for k, v in pairs(rides) do if v == rv then id = k end end
	local back = id and U.db.reviews[reviewer] and U.db.reviews[reviewer][name]
	back = back and back[id]
	return not (back and back.x == 1)
end

-- the score (1.0 to 5.0) and how many players have reviewed them
function Ratings.Get(name)
	if not name or not U.db then return P.f, 0 end
	local c = cache[name]
	if c then return c[1], c[2] end
	local b = U.db.reviews[name]
	local sumW, sumS, n = 0, 0, 0
	local now = time()
	if b then
		for reviewer, rides in pairs(b) do
			local list = Sorted(rides)
			local step = 1
			for i = 1, table.getn(list) do
				local rv = list[i]
				if (now - (rv.t or 0)) < P.g * 86400 and Counts(name, reviewer, rides, rv) then
					local w = Weight(reviewer, rv, now) * step
					sumW = sumW + w
					sumS = sumS + w * ((rv.p == 0) and 1 or rv.s)
				end
				step = step * .5
			end
			n = n + 1
		end
	end
	local score = P.f
	if sumW > 0 then
		local mean = sumS / sumW
		score = P.f + (mean - P.f) * (sumW / (sumW + P.a))
	end
	if score < 1 then score = 1 end
	if score > 5 then score = 5 end
	cache[name] = { score, n }
	return score, n
end

-- "4.2 (12)" or "3.0 new"
function Ratings.Text(name)
	local s, n = Ratings.Get(name)
	local txt = string.format("%.1f", s)
	if n == 0 then return txt .. " new" end
	return txt .. " (" .. n .. ")"
end

function Ratings.Color(name)
	local s = Ratings.Get(name)
	if s >= 4 then return .25, 1, .25 end
	if s >= 3.3 then return .6, 1, .4 end
	if s > 2.7 then return 1, 1, 1 end
	if s > 2 then return 1, .6, .2 end
	return 1, .25, .25
end

function Ratings.ColoredText(name)
	local r, g, b = Ratings.Color(name)
	return string.format("|cff%02x%02x%02x%s|r", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), Ratings.Text(name))
end

-------------------------------------------------------------------------------
-- Storing reviews (ours and others')
-------------------------------------------------------------------------------
-- does this ride (as this client saw it) have these two on it?
-- 2 confirmed, 1 seen, 0 unknown, false: a ride we know with other people on it
local function Verify(rideId, a, b)
	local rider, driver, confirmed = U.Rides.Parties(rideId)
	if not rider then return 0 end
	if (rider == a and driver == b) or (rider == b and driver == a) then return confirmed and 2 or 1 end
	return false
end

-- both codes for a ride came in after its reviews: count them fully now
function Ratings.Confirmed(rideId, rider, driver)
	local changed = false
	local pairsToCheck = { { rider, driver }, { driver, rider } }
	for i = 1, 2 do
		local target, reviewer = pairsToCheck[i][1], pairsToCheck[i][2]
		local b = U.db.reviews[target]
		local rv = b and b[reviewer] and b[reviewer][rideId]
		if rv and rv.v ~= 2 then rv.v = 2; changed = true end
	end
	if changed then Dirty(); U.Fire("RATINGS") end
end

local function Store(reviewer, target, rideId, score, ts, role, paid, trade)
	if reviewer == target or not rideId or rideId == "" then return false end
	score = tonumber(score)
	ts = tonumber(ts)
	if not score or score < 1 or score > 5 or score ~= math.floor(score) then return false end
	if not ts then return false end
	if ts > time() + 86400 then ts = time() end
	if role ~= "rider" and role ~= "driver" then return false end
	-- the ride must name the reviewer and the reviewed player
	local rideRider = U.Rides.RiderOf(rideId)
	if rideRider ~= reviewer and rideRider ~= target then return false end
	local ok = Verify(rideId, reviewer, target)
	if ok == false then return false end
	local b = Book(target)
	b[reviewer] = b[reviewer] or {}
	local rides = b[reviewer]
	local old = rides[rideId]
	if old and (old.t or 0) >= ts then return false end   -- one review per ride: the latest
	local p = nil
	if role == "rider" then
		if paid == "1" or paid == 1 then p = 1 elseif paid == "0" or paid == 0 then p = 0 end
	end
	rides[rideId] = { s = score, t = ts, v = ok, o = role, p = p, x = (trade == "1" or trade == 1) and 1 or nil }
	-- keep the last few rides per pair; older ones barely count anyway
	local list = Sorted(rides)
	for i = PAIR_KEEP + 1, table.getn(list) do
		for id, rv in pairs(rides) do
			if rv == list[i] then rides[id] = nil end
		end
	end
	Dirty()
	U.Fire("RATINGS")
	return true
end

-- I review someone. role: what they were on the ride ("rider" or "driver").
-- stars: 1 to 5. paid: true / false for a rider (the driver's answer), nil otherwise.
-- trade: true if this client's trade record covers the price.
function Ratings.Submit(rideId, target, stars, role, paid, trade)
	local ts = time()
	local pf, xf = "", trade and "1" or ""
	if paid == true then pf = "1" elseif paid == false then pf = "0" end
	if Store(U.Me(), target, rideId, stars, ts, role, pf, xf) then
		Comm.Send("R", { rideId, target, stars, ts, role, pf, xf })
	end
end

-- R  rideId target stars time role paid trade
Comm.Register("R", function(sender, f)
	Store(sender, f[2], f[1], f[3], f[4], f[5], f[6], f[7])
end)

-- after logging in, send my recent reviews again (slowly) for anyone who missed them
local resent = false
U.Listen("CHANNEL", function()
	if resent then return end
	resent = true
	U.After(30 + math.random() * 30, function()
		local me, now, mine = U.Me(), time(), {}
		for target, b in pairs(U.db.reviews) do
			for id, rv in pairs(b[me] or {}) do
				if now - (rv.t or 0) < RESEND_DAYS * 86400 then
					table.insert(mine, { target = target, id = id, rv = rv })
				end
			end
		end
		table.sort(mine, function(a, b) return a.rv.t > b.rv.t end)
		for i = 1, math.min(table.getn(mine), RESEND_MAX) do
			local m = mine[i]
			local pf = (m.rv.p == 1 and "1") or (m.rv.p == 0 and "0") or ""
			Comm.Send("R", { m.id, m.target, m.rv.s, m.rv.t, m.rv.o or "rider", pf, m.rv.x and "1" or "" }, true)
		end
	end)
end)

-- At login: reviews older than a year no longer count, so drop them.
-- Reviews saved by the first test version (one per player) are moved under
-- their ride, and the old issue tags are cleared out.
U.On("PLAYER_LOGIN", function()
	local cutoff = time() - P.g * 86400
	U.db.tags = nil
	for target, b in pairs(U.db.reviews) do
		local left = false
		for reviewer, rides in pairs(b) do
			if rides.s then
				rides = { [rides.r or ("old." .. (rides.t or 0))] = rides }
				b[reviewer] = rides
			end
			local any = false
			for id, rv in pairs(rides) do
				rv.r = nil
				rv.g = nil
				if (rv.t or 0) < cutoff then rides[id] = nil else any = true end
			end
			if any then left = true else b[reviewer] = nil end
		end
		if not left then U.db.reviews[target] = nil end
	end
	Dirty()
end)

-------------------------------------------------------------------------------
-- Ratings on player tooltips
-------------------------------------------------------------------------------
U.On("UPDATE_MOUSEOVER_UNIT", function()
	if not U.cdb or not U.cdb.tooltip then return end
	if not UnitIsPlayer("mouseover") then return end
	local name = UnitName("mouseover")
	local _, n = Ratings.Get(name)
	if n == 0 then return end
	-- wait a frame so the game has filled the tooltip first
	U.After(0, function()
		if not GameTooltip:IsShown() or UnitName("mouseover") ~= name then return end
		local first = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
		if not first or not string.find(first, name, 1, true) then return end
		for i = 2, GameTooltip:NumLines() do
			local fs = getglobal("GameTooltipTextLeft" .. i)
			local t = fs and fs:GetText()
			if t and string.find(t, "^UBER: ") then return end
		end
		GameTooltip:AddLine("UBER: " .. Ratings.ColoredText(name))
		GameTooltip:Show()
	end)
end)

end)
