--[[
by Dorann
Reduces farclip (terrain distance) to a minimum in naxxramas to avoid screen freezes
--]]


assert(BigWigs, "BigWigs not found!")

------------------------------
--      Are you local?      --
------------------------------
local L = AceLibrary("AceLocale-2.2"):new("BigWigsThreat")
----------------------------
--      Localization      --
----------------------------

L:RegisterTranslations("enUS", function()
	return {
		["Threat"] = true,
		["ThreatDesc"] = "Parses messages from TWThreat for usage in BigWigs plugins.",
		["Active"] = true,
		["Activate the plugin."] = true,
		["Debug"] = true,
	}
end)

----------------------------------
--      Module Declaration      --
----------------------------------

BigWigsThreat = BigWigs:NewModule(L["Threat"])
BigWigsThreat.revision = 20011
BigWigsThreat.defaultDB = {
	active = false,
	debug = false,
}
BigWigsThreat.consoleCmd = "threat"

BigWigsThreat.consoleOptions = {
	type = "group",
	name = L["Threat"],
	desc = L["ThreatDesc"],
	args = {
		debug = {
			type = "toggle",
			name = L["Debug"],
			desc = L["Debug"],
			order = 1,
			get = function()
				return BigWigsThreat.db.profile.debug
			end,
			set = function(v)
				BigWigsThreat.db.profile.debug = v
			end,
		},
	}
}

BigWigsThreat.threatApi = 'TWTv4=';
BigWigsThreat.UDTS = 'TWT_UDTSv4';

BigWigsThreat.prefix = 'TWT'
BigWigsThreat.channel = ''
BigWigsThreat.threats = {}

BigWigsThreat.playerNamesToNotify = {}
BigWigsThreat.tankNotify = false

------------------------------
--      Initialization      --
------------------------------

function BigWigsThreat:OnEnable()
	BigWigsThreat:StartListening()
end

function BigWigsThreat:OnDisable()
	BigWigsThreat:StopListening()
end

function BigWigsThreat:IsListening()
	return self:IsEventRegistered("CHAT_MSG_ADDON")
end

function BigWigsThreat:StartListening()
	if not self:IsListening() then
		self:RegisterEvent("CHAT_MSG_ADDON", "Event")
	end
end

function BigWigsThreat:StopListening()
	if self:IsListening() then
		self:UnregisterEvent("CHAT_MSG_ADDON")
	end
end

function BigWigsThreat:EnableEventsForTank()
	if self.tankNotify == false then
		self:Debug('Enabling events for tank')
		self.tankNotify = true
	end
end

function BigWigsThreat:DisableEventsForTank()
	if self.tankNotify == true then
		self:Debug('Disabling events for tank')
		self.tankNotify = false
	end
end

function BigWigsThreat:EnableEventsForPlayerName(playerName)
	if not self.playerNamesToNotify[playerName] then
		self:Debug('Enabling events for {' .. playerName .. '}')
		self.playerNamesToNotify[playerName] = true
	end
end

function BigWigsThreat:DisableEventsForPlayerName(playerName)
	if self.playerNamesToNotify[playerName] then
		self:Debug('Disabling events for {' .. playerName .. '}')
		self.playerNamesToNotify[playerName] = nil
	end
end

function BigWigsThreat:DisablePlayerEvents()
	self:Debug('Disabling all player events')
	self.playerNamesToNotify = {}
end

function BigWigsThreat:Debug(msg)
	if self.db.profile.debug then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	end
end

-- TWThreat packets: "TWTv4=name:tank:threat:perc:melee;name:...". They come
-- several times a second in a raid, so they are not split up: the last packet
-- is kept as it is and read in place, with string positions, only for what a
-- module asked for (the tank, named players, GetPlayerInfo). Nothing is built
-- per packet or per player, so the garbage collector has nothing to do.

-- after "name:", the four other fields; () captures positions, not strings
local RECORD = "^()[^:;]*():()[^:;]*():()[^:;]*():()[^:;]*()"

-- the field from i to j - 1 is exactly "1"
local function isOne(s, i, j)
	return j - i == 1 and string.byte(s, i) == 49
end

local packet = nil  -- last threat packet (the event's own string)
local first = nil   -- position of the first record in it

-- the number in s from i to j - 1 (digits, an optional "-" and "."), or nil;
-- read byte by byte so that no string is made
local function readNumber(s, i, j)
	if i >= j then return nil end
	local n, scale, neg, seen = 0, nil, false, false
	for k = i, j - 1 do
		local b = string.byte(s, k)
		if b >= 48 and b <= 57 then
			n = n * 10 + b - 48
			seen = true
			if scale then scale = scale * 10 end
		elseif b == 46 and not scale then
			scale = 1
		elseif b == 45 and k == i then
			neg = true
		else
			return nil
		end
	end
	if not seen then return nil end
	if scale then n = n / scale end
	if neg then n = -n end
	return n
end

-- the record whose fields start at `pos` (just after "name:"):
-- tank, threat, perc, melee, end position; nil if malformed
local function readRecord(pos)
	local _, e, k1, k2, t1, t2, p1, p2, m1, m2 = string.find(packet, RECORD, pos)
	if not e then return nil end
	return isOne(packet, k1, k2), readNumber(packet, t1, t2), readNumber(packet, p1, p2), isOne(packet, m1, m2), e
end

-- start of the fields of `name`'s record in the current packet, or nil.
-- keys: { "=name:", ";name:" }, made once per name
local function findPlayer(keys)
	local s, e = string.find(packet, keys[1], first - 1, true)
	if s ~= first - 1 then
		s, e = string.find(packet, keys[2], first, true)
	end
	if not s then return nil end
	return e + 1
end

local playerKeys = {} -- name -> { "=name:", ";name:" }
local function keysFor(name)
	local keys = playerKeys[name]
	if not keys then
		keys = { "=" .. name .. ":", ";" .. name .. ":" }
		playerKeys[name] = keys
	end
	return keys
end

function BigWigsThreat:Event()
	local msg = arg2
	if type(msg) ~= "string" then return end
	local _, e = string.find(msg, self.threatApi, 1, true)
	if not e then return end
	packet, first = msg, e + 1
	self.tankName = nil -- read again on demand (TankName)

	if self.tankNotify == true then
		-- every record flagged as the tank
		local pos = first
		while true do
			local colon = string.find(packet, ":", pos, true)
			if not colon then break end
			local tank, threat, perc, melee, recEnd = readRecord(colon + 1)
			if recEnd and tank and threat and perc then
				local player = string.sub(packet, pos, colon - 1)
				self.tankName = player
				if self.db.profile.debug then self:Debug('Notifying for tank {' .. player .. '}') end
				self:TriggerEvent("BigWigs_ThreatUpdate", player, threat, perc, tank, melee)
			end
			-- next record: after the next ";" (also past a malformed record)
			local semi = string.find(packet, ";", colon, true)
			if not semi then break end
			pos = semi + 1
		end
	end

	for player in pairs(self.playerNamesToNotify) do
		local pos = findPlayer(keysFor(player))
		if pos then
			local tank, threat, perc, melee = readRecord(pos)
			if threat and perc then
				if self.db.profile.debug then self:Debug('Notifying for {' .. player .. '}') end
				self:TriggerEvent("BigWigs_ThreatUpdate", player, threat, perc, tank, melee)
			end
		end
	end
end

-- name of the tank in the last packet, or nil
function BigWigsThreat:TankName()
	if self.tankName or not packet then return self.tankName end
	local pos = first
	while true do
		local colon = string.find(packet, ":", pos, true)
		if not colon then return nil end
		local tank, _, _, _, recEnd = readRecord(colon + 1)
		if recEnd and tank then
			self.tankName = string.sub(packet, pos, colon - 1)
			return self.tankName
		end
		local semi = string.find(packet, ";", colon, true)
		if not semi then return nil end
		pos = semi + 1
	end
end

-- returns {
-- threat = threatValue,
-- tank = boolean,
-- perc = threatPercentage,
-- melee = boolean
-- } from the last packet (all false if the player is not in it). The table is
-- reused for that player: read it right away, don't keep it.
local noInfo = { threat = false, tank = false, perc = false, melee = false }
local playerInfo = {} -- name -> reused result table
function BigWigsThreat:GetPlayerInfo(playerName)
	if not packet or type(playerName) ~= "string" then return noInfo end
	local pos = findPlayer(keysFor(playerName))
	if not pos then return noInfo end
	local tank, threat, perc, melee = readRecord(pos)
	if not threat or not perc then return noInfo end
	local info = playerInfo[playerName]
	if not info then
		info = {}
		playerInfo[playerName] = info
	end
	info.threat, info.tank, info.perc, info.melee = threat, tank, perc, melee
	return info
end
