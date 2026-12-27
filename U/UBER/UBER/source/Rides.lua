-------------------------------------------------------------------------------
-- UBER rides. A rider lists a ride (a portal or a summon, where to, the price);
-- mages and warlocks see it on the board and claim it. The rider's own addon
-- settles who gets it (the first claim it hears), so two drivers never both
-- think they have the same fare. When the ride is over either side ends it,
-- and both are asked to review the other.
--
-- Messages (the sender is always known):
--   L  id kind from to price note status driver posted   the rider lists or refreshes a ride
--   C  id class                                          a driver claims it
--   U  id                                                the driver lets it go
--   X  id                                                the rider cancels an open ride
--   F  id                                                the rider or the driver ends the ride
--   A  id riderCode                                      the rider's addon saw them arrive (sent by itself)
--   K  id riderCode driverCode                           the driver's addon answers an arrival (by itself)
--   H  version                                           hello: riders answer by listing again
--
-- Arrival receipts, never shown to either player: when the rider reaches the
-- destination, their addon quietly sends its code. The driver's addon then
-- brings up the driver's review and quietly answers with its own code, for that
-- rider's code only. When the answer reaches the rider, the rider's review comes
-- up. A ride with both codes is "confirmed" and reviews of it count fully; a
-- ride ended any other way can still be reviewed, but counts less.
-------------------------------------------------------------------------------
local U = UBER
local Rides = {}
U.Rides = Rides

U.Try("Rides.lua", function()

local Comm = U.Comm
local OPEN_TTL = 30 * 60        -- an open ride nobody has heard about for this long is gone
local CLAIMED_TTL = 45 * 60
local REFRESH = 4 * 60          -- a rider lists their ride again this often
local KEEP_DONE = 30 * 86400    -- finished rides are kept this long, to check reviews against
local CLAIM_WAIT = 45           -- seconds a driver waits to hear back on a claim

Rides.claiming = {}             -- id -> GetTime() we sent a claim

local function DB() return U.db.rides end

local function NewCode()
	return string.format("%06x", math.random(0, 16777215))
end

local function RiderOf(id)
	local _, _, name = string.find(id or "", "^(.-)%.%d+$")
	return name
end
Rides.RiderOf = RiderOf

function Rides.Get(id)
	return id and DB()[id]
end

-- still on the board (not ended, not gone quiet)
function Rides.Live(r)
	if not r then return false end
	local age = time() - (r.seen or 0)
	if r.status == "open" then return age < OPEN_TTL end
	if r.status == "claimed" then return age < CLAIMED_TTL end
	return false
end

-- my own ride as a rider, if one is live
function Rides.MyRide()
	local me = U.Me()
	for id, r in pairs(DB()) do
		if r.rider == me and Rides.Live(r) then return r end
	end
	return nil
end

-- rides I am driving right now
function Rides.MyDrives()
	local me, out = U.Me(), {}
	for id, r in pairs(DB()) do
		if r.driver == me and r.status == "claimed" and Rides.Live(r) then table.insert(out, r) end
	end
	return out
end

-- the other person on a ride, from my side
function Rides.Partner(r)
	if not r then return nil end
	local me = U.Me()
	if r.rider == me then return r.driver, "driver" end
	if r.driver == me then return r.rider, "rider" end
	return nil
end

-- the board: live rides, mine first, then open ones newest first, then taken ones
function Rides.List(filter)
	local me, out = U.Me(), {}
	for id, r in pairs(DB()) do
		if Rides.Live(r) and (filter == nil or filter == "all" or filter == r.kind) then
			table.insert(out, r)
		end
	end
	local function rank(r)
		if r.rider == me or r.driver == me then return 0 end
		if r.status == "open" then return 1 end
		return 2
	end
	table.sort(out, function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then return ra < rb end
		return (a.posted or 0) > (b.posted or 0)
	end)
	return out
end

function Rides.Recent(max)
	local me, out = U.Me(), {}
	for id, r in pairs(DB()) do
		if r.rider == me or r.driver == me then table.insert(out, r) end
	end
	table.sort(out, function(a, b) return (a.posted or 0) > (b.posted or 0) end)
	while table.getn(out) > (max or 10) do table.remove(out) end
	return out
end

local function Changed() U.Fire("RIDES") end

-- reviews owed block new rides, so nobody skips them
function Rides.CanAct()
	if U.Review and U.Review.Owed() > 0 then
		U.Print("finish your ride review first.")
		U.Review.ShowNext(true)
		return false
	end
	if not Comm.Connected() then
		U.Print("not connected to the ride channel yet. Try again in a moment, or type /uber join.")
		return false
	end
	return true
end

local function Announce(r)
	r.seen = time()
	r.lastAnnounce = GetTime()
	Comm.Send("L", { r.id, r.kind, r.from, r.to, r.price, r.note or "", r.status, r.driver or "", r.posted })
end

-------------------------------------------------------------------------------
-- Rider actions
-------------------------------------------------------------------------------
function Rides.Post(kind, from, to, price, note)
	if not Rides.CanAct() then return false end
	if Rides.MyRide() then U.Print("you already have a ride listed. Cancel it first."); return false end
	if kind ~= "P" and kind ~= "S" then return false end
	from, to, note = U.Clean(from, 40), U.Clean(to, 40), U.Clean(note, 60)
	if to == "" then U.Print("say where you want to go."); return false end
	if string.lower(GetZoneText() or "") == string.lower(to) then U.Print("you are already in " .. to .. "."); return false end
	if not price then U.Print("set a price, like 2g or 1g 50s."); return false end
	local now = time()
	local id = U.Me() .. "." .. now
	while DB()[id] do now = now + 1; id = U.Me() .. "." .. now end
	local r = {
		id = id, rider = U.Me(), kind = kind, from = from, to = to,
		price = price, note = note, status = "open", posted = now, paid = 0,
		code = NewCode(),
	}
	DB()[id] = r
	Announce(r)
	U.Print("ride listed: " .. U.KIND_NAME[kind] .. " to " .. to .. " for " .. U.Money(price) .. ". Waiting for a " .. string.lower(U.KIND_CLASS[kind]) .. "...")
	Changed()
	return true
end

function Rides.Cancel(id)
	local r = Rides.Get(id)
	if not r or r.rider ~= U.Me() then return end
	if r.status == "claimed" then return Rides.End(id) end
	r.status = "cancelled"
	r.doneAt = time()
	Comm.Send("X", { id })
	Changed()
end

-------------------------------------------------------------------------------
-- Driver actions
-------------------------------------------------------------------------------
-- the class a ride needs: portals need a mage, summons a warlock
local function NeedClass(kind)
	if kind == "P" then return "MAGE" end
	if kind == "S" then return "WARLOCK" end
	return nil
end

function Rides.CanDrive(r)
	return r and r.status == "open" and r.rider ~= U.Me() and U.MyKind() == r.kind
end

function Rides.Claim(id)
	local r = Rides.Get(id)
	if r and r.status == "open" and U.MyKind() ~= r.kind then
		U.Print("only a " .. string.lower(U.KIND_CLASS[r.kind]) .. " can take a " .. string.lower(U.KIND_NAME[r.kind]) .. " ride.")
		return
	end
	if not Rides.CanDrive(r) then return end
	if not Rides.CanAct() then return end
	Rides.claiming[id] = GetTime()
	Comm.Send("C", { id, U.MyClass() })
	U.Print("claimed " .. r.rider .. "'s ride to " .. r.to .. " for " .. U.Money(r.price) .. ". Waiting for them to confirm...")
	U.After(CLAIM_WAIT, function()
		if Rides.claiming[id] then
			Rides.claiming[id] = nil
			local now = Rides.Get(id)
			if not (now and now.driver == U.Me()) then
				U.Print(r.rider .. " did not confirm your claim. They may be offline or someone else got there first.")
				Changed()
			end
		end
	end)
	Changed()
end

function Rides.Release(id)
	local r = Rides.Get(id)
	if not r or r.driver ~= U.Me() or r.status ~= "claimed" then return end
	r.status = "open"
	r.driver = nil
	r.seen = time()
	Comm.Send("U", { id })
	U.Print("you let go of " .. r.rider .. "'s ride.")
	Changed()
end

-------------------------------------------------------------------------------
-- Either side: end the ride. Both get a review to fill in.
-------------------------------------------------------------------------------
function Rides.End(id)
	local r = Rides.Get(id)
	if not r or r.status ~= "claimed" then return end
	local partner, role = Rides.Partner(r)
	if not partner then return end
	r.status = "done"
	r.doneAt = time()
	Comm.Send("F", { id })
	if U.Review then U.Review.Queue(r, partner, role) end
	Changed()
end

-- a confirmed ride lifts the reviews already stored for it
local function Confirm(r)
	if r.confirmed then return end
	r.confirmed = true
	if U.Ratings then U.Ratings.Confirmed(r.id, r.rider, r.driver) end
end

-- the rider's addon, on arrival: quietly send the rider's code and end the
-- ride. The rider's review waits for the driver's answer; if none comes (the
-- driver logged off), it comes up anyway after a while.
local ANSWER_WAIT = 120
local function Arrive(r)
	r.arrived = true
	if r.status == "claimed" then
		r.status = "done"
		r.doneAt = time()
	end
	r.code = r.code or NewCode()
	Comm.Send("A", { r.id, r.code })
	U.After(ANSWER_WAIT, function()
		if U.Review and not r.confirmed then U.Review.Queue(r, r.driver, "driver") end
	end)
	Changed()
end

-------------------------------------------------------------------------------
-- Incoming
-------------------------------------------------------------------------------
local function Alert(r)
	if not U.cdb.alerts or U.MyKind() ~= r.kind then return end
	local rating = U.Ratings and U.Ratings.Text(r.rider) or ""
	U.Print("|cff40ff40new fare|r: " .. r.rider .. " (" .. rating .. ") wants a "
		.. string.lower(U.KIND_NAME[r.kind]) .. " to " .. r.to .. " for |cffffffff" .. U.Money(r.price) .. "|r. Type /uber to claim it.")
	if U.cdb.alertSound then PlaySound("TellMessage") end
end

Comm.Register("L", function(sender, f)
	local id, kind, from, to, price, note, status, driver, posted = f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9]
	if RiderOf(id) ~= sender then return end
	if kind ~= "P" and kind ~= "S" then return end
	if status ~= "open" and status ~= "claimed" then return end
	price = tonumber(price)
	if not price or price < 0 then return end
	if driver == "" then driver = nil end
	if status == "claimed" and not driver then return end
	local r = DB()[id]
	if r and (r.status == "done" or r.status == "cancelled") then return end
	local isNew = (r == nil)
	local prevDriver = r and r.driver
	if not r then
		r = { id = id, rider = sender, paid = 0 }
		DB()[id] = r
	end
	r.kind, r.from, r.to, r.price, r.note = kind, from, to, price, note
	r.status, r.driver = status, driver
	r.posted = tonumber(posted) or time()
	r.seen = time()
	local me = U.Me()
	if isNew and status == "open" then Alert(r) end
	if driver == me and prevDriver ~= me then
		Rides.claiming[id] = nil
		U.Print("|cff40ff40you got the fare|r: " .. sender .. " (" .. U.Ratings.Text(sender) .. ") at " .. (from ~= "" and from or "?")
			.. ", " .. string.lower(U.KIND_NAME[kind]) .. " to " .. to .. " for " .. U.Money(price) .. ". They will invite you.")
		PlaySound("ReadyCheck")
	elseif prevDriver == me and driver ~= me then
		U.Print(sender .. "'s ride is no longer yours.")
	elseif Rides.claiming[id] and driver and driver ~= me then
		Rides.claiming[id] = nil
		U.Print(driver .. " got " .. sender .. "'s ride first.")
	end
	Changed()
end)

Comm.Register("C", function(sender, f)
	local id, class = f[1], f[2]
	local r = DB()[id]
	if not r or r.rider ~= U.Me() or r.status ~= "open" then return end
	local want = NeedClass(r.kind)
	if class ~= want then return end
	-- the class in a claim is the claimer's word; if they are already in my
	-- group, the game can tell us for sure
	local real = U.GroupClass(sender)
	if real and real ~= want then return end
	r.status = "claimed"
	r.driver = sender
	r.classOk = (real == want) or nil
	Announce(r)
	U.Print("|cff40ff40" .. sender .. "|r (" .. U.Ratings.Text(sender) .. ") claimed your ride to " .. r.to .. ".")
	PlaySound("ReadyCheck")
	if U.cdb.autoInvite and not U.InGroupWith(sender) then InviteByName(sender) end
	Changed()
end)

Comm.Register("U", function(sender, f)
	local r = DB()[f[1]]
	if not r or r.driver ~= sender or r.status ~= "claimed" then return end
	r.status = "open"
	r.driver = nil
	r.classOk = nil
	if r.rider == U.Me() then
		U.Print(sender .. " let go of your ride. It is back on the board.")
		Announce(r)
	end
	Changed()
end)

Comm.Register("X", function(sender, f)
	local r = DB()[f[1]]
	if not r or r.rider ~= sender then return end
	if r.status ~= "open" and r.status ~= "claimed" then return end
	if r.driver == U.Me() then U.Print(sender .. " cancelled their ride.") end
	r.status = "cancelled"
	r.doneAt = time()
	Changed()
end)

Comm.Register("F", function(sender, f)
	local r = DB()[f[1]]
	if not r or r.status ~= "claimed" then return end
	if sender ~= r.rider and sender ~= r.driver then return end
	r.status = "done"
	r.doneAt = time()
	local partner, role = Rides.Partner(r)
	if partner == sender and U.Review then
		U.Print(sender .. " ended the ride.")
		U.Review.Queue(r, partner, role)
	end
	Changed()
end)

-- the rider arrived. Accepted for a claimed ride, or one ended in the last
-- little while (a driver may press End as soon as the portal is up).
local ARRIVE_WINDOW = 15 * 60
local function ArrivalOk(r)
	if not r or not r.driver then return false end
	if r.status == "claimed" then return true end
	return r.status == "done" and time() - (r.doneAt or 0) < ARRIVE_WINDOW
end

Comm.Register("A", function(sender, f)
	local r = DB()[f[1]]
	if not ArrivalOk(r) or sender ~= r.rider or not f[2] or f[2] == "" then return end
	r.arrived = true
	r.rcode = f[2]
	if r.status == "claimed" then
		r.status = "done"
		r.doneAt = time()
	end
	if r.driver == U.Me() then
		-- answer with my code, for this rider's code only
		r.dcode = r.dcode or NewCode()
		Comm.Send("K", { r.id, r.rcode, r.dcode })
		Confirm(r)
		if U.Review then U.Review.Queue(r, sender, "rider") end
	end
	Changed()
end)

Comm.Register("K", function(sender, f)
	local r = DB()[f[1]]
	if not r or sender ~= r.driver or not r.arrived then return end
	local mine = (r.rider == U.Me()) and r.code or r.rcode
	if not mine or f[2] ~= mine or not f[3] or f[3] == "" then return end
	r.dcode = f[3]
	Confirm(r)
	if r.rider == U.Me() and U.Review then U.Review.Queue(r, r.driver, "driver") end
	Changed()
end)

local lastHelloAnswer = 0
Comm.Register("H", function(sender, f)
	local r = Rides.MyRide()
	if not r or GetTime() - lastHelloAnswer < 20 then return end
	lastHelloAnswer = GetTime()
	U.After(2 + math.random() * 4, function()
		if Rides.MyRide() == r then Announce(r) end
	end)
end)

-- Once my driver joins my group the game shows their real class. A claim from
-- the wrong class (only possible with a changed addon) is thrown out and the
-- ride goes back on the board.
local function CheckDriverClass()
	local r = Rides.MyRide()
	if not r or r.status ~= "claimed" or r.classOk then return end
	local real = U.GroupClass(r.driver)
	if not real then return end
	local want = NeedClass(r.kind)
	if real == want then
		r.classOk = true
		return
	end
	U.Print("|cffff5555" .. r.driver .. " is not a " .. string.lower(U.KIND_CLASS[r.kind]) .. "|r, so they can't take this ride. It is back on the board.")
	r.status = "open"
	r.driver = nil
	r.classOk = nil
	Announce(r)
	Changed()
end
U.On("PARTY_MEMBERS_CHANGED", CheckDriverClass)
U.On("RAID_ROSTER_UPDATE", CheckDriverClass)

-- Arrival: while my ride is claimed, reaching the destination (the zone or
-- spot I typed) ends it by itself and brings up the review.
local function Matches(place, want)
	place, want = string.lower(place or ""), string.lower(U.Trim(want or ""))
	if place == "" or string.len(want) < 3 then return false end
	return string.find(place, want, 1, true) ~= nil or string.find(want, place, 1, true) ~= nil
end

local function CheckArrival()
	local me = U.Me()
	local zone, sub = GetZoneText(), GetSubZoneText()
	for id, r in pairs(DB()) do
		if r.rider == me and not r.arrived and ArrivalOk(r) then
			if Matches(zone, r.to) or Matches(sub, r.to) then
				Arrive(r)
			end
		end
	end
end
U.On("ZONE_CHANGED_NEW_AREA", function() U.After(1, CheckArrival) end)
U.On("ZONE_CHANGED", function() U.After(1, CheckArrival) end)

-------------------------------------------------------------------------------
-- Upkeep: refresh my listing, drop old rides
-------------------------------------------------------------------------------
U.Every(15, function()
	local r = Rides.MyRide()
	if r and Comm.Connected() and GetTime() - (r.lastAnnounce or 0) > REFRESH then Announce(r) end
	-- forget claims that never got an answer
	for id, t in pairs(Rides.claiming) do
		if GetTime() - t > CLAIM_WAIT + 5 then Rides.claiming[id] = nil end
	end
end)

-- Other people's rides are only needed while they are on the board. Once one
-- ends (or goes quiet after being claimed), only who was on it is kept, as a
-- short line in db.trips, so reviews of it can still be checked.
local MINE_KEEP = 20

local function Trips()
	if type(U.db.trips) ~= "table" then U.db.trips = {} end
	return U.db.trips
end

-- rider, driver and confirmed (both codes seen) of a ride this client saw claimed, or nil
function Rides.Parties(id)
	local r = DB()[id]
	if r and r.driver and (r.status == "claimed" or r.status == "done") then return r.rider, r.driver, r.confirmed end
	local t = Trips()[id]
	if t then
		local _, _, rider, driver, flag = string.find(t, "^([^:]+):([^:]+):(%a?):")
		return rider, driver, flag == "c"
	end
	return nil
end

local function Prune()
	local now, me = time(), U.Me()
	local trips = Trips()
	local mine = {}
	for id, r in pairs(DB()) do
		if r.rider == me or r.driver == me then
			table.insert(mine, r)
		elseif not Rides.Live(r) then
			if r.driver and (r.status == "claimed" or r.status == "done") then
				trips[id] = r.rider .. ":" .. r.driver .. ":" .. (r.confirmed and "c" or "") .. ":" .. (r.doneAt or r.seen or now)
			end
			DB()[id] = nil
		end
	end
	-- my own rides: the last few, for the You tab
	table.sort(mine, function(a, b) return (a.posted or 0) > (b.posted or 0) end)
	for i = 1, table.getn(mine) do
		local r = mine[i]
		if i > MINE_KEEP and not Rides.Live(r) then DB()[r.id] = nil end
	end
	for id, t in pairs(trips) do
		local _, _, at = string.find(t, ":(%d+)$")
		if now - (tonumber(at) or 0) > KEEP_DONE then trips[id] = nil end
	end
end

U.On("PLAYER_LOGIN", function()
	Prune()
	-- a ride of mine from before a long logout is over
	local me, now = U.Me(), time()
	for id, r in pairs(DB()) do
		if r.rider == me and (r.status == "open" or r.status == "claimed") and now - (r.seen or 0) > 20 * 60 then
			r.status = "cancelled"
			r.doneAt = now
		end
	end
end)
U.Every(3600, Prune)

-- once connected, put my ride back on everyone's board
U.Listen("CHANNEL", function()
	local r = Rides.MyRide()
	if r then U.After(3, function() Announce(r) end) end
end)

-------------------------------------------------------------------------------
-- Payment: watch the trade window. Gold that changes hands with the other
-- person on a ride is written on the ride, and shown when reviewing it.
-------------------------------------------------------------------------------
local trade = nil   -- { partner, give, get }

local function RideWith(name)
	if not name then return nil end
	local best
	local now = time()
	for id, r in pairs(DB()) do
		local partner = Rides.Partner(r)
		if partner == name and (r.status == "claimed" or (r.status == "done" and now - (r.doneAt or 0) < 3600)) then
			if not best or (r.posted or 0) > (best.posted or 0) then best = r end
		end
	end
	return best
end

local function Snapshot()
	if not trade then return end
	trade.give = GetPlayerTradeMoney() or 0
	trade.get = GetTargetTradeMoney() or 0
end

U.On("TRADE_SHOW", function()
	trade = { partner = UnitName("NPC"), give = 0, get = 0 }
end)
U.On("TRADE_MONEY_CHANGED", Snapshot)
U.On("TRADE_ACCEPT_UPDATE", Snapshot)
U.On("PLAYER_TRADE_MONEY", Snapshot)

local function TradeDone()
	if not trade then return end
	local t = trade
	trade = nil
	local r = RideWith(t.partner)
	if not r then return end
	local amount = (r.driver == U.Me()) and t.get or t.give
	if amount <= 0 then return end
	r.paid = (r.paid or 0) + amount
	U.Print("recorded " .. U.Money(amount) .. (r.driver == U.Me() and " from " or " to ") .. t.partner .. " for the ride (" .. U.Money(r.paid) .. " of " .. U.Money(r.price) .. ").")
	Changed()
	if U.Review then U.Review.PaidChanged(r) end
end

U.On("UI_INFO_MESSAGE", function(msg)
	if ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then TradeDone() end
end)
U.On("CHAT_MSG_SYSTEM", function(msg)
	if ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then TradeDone() end
end)
U.On("TRADE_CLOSED", function()
	-- the completion message comes around the same moment; give it a beat
	local t = trade
	U.After(1, function() if trade == t then trade = nil end end)
end)

end)
