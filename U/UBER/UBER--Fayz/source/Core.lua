-------------------------------------------------------------------------------
-- UBER core: namespace, saved variables, events, timers, small helpers and
-- slash commands. Written for the 1.12 client (Lua 5.0): no # operator, no
-- string.match, no select, no % operator.
-------------------------------------------------------------------------------
UBER = UBER or {}
local U = UBER

U.VERSION = "0.1.0"
U.MEDIA = "Interface\\AddOns\\Uber\\Textures\\"
U.TAG = "|cff69ccf0UBER|r: "
U.BLUE = { .41, .8, .94 }

function U.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(U.TAG .. tostring(msg))
end

-- Runs a chunk of setup code. Errors are printed at login (1.12 hides Lua
-- errors by default), so a broken part never fails silently.
function U.Try(label, fn)
	local ok, err = pcall(fn)
	if not ok then
		U.loadErrors = U.loadErrors or {}
		table.insert(U.loadErrors, label .. ": " .. tostring(err))
	end
	return ok
end

-------------------------------------------------------------------------------
-- Events and timers run off one hidden frame
-------------------------------------------------------------------------------
local driver = CreateFrame("Frame")
local handlers = {}
local timers = {}

function U.On(ev, fn)
	if not handlers[ev] then
		handlers[ev] = {}
		driver:RegisterEvent(ev)
	end
	table.insert(handlers[ev], fn)
end

function U.After(delay, fn)
	table.insert(timers, { t = GetTime() + delay, fn = fn })
end

-- runs fn every `every` seconds, forever
function U.Every(every, fn)
	local function tick()
		local ok, err = pcall(fn)
		if not ok and U.debug then U.Print("|cffff5555error|r " .. tostring(err)) end
		U.After(every, tick)
	end
	U.After(every, tick)
end

driver:SetScript("OnEvent", function()
	local list = handlers[event]
	if list then
		for i = 1, table.getn(list) do
			local ok, err = pcall(list[i], arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
			if not ok and U.debug then U.Print("|cffff5555error|r " .. event .. ": " .. tostring(err)) end
		end
	end
end)

driver:SetScript("OnUpdate", function()
	if table.getn(timers) > 0 then
		local now = GetTime()
		local i = 1
		while i <= table.getn(timers) do
			local tm = timers[i]
			if now >= tm.t then
				table.remove(timers, i)
				local ok, err = pcall(tm.fn)
				if not ok and U.debug then U.Print("|cffff5555error|r " .. tostring(err)) end
			else
				i = i + 1
			end
		end
	end
end)

-- internal notifications between files ("RIDES", "RATINGS", "CHANNEL", "PENDING")
local listeners = {}
function U.Listen(what, fn)
	listeners[what] = listeners[what] or {}
	table.insert(listeners[what], fn)
end
function U.Fire(what)
	local list = listeners[what]
	if not list then return end
	for i = 1, table.getn(list) do pcall(list[i]) end
end

-------------------------------------------------------------------------------
-- Saved variables. UberDB is shared by the account (rides seen, reviews heard);
-- UberCharDB is this character's own (settings, reviews still owed).
-------------------------------------------------------------------------------
local CHAR_DEFAULTS = {
	minimapPos = 200,
	minimapHidden = false,
	scale = 1,
	alerts = true,        -- tell drivers about new rides they can take
	alertSound = true,
	autoInvite = true,    -- invite your driver as soon as they claim
	tooltip = true,       -- show ratings on player tooltips
	filter = "all",       -- board filter: all, P, S
	skin = "modern",      -- the window look: modern or classic
}

U.On("ADDON_LOADED", function(name)
	if name ~= "Uber" then return end
	if type(UberDB) ~= "table" then UberDB = {} end
	if type(UberCharDB) ~= "table" then UberCharDB = {} end
	local db, cdb = UberDB, UberCharDB
	if type(db.rides) ~= "table" then db.rides = {} end
	if type(db.reviews) ~= "table" then db.reviews = {} end
	if type(cdb.pending) ~= "table" then cdb.pending = {} end
	if type(cdb.reviewed) ~= "table" then cdb.reviewed = {} end
	for k, v in pairs(CHAR_DEFAULTS) do
		if cdb[k] == nil then cdb[k] = v end
	end
	-- modern is the default until a look is picked in Settings
	if not cdb.skinPicked then cdb.skin = "modern" end
	U.db, U.cdb = db, cdb
	U.Fire("LOADED")
end)

U.On("PLAYER_LOGIN", function()
	if U.loadErrors then
		for i = 1, table.getn(U.loadErrors) do U.Print("|cffff5555error|r " .. U.loadErrors[i]) end
	end
end)

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
function U.Me()
	return UnitName("player")
end

function U.MyClass()
	local _, token = UnitClass("player")
	return token
end

-- the kind of ride this character can give: "P" (mage portal), "S" (warlock summon) or nil
function U.MyKind()
	local c = U.MyClass()
	if c == "MAGE" then return "P" end
	if c == "WARLOCK" then return "S" end
	return nil
end

U.KIND_NAME = { P = "Portal", S = "Summon" }
U.KIND_CLASS = { P = "Mage", S = "Warlock" }
U.KIND_ICON = {
	P = "Interface\\Icons\\Spell_Arcane_PortalDarnassus",
	S = "Interface\\Icons\\Spell_Shadow_Twilight",
}

function U.Trim(s)
	s = tostring(s or "")
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

function U.Split(s, sep)
	local out = {}
	local pos = 1
	while true do
		local a = string.find(s, sep, pos, true)
		if not a then
			table.insert(out, string.sub(s, pos))
			break
		end
		table.insert(out, string.sub(s, pos, a - 1))
		pos = a + 1
	end
	return out
end

-- free text a player typed: no chat codes, no line breaks, limited length
function U.Clean(s, maxLen)
	s = U.Trim(s)
	s = string.gsub(s, "|", "")
	s = string.gsub(s, "[\r\n\t]", " ")
	if maxLen and string.len(s) > maxLen then s = string.sub(s, 1, maxLen) end
	return s
end

-- copper -> "1g 50s", "75s", "20c", "free"
function U.Money(c)
	c = math.floor(tonumber(c) or 0)
	if c <= 0 then return "free" end
	local g = math.floor(c / 10000)
	local s = math.floor(math.mod(c, 10000) / 100)
	local cc = math.mod(c, 100)
	local parts = {}
	if g > 0 then table.insert(parts, g .. "g") end
	if s > 0 then table.insert(parts, s .. "s") end
	if cc > 0 and g == 0 then table.insert(parts, cc .. "c") end
	if table.getn(parts) == 0 then return "free" end
	return table.concat(parts, " ")
end

-- "2g", "1g 50s", "75s", "1.5" (a plain number is gold) -> copper, or nil
function U.ParseMoney(text)
	text = string.lower(U.Trim(text))
	if text == "" then return nil end
	if text == "free" or text == "0" then return 0 end
	local plain = tonumber(text)
	if plain then
		if plain < 0 then return nil end
		return math.floor(plain * 10000 + .5)
	end
	local total, found = 0, false
	for num, unit in string.gfind(text, "(%d+%.?%d*)%s*([gsc])") do
		local n = tonumber(num) or 0
		if unit == "g" then total = total + n * 10000
		elseif unit == "s" then total = total + n * 100
		else total = total + n end
		found = true
	end
	if not found then return nil end
	return math.floor(total + .5)
end

-- seconds -> "now", "4m", "2h", "3d"
function U.Ago(secs)
	secs = tonumber(secs) or 0
	if secs < 60 then return "now" end
	if secs < 3600 then return math.floor(secs / 60) .. "m" end
	if secs < 86400 then return math.floor(secs / 3600) .. "h" end
	return math.floor(secs / 86400) .. "d"
end

function U.InGroupWith(name)
	if not name then return false end
	for i = 1, GetNumPartyMembers() do
		if UnitName("party" .. i) == name then return true end
	end
	for i = 1, GetNumRaidMembers() do
		if UnitName("raid" .. i) == name then return true end
	end
	return false
end

-- the class token of a player in my party or raid, or nil if they aren't in it
function U.GroupClass(name)
	if not name then return nil end
	for i = 1, GetNumRaidMembers() do
		if UnitName("raid" .. i) == name then
			local _, token = UnitClass("raid" .. i)
			return token
		end
	end
	for i = 1, GetNumPartyMembers() do
		if UnitName("party" .. i) == name then
			local _, token = UnitClass("party" .. i)
			return token
		end
	end
	return nil
end

function U.InCombat()
	return UnitAffectingCombat("player") and true or false
end

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------
SLASH_UBER1 = "/uber"
SlashCmdList["UBER"] = function(msg)
	msg = string.lower(U.Trim(msg))
	if msg == "" or msg == "show" or msg == "toggle" then
		if U.UI then U.UI.Toggle() end
	elseif msg == "board" or msg == "ride" or msg == "request" or msg == "you" or msg == "settings" then
		if U.UI then U.UI.Show(msg == "ride" and "request" or msg) end
	elseif msg == "status" then
		U.Print((U.Comm and U.Comm.StatusText()) or "not loaded")
	elseif msg == "join" then
		if U.Comm then U.Comm.Rejoin() end
	elseif msg == "minimap" then
		U.cdb.minimapHidden = not U.cdb.minimapHidden
		if U.UpdateMinimapButton then U.UpdateMinimapButton() end
	elseif msg == "review" then
		if U.Review then U.Review.ShowNext(true) end
	elseif msg == "debug" then
		U.debug = not U.debug
		U.Print("debug " .. (U.debug and "on" or "off"))
	else
		U.Print("/uber opens the window. /uber ride asks for a ride. /uber board shows open rides. /uber status shows the connection. /uber join rejoins the channel. /uber minimap hides or shows the minimap button.")
	end
end
