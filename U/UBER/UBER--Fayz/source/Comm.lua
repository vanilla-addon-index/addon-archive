-------------------------------------------------------------------------------
-- UBER network. The 1.12 client has no addon whispers and no way to reach
-- strangers with addon messages, so UBER players meet in a hidden chat channel
-- (one per faction, as all custom channels are) and talk in short coded lines.
-- Those lines never show in the chat windows.
--
-- The game stamps every line with the name of the player who sent it, and an
-- addon cannot change that. Everything else in UBER leans on this: a listing,
-- a claim or a review only counts when it comes from the player it is about.
--
-- Line format:  UB1~<kind>~<field>~<field>...
-- Fields are escaped so ~ | % and line breaks never appear raw.
-------------------------------------------------------------------------------
local U = UBER
local Comm = {}
U.Comm = Comm

U.Try("Comm.lua", function()

Comm.CHANNEL = "UberNet"
local PREFIX = "UB1~"
local SEND_GAP = 1.2          -- seconds between lines we send
local MAX_LEN = 250
local JOIN_DELAY = 12         -- after entering the world, let the game's own channels join first

local handlers = {}
local queue = {}              -- { text, low }
local lastSend = 0
local joinAsked = false
local greeted = false

function Comm.Esc(s)
	s = tostring(s or "")
	s = string.gsub(s, "[%%~|\r\n]", function(c)
		return string.format("%%%02X", string.byte(c))
	end)
	return s
end

function Comm.Unesc(s)
	s = string.gsub(s or "", "%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end)
	return s
end

function Comm.Register(kind, fn)
	handlers[kind] = fn
end

-------------------------------------------------------------------------------
-- Channel
-------------------------------------------------------------------------------
function Comm.ChannelId()
	local id = GetChannelName(Comm.CHANNEL)
	if id and id > 0 then return id end
	return nil
end

function Comm.Connected()
	return Comm.ChannelId() ~= nil
end

function Comm.StatusText()
	if Comm.ChannelId() then return "connected" end
	if joinAsked then return "joining..." end
	return "not connected"
end

-- keep the channel out of every chat window's channel list
local function Unlist()
	if not ChatFrame_RemoveChannel then return end
	for i = 1, (NUM_CHAT_WINDOWS or 7) do
		local f = getglobal("ChatFrame" .. i)
		if f then pcall(ChatFrame_RemoveChannel, f, Comm.CHANNEL) end
	end
end

-- in the channel: say hello once per session (or after a rejoin), so riders
-- list their rides again and the other files can catch up
local function Greet()
	Unlist()
	if greeted then return end
	greeted = true
	U.Fire("CHANNEL")
	Comm.Send("H", { U.VERSION })
end

function Comm.Join()
	-- after a /reload the game keeps us in the channel
	if Comm.ChannelId() then Greet(); return end
	joinAsked = true
	JoinChannelByName(Comm.CHANNEL)
	U.After(2, function()
		if Comm.ChannelId() then Greet() end
	end)
end

function Comm.Rejoin()
	if Comm.ChannelId() then LeaveChannelByName(Comm.CHANNEL) end
	greeted = false
	U.After(2, Comm.Join)
	U.Print("rejoining the ride channel...")
end

local entered = false
U.On("PLAYER_ENTERING_WORLD", function()
	if entered then return end
	entered = true
	U.After(JOIN_DELAY, Comm.Join)
end)

-- check now and then that we are still in the channel
U.Every(30, function()
	if entered and not Comm.ChannelId() and not U.InCombat() then Comm.Join() end
end)

-------------------------------------------------------------------------------
-- Sending
-------------------------------------------------------------------------------
-- kind: one letter. fields: a list of values. low: true puts it behind everything else.
function Comm.Send(kind, fields, low)
	local parts = { "UB1", kind }
	for i = 1, table.getn(fields or {}) do
		table.insert(parts, Comm.Esc(fields[i]))
	end
	local text = table.concat(parts, "~")
	if string.len(text) > MAX_LEN then text = string.sub(text, 1, MAX_LEN) end
	if low then
		table.insert(queue, { text = text, low = true })
	else
		-- ahead of the low ones, behind the other normal ones
		local at = table.getn(queue) + 1
		for i = 1, table.getn(queue) do
			if queue[i].low then at = i; break end
		end
		table.insert(queue, at, { text = text })
	end
end

local pump = CreateFrame("Frame")
pump:SetScript("OnUpdate", function()
	if table.getn(queue) == 0 then return end
	local now = GetTime()
	if now - lastSend < SEND_GAP then return end
	local id = Comm.ChannelId()
	if not id then return end
	lastSend = now
	local item = table.remove(queue, 1)
	SendChatMessage(item.text, "CHANNEL", nil, id)
end)

-------------------------------------------------------------------------------
-- Receiving
-------------------------------------------------------------------------------
local function IsOurChannel(chanString, chanName)
	local want = string.lower(Comm.CHANNEL)
	if chanName and string.lower(chanName) == want then return true end
	if chanString and string.find(string.lower(chanString), want, 1, true) then return true end
	return false
end

U.On("CHAT_MSG_CHANNEL", function(msg, sender, lang, chanString, a5, a6, a7, a8, chanName)
	if not IsOurChannel(chanString, chanName) then return end
	if type(msg) ~= "string" or string.sub(msg, 1, 4) ~= PREFIX then return end
	if not sender or sender == "" or sender == U.Me() then return end
	local parts = U.Split(msg, "~")
	local kind = parts[2]
	local fn = kind and handlers[kind]
	if not fn then return end
	local fields = {}
	for i = 3, table.getn(parts) do
		table.insert(fields, Comm.Unesc(parts[i]))
	end
	local ok, err = pcall(fn, sender, fields)
	if not ok and U.debug then U.Print("|cffff5555error|r " .. kind .. ": " .. tostring(err)) end
end)

-------------------------------------------------------------------------------
-- Keep the channel out of the chat windows: its lines, its join and leave
-- notices, and anything with our prefix.
-------------------------------------------------------------------------------
local HIDE_EVENTS = {
	CHAT_MSG_CHANNEL = true,
	CHAT_MSG_CHANNEL_NOTICE = true,
	CHAT_MSG_CHANNEL_NOTICE_USER = true,
	CHAT_MSG_CHANNEL_JOIN = true,
	CHAT_MSG_CHANNEL_LEAVE = true,
}

local origOnEvent = ChatFrame_OnEvent
if origOnEvent then
	ChatFrame_OnEvent = function(ev)
		ev = ev or event
		if HIDE_EVENTS[ev] and IsOurChannel(arg4, arg9) then return end
		return origOnEvent(ev)
	end
end

-- a second net for chat addons that draw messages their own way
local function Hidden(text)
	if type(text) ~= "string" then return false end
	if string.find(text, "UB1~%u", 1) then return true end
	if string.find(string.lower(text), "%d+%. " .. string.lower(Comm.CHANNEL) .. "%]") then return true end
	return false
end

local function Wrap(frame)
	if not frame or not frame.AddMessage or frame.UberWrapped == frame.AddMessage then return end
	local orig = frame.AddMessage
	local function wrapped(self, text, a, b, c, d, e)
		if Hidden(text) then return end
		return orig(self, text, a, b, c, d, e)
	end
	frame.AddMessage = wrapped
	frame.UberWrapped = wrapped
end

local function WrapAll()
	for i = 1, (NUM_CHAT_WINDOWS or 7) do
		Wrap(getglobal("ChatFrame" .. i))
	end
end
WrapAll()
U.On("PLAYER_LOGIN", WrapAll)
U.On("PLAYER_ENTERING_WORLD", function() U.After(1, WrapAll) end)

end)
