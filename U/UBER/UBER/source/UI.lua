-------------------------------------------------------------------------------
-- UBER window: 400x514 dialog box with the logo in the top-left corner,
-- spellbook-style icon tabs down the right edge and a grip in the bottom-right
-- corner that scales the window.
--   Board     open rides; claim, cancel, end
--   Ride      ask for a portal or a summon
--   You       your rating and your recent rides
--   Settings  alerts, invites, tooltips, channel
-------------------------------------------------------------------------------
local U = UBER
local UI = {}
U.UI = UI

U.Try("UI.lua", function()

local W, H = 400, 514
local MIN_SCALE, MAX_SCALE = .6, 1.6
local ROWS, ROW_H = 8, 38

UI.tab = "board"
UI.offset = 0
UI.kind = nil

local TABS = {
	{ key = "board", tip = "Ride board", icon = "Interface\\Icons\\INV_Misc_Map_01" },
	{ key = "request", tip = "Ask for a ride", icon = "Interface\\Icons\\Spell_Arcane_PortalDarnassus" },
	{ key = "you", tip = "Your rating and rides", icon = "Interface\\Icons\\INV_Misc_Note_01" },
	{ key = "settings", tip = "Settings", icon = "Interface\\Icons\\INV_Misc_Gear_01" },
}

local BOX_BACKDROP = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function FitText(fs, text, maxw)
	fs:SetText(text)
	if (fs:GetStringWidth() or 0) <= maxw then return end
	local t = text
	while string.len(t) > 4 do
		t = string.sub(t, 1, string.len(t) - 1)
		fs:SetText(t .. "..")
		if (fs:GetStringWidth() or 0) <= maxw then return end
	end
end

local Skin = U.Skin

-- a font string that follows the chosen look
local function Font(parent, tpl, opt, layer)
	local fs = parent:CreateFontString(nil, layer or "ARTWORK", tpl)
	opt = opt or {}
	opt.font = tpl
	Skin.Register("label", fs, opt)
	return fs
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local Config = CreateFrame("Frame", "UberFrame", UIParent)
Config:Hide()
Config:SetWidth(W); Config:SetHeight(H)
Config:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Config:SetFrameStrata("HIGH")
Config:SetMovable(true)
Config:EnableMouse(true)
Config:SetClampedToScreen(true)
Config:RegisterForDrag("LeftButton")
Config:SetScript("OnDragStart", function() this:StartMoving() end)
Config:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
Config:SetBackdrop({
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 32,
	insets = { left = 11, right = 12, top = 12, bottom = 11 },
})
Config:SetBackdropColor(0, 0, 0, .9)
table.insert(UISpecialFrames, "UberFrame")
Skin.Register("window", Config)

local logoFrame = CreateFrame("Frame", nil, Config)
logoFrame:SetFrameLevel(Config:GetFrameLevel() + 5)
local logo = logoFrame:CreateTexture(nil, "ARTWORK")
logo:SetAllPoints(logoFrame)
logo:SetTexture(U.MEDIA .. "Logo")

local title = Font(Config, "GameFontNormalLarge")
title:SetHeight(20)
title:SetText("UBER")
local byline = Font(Config, "GameFontHighlightSmall")
byline:SetHeight(12)
byline:SetText("by Fayz")
local statusLine = Font(Config, "GameFontNormalSmall")
statusLine:SetHeight(12)
local subLine = Font(Config, "GameFontHighlightSmall")
subLine:SetHeight(12)

local close = CreateFrame("Button", "UberFrameClose", Config, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", Config, "TOPRIGHT", -6, -6)


local inset = CreateFrame("Frame", nil, Config)
inset:SetPoint("TOPLEFT", Config, "TOPLEFT", 14, -104)
inset:SetPoint("BOTTOMRIGHT", Config, "BOTTOMRIGHT", -14, 28)
inset:SetBackdrop(BOX_BACKDROP)
inset:SetBackdropColor(0, 0, 0, .5)
inset:SetBackdropBorderColor(.4, .4, .4, 1)
inset:EnableMouse(true)
Skin.Register("inset", inset)

-------------------------------------------------------------------------------
-- Widget helpers
-------------------------------------------------------------------------------
local function MakeButton(name, parent, text, x, y, w, fn, primary)
	local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
	b:SetWidth(w); b:SetHeight(22)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	b:SetText(text)
	local fs = b:GetFontString()
	if fs then
		fs:SetFont("Fonts\\FRIZQT__.TTF", 11)
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", b, "LEFT", 3, 0)
		fs:SetPoint("RIGHT", b, "RIGHT", -3, 0)
		fs:SetJustifyH("CENTER")
	end
	if fn then b:SetScript("OnClick", fn) end
	Skin.Register("button", b, { primary = primary })
	return b
end

local function MakeEdit(name, parent, x, y, w, maxl)
	local e = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
	e:SetWidth(w); e:SetHeight(20)
	e:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	e:SetAutoFocus(false)
	e:SetMaxLetters(maxl)
	e:SetScript("OnEscapePressed", function() this:ClearFocus() end)
	e:SetScript("OnEnterPressed", function() this:ClearFocus() end)
	Skin.Register("edit", e)
	return e
end

local function MakeCheck(name, parent, label, x, y, fn)
	local c = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
	c:SetWidth(24); c:SetHeight(24)
	c:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	getglobal(name .. "Text"):SetText(label)
	c:SetScript("OnClick", function() fn(this:GetChecked() and true or false) end)
	Skin.Register("check", c)
	return c
end

local function MakeLabel(parent, text, x, y, font)
	local fs = Font(parent, font or "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	fs:SetJustifyH("LEFT")
	fs:SetText(text)
	return fs
end

local function MakePane()
	local f = CreateFrame("Frame", nil, inset)
	f:SetAllPoints(inset)
	f:SetFrameLevel(inset:GetFrameLevel() + 1)
	f:Hide()
	return f
end

-- a button that asks for a second click first
local function Armed(btn, label, fn)
	if btn.armed then
		btn.armed = nil
		btn:SetText(label)
		fn()
	else
		btn.armed = true
		btn:SetText("Sure?")
		U.After(3, function()
			if btn.armed then btn.armed = nil; btn:SetText(label) end
		end)
	end
end

-------------------------------------------------------------------------------
-- Board
-------------------------------------------------------------------------------
local board = MakePane()
local filterBtns = {}
do
	local list = { { "all", "All" }, { "P", "Portals" }, { "S", "Summons" } }
	for i = 1, 3 do
		local b = MakeButton("UberFilter" .. i, board, list[i][2], 8 + (i - 1) * 84, -8, 80, function()
			U.cdb.filter = this.key
			UI.offset = 0
			UI.Refresh()
		end)
		b.key = list[i][1]
		filterBtns[i] = b
	end
end
local boardCount = MakeLabel(board, "", 262, -13, "GameFontHighlightSmall")
boardCount:SetWidth(100); boardCount:SetJustifyH("RIGHT")

local empty = Font(board, "GameFontDisable")
empty:SetPoint("CENTER", board, "CENTER", 0, 10)
empty:SetWidth(300)

local rows = {}
for i = 1, ROWS do
	local row = CreateFrame("Button", "UberRow" .. i, board)
	row:SetWidth(344); row:SetHeight(ROW_H - 2)
	row:SetPoint("TOPLEFT", board, "TOPLEFT", 8, -36 - (i - 1) * ROW_H)
	local hl = row:CreateTexture(nil, "BACKGROUND")
	hl:SetAllPoints(row)
	hl:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	hl:SetVertexColor(1, 1, 1, .05)
	row.bg = hl
	local icon = row:CreateTexture(nil, "ARTWORK")
	icon:SetWidth(30); icon:SetHeight(30)
	icon:SetPoint("LEFT", row, "LEFT", 3, 0)
	row.icon = icon
	row.top = Font(row, "GameFontNormal")
	row.top:SetPoint("TOPLEFT", row, "TOPLEFT", 40, -4)
	row.top:SetJustifyH("LEFT")
	row.bottom = Font(row, "GameFontHighlightSmall")
	row.bottom:SetPoint("TOPLEFT", row, "TOPLEFT", 40, -21)
	row.bottom:SetJustifyH("LEFT")
	row.btn = MakeButton("UberRow" .. i .. "Act", row, "", 274, -7, 66)
	row.btn2 = MakeButton("UberRow" .. i .. "Act2", row, "", 210, -7, 60)
	row:EnableMouseWheel(true)
	row:SetScript("OnMouseWheel", function() UI.Scroll(-arg1) end)
	row:SetScript("OnEnter", function()
		local r = this.ride
		if not r then return end
		GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
		GameTooltip:SetText(U.KIND_NAME[r.kind] .. " to " .. r.to)
		GameTooltip:AddLine("Rider: " .. r.rider .. "  " .. U.Ratings.ColoredText(r.rider), 1, 1, 1)
		if r.driver then GameTooltip:AddLine(U.KIND_CLASS[r.kind] .. ": " .. r.driver .. "  " .. U.Ratings.ColoredText(r.driver), 1, 1, 1) end
		if r.from and r.from ~= "" then GameTooltip:AddLine("Pick up at: " .. r.from, .8, .8, .8) end
		GameTooltip:AddLine("Price: " .. U.Money(r.price), 1, .82, 0)
		if r.note and r.note ~= "" then GameTooltip:AddLine(r.note, .7, .9, 1, 1) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = row
end
board:EnableMouseWheel(true)
board:SetScript("OnMouseWheel", function() UI.Scroll(-arg1) end)

local upBtn = CreateFrame("Button", "UberBoardUp", board, "UIPanelScrollUpButtonTemplate")
upBtn:SetPoint("TOPRIGHT", board, "TOPRIGHT", -6, -38)
upBtn:SetScript("OnClick", function() UI.Scroll(-1) end)
local downBtn = CreateFrame("Button", "UberBoardDown", board, "UIPanelScrollDownButtonTemplate")
downBtn:SetPoint("BOTTOMRIGHT", board, "BOTTOMRIGHT", -6, 30)
downBtn:SetScript("OnClick", function() UI.Scroll(1) end)

local boardHint = MakeLabel(board, "", 10, -348, "GameFontDisableSmall")
boardHint:SetWidth(340)

function UI.Scroll(d)
	UI.offset = UI.offset + d
	UI.Refresh()
end

local function RowAction(row, r)
	local me = U.Me()
	local R = U.Rides
	row.btn:Hide(); row.btn2:Hide()
	row.btn.armed = nil; row.btn2.armed = nil
	if r.rider == me then
		if r.status == "open" then
			row.btn:SetText("Cancel")
			row.btn:SetScript("OnClick", function() Armed(this, "Cancel", function() R.Cancel(r.id) end) end)
			row.btn:Show()
		else
			row.btn:SetText("End ride")
			row.btn:SetScript("OnClick", function() Armed(this, "End ride", function() R.End(r.id) end) end)
			row.btn:Show()
			if not U.InGroupWith(r.driver) then
				row.btn2:SetText("Invite")
				row.btn2:SetScript("OnClick", function() InviteByName(r.driver) end)
				row.btn2:Show()
			end
		end
	elseif r.driver == me then
		row.btn:SetText("End ride")
		row.btn:SetScript("OnClick", function() Armed(this, "End ride", function() R.End(r.id) end) end)
		row.btn:Show()
		row.btn2:SetText("Let go")
		row.btn2:SetScript("OnClick", function() Armed(this, "Let go", function() R.Release(r.id) end) end)
		row.btn2:Show()
	elseif R.CanDrive(r) then
		if R.claiming[r.id] then
			row.btn:SetText("Waiting")
			row.btn:SetScript("OnClick", nil)
		else
			row.btn:SetText("Claim")
			row.btn:SetScript("OnClick", function() R.Claim(r.id) end)
		end
		row.btn:Show()
	end
end

local function RefreshBoard()
	local filter = U.cdb.filter or "all"
	for i = 1, 3 do
		if filterBtns[i].key == filter then filterBtns[i]:LockHighlight() else filterBtns[i]:UnlockHighlight() end
	end
	local list = U.Rides.List(filter)
	local n = table.getn(list)
	local maxOff = math.max(0, n - ROWS)
	if UI.offset > maxOff then UI.offset = maxOff end
	if UI.offset < 0 then UI.offset = 0 end
	local open = 0
	for i = 1, n do if list[i].status == "open" then open = open + 1 end end
	boardCount:SetText(open .. " open")
	if n == 0 then
		empty:SetText(U.Comm.Connected() and "No rides right now.\nAsk for one on the Ride tab." or "Connecting to the ride channel...")
		empty:Show()
	else
		empty:Hide()
	end
	local me = U.Me()
	for i = 1, ROWS do
		local row = rows[i]
		local r = list[i + UI.offset]
		row.ride = r
		if r then
			row.icon:SetTexture(U.KIND_ICON[r.kind])
			RowAction(row, r)
			local textW = 290
			if row.btn2:IsShown() then textW = 165 elseif row.btn:IsShown() then textW = 228 end
			local rt = U.Ratings.ColoredText(r.rider)
			FitText(row.top, r.rider .. " " .. rt .. "  |cffffffff" .. U.Money(r.price) .. "|r", textW)
			local where = (r.from and r.from ~= "") and (r.from .. " to " .. r.to) or ("to " .. r.to)
			local state
			if r.status == "open" then
				state = U.Ago(time() - (r.posted or time()))
			elseif r.driver == me then
				state = "|cff40ff40yours|r"
			elseif r.rider == me then
				state = "|cff40ff40" .. r.driver .. "|r"
			else
				state = "|cff999999taken|r"
			end
			FitText(row.bottom, where .. " - " .. state, textW)
			local modern = Skin.Modern()
			if r.rider == me or r.driver == me then
				local a = Skin.C.accent
				row.bg:SetVertexColor(a[1], a[2], a[3], modern and .18 or .15)
			elseif modern then
				local c = Skin.C.control
				row.bg:SetVertexColor(c[1], c[2], c[3], r.status ~= "open" and .5 or 1)
			elseif r.status ~= "open" then
				row.bg:SetVertexColor(1, 1, 1, .02)
			else
				row.bg:SetVertexColor(1, 1, 1, .06)
			end
			row:Show()
		else
			row:Hide()
		end
	end
	if UI.offset > 0 then upBtn:Enable() else upBtn:Disable() end
	if UI.offset < maxOff then downBtn:Enable() else downBtn:Disable() end
	local kind = U.MyKind()
	if kind then
		boardHint:SetText("As a " .. string.lower(U.KIND_CLASS[kind]) .. " you can claim " .. string.lower(U.KIND_NAME[kind]) .. " rides.")
	else
		boardHint:SetText("Mages claim portals, warlocks claim summons.")
	end
end

-------------------------------------------------------------------------------
-- Ride (ask for one)
-------------------------------------------------------------------------------
local req = MakePane()
MakeLabel(req, "What do you need?", 14, -12, "GameFontNormal")
local kindBtns = {}
kindBtns.P = MakeButton("UberKindP", req, "Mage portal", 14, -32, 160, function() UI.kind = "P"; UI.Refresh() end)
kindBtns.S = MakeButton("UberKindS", req, "Warlock summon", 182, -32, 160, function() UI.kind = "S"; UI.Refresh() end)

local fromLabel = MakeLabel(req, "You are at", 14, -66)
local fromEdit = MakeEdit("UberFromEdit", req, 20, -82, 240, 40)
MakeButton("UberFromHere", req, "Here", 268, -81, 74, function()
	local zone, sub = GetZoneText() or "", GetSubZoneText() or ""
	fromEdit:SetText((sub ~= "" and sub ~= zone) and (sub .. ", " .. zone) or zone)
end)

local toLabel = MakeLabel(req, "Take me to", 14, -110)
local toEdit = MakeEdit("UberToEdit", req, 20, -126, 322, 40)
local quick = {}
for i = 1, 3 do
	quick[i] = MakeButton("UberQuick" .. i, req, "", 14 + (i - 1) * 110, -150, 106, function()
		toEdit:SetText(this:GetText())
	end)
end

MakeLabel(req, "Your price", 14, -184)
local priceEdit = MakeEdit("UberPriceEdit", req, 20, -200, 100, 16)
MakeLabel(req, "like 2g, 1g 50s or 75s", 132, -205, "GameFontDisableSmall")

MakeLabel(req, "Note (optional)", 14, -230)
local noteEdit = MakeEdit("UberNoteEdit", req, 20, -246, 322, 60)

local postBtn = MakeButton("UberPost", req, "List my ride", 120, -282, 130, nil, true)
postBtn:SetScript("OnClick", function()
	local price = U.ParseMoney(priceEdit:GetText())
	if U.Rides.Post(UI.kind, fromEdit:GetText(), toEdit:GetText(), price, noteEdit:GetText()) then
		toEdit:SetText(""); noteEdit:SetText("")
		UI.tab = "board"
		UI.Refresh()
	end
end)
local reqNote = MakeLabel(req, "", 14, -316, "GameFontDisableSmall")
reqNote:SetWidth(330)

-- when a ride is already listed, this covers the form
local active = CreateFrame("Frame", nil, req)
active:SetAllPoints(req)
active:SetFrameLevel(req:GetFrameLevel() + 5)
active:EnableMouse(true)
active:SetBackdrop(BOX_BACKDROP)
active:SetBackdropColor(0, 0, 0, 1)
active:SetBackdropBorderColor(.4, .4, .4, 1)
Skin.Register("card", active)
local activeIcon = active:CreateTexture(nil, "ARTWORK")
activeIcon:SetWidth(48); activeIcon:SetHeight(48)
activeIcon:SetPoint("TOP", active, "TOP", 0, -24)
local activeTitle = Font(active, "GameFontNormalLarge")
activeTitle:SetPoint("TOP", activeIcon, "BOTTOM", 0, -10)
activeTitle:SetWidth(330)
local activeText = Font(active, "GameFontHighlight")
activeText:SetPoint("TOP", activeTitle, "BOTTOM", 0, -10)
activeText:SetWidth(320)
local activeBtn = MakeButton("UberActiveBtn", active, "", 120, -250, 130, nil, true)
local activeInvite = MakeButton("UberActiveInvite", active, "Invite", 120, -280, 130)

local function RefreshRequest()
	local r = U.Rides.MyRide()
	if r then
		activeIcon:SetTexture(U.KIND_ICON[r.kind])
		activeTitle:SetText(U.KIND_NAME[r.kind] .. " to " .. r.to)
		activeBtn.armed = nil
		if r.status == "open" then
			activeText:SetText("Price " .. U.Money(r.price) .. ".\n\nWaiting for a " .. string.lower(U.KIND_CLASS[r.kind]) .. " to claim it. You can close this window; you will hear when someone does.")
			activeBtn:SetText("Cancel ride")
			activeBtn:SetScript("OnClick", function() Armed(this, "Cancel ride", function() U.Rides.Cancel(r.id) end) end)
			activeInvite:Hide()
		else
			activeText:SetText("Your " .. string.lower(U.KIND_CLASS[r.kind]) .. ": |cffffffff" .. r.driver .. "|r  " .. U.Ratings.ColoredText(r.driver)
				.. "\nPrice " .. U.Money(r.price) .. ", paid so far " .. U.Money(r.paid or 0)
				.. ".\n\nPay them in a trade; UBER notes it. Press End ride when you have arrived (or if it fell through).")
			activeBtn:SetText("End ride")
			activeBtn:SetScript("OnClick", function() Armed(this, "End ride", function() U.Rides.End(r.id) end) end)
			if U.InGroupWith(r.driver) then activeInvite:Hide() else
				activeInvite:SetScript("OnClick", function() InviteByName(r.driver) end)
				activeInvite:Show()
			end
		end
		active:Show()
		return
	end
	active:Hide()
	if UI.kind ~= "P" and UI.kind ~= "S" then UI.kind = "P" end
	for k, b in pairs(kindBtns) do
		if k == UI.kind then b:LockHighlight() else b:UnlockHighlight() end
	end
	if fromEdit:GetText() == "" then
		local zone, sub = GetZoneText() or "", GetSubZoneText() or ""
		fromEdit:SetText((sub ~= "" and sub ~= zone) and (sub .. ", " .. zone) or zone)
	end
	local alliance = UnitFactionGroup("player") ~= "Horde"
	local cities = alliance and { "Stormwind", "Ironforge", "Darnassus" } or { "Orgrimmar", "Undercity", "Thunder Bluff" }
	for i = 1, 3 do
		quick[i]:SetText(cities[i])
		if UI.kind == "P" then quick[i]:Show() else quick[i]:Hide() end
	end
	if UI.kind == "P" then
		fromLabel:SetText("You are at (the mage comes to you)")
		toLabel:SetText("Portal to")
		reqNote:SetText("A mage claims it, you get a party invite and they portal you. Pay them in a trade.")
	else
		fromLabel:SetText("You are at")
		toLabel:SetText("Summon me to")
		reqNote:SetText("A warlock at that spot claims it and summons you; they may need two helpers. Pay them in a trade.")
	end
	if U.Review.Owed() > 0 then
		postBtn:Disable()
		reqNote:SetText("|cffff8040Finish your ride review first.|r")
	else
		postBtn:Enable()
	end
end

-------------------------------------------------------------------------------
-- You
-------------------------------------------------------------------------------
local you = MakePane()
local youScore = Font(you, "GameFontNormalHuge", { keepColor = true })
youScore:SetPoint("TOP", you, "TOP", 0, -18)
local youCount = Font(you, "GameFontHighlightSmall")
youCount:SetPoint("TOP", youScore, "BOTTOM", 0, -6)
youCount:SetWidth(320)
local youOwed = MakeButton("UberReviewNow", you, "Review now", 120, -78, 130, function() U.Review.ShowNext(true) end)
MakeLabel(you, "Your recent rides", 14, -110, "GameFontNormal")
local recentLines = {}
for i = 1, 10 do
	local fs = MakeLabel(you, "", 18, -130 - (i - 1) * 20, "GameFontHighlightSmall")
	fs:SetWidth(330)
	recentLines[i] = fs
end

local function RefreshYou()
	local me = U.Me()
	local score, n = U.Ratings.Get(me)
	local r, g, b = U.Ratings.Color(me)
	youScore:SetText(string.format("%.1f", score))
	youScore:SetTextColor(r, g, b)
	if n == 0 then
		youCount:SetText("No reviews yet. Everyone starts at 3.0.")
	else
		youCount:SetText("from " .. n .. (n == 1 and " player" or " players"))
	end
	if U.Review.Owed() > 0 then youOwed:Show() else youOwed:Hide() end
	local list = U.Rides.Recent(10)
	for i = 1, 10 do
		local ride = list[i]
		if ride then
			local partner = U.Rides.Partner(ride)
			local who = partner and ((ride.rider == me and "with " or "for ") .. partner) or "no driver"
			local st = ride.status
			if st == "done" then st = "|cff40ff40done|r"
			elseif st == "cancelled" then st = "|cff999999cancelled|r"
			elseif not U.Rides.Live(ride) then st = "|cff999999expired|r"
			else st = "|cffffff00" .. st .. "|r" end
			local paid = (ride.paid and ride.paid > 0) and (", paid " .. U.Money(ride.paid)) or ""
			FitText(recentLines[i], U.KIND_NAME[ride.kind] .. " to " .. ride.to .. " " .. who .. " - " .. st .. paid, 330)
		elseif i == 1 then
			recentLines[i]:SetText("|cff999999Nothing yet.|r")
		else
			recentLines[i]:SetText("")
		end
	end
end

-------------------------------------------------------------------------------
-- Settings
-------------------------------------------------------------------------------
local settings = MakePane()
MakeLabel(settings, "Look", 14, -14, "GameFontNormal")
local lookDrop = CreateFrame("Frame", "UberLookDrop", settings, "UIDropDownMenuTemplate")
lookDrop:SetPoint("TOPLEFT", settings, "TOPLEFT", 70, -6)
Skin.Register("drop", lookDrop)
local LOOKS = { { "classic", "Classic" }, { "modern", "Modern" } }
local function LookName(v)
	for i = 1, 2 do if LOOKS[i][1] == v then return LOOKS[i][2] end end
	return "Classic"
end
local function LookInit()
	for i = 1, 2 do
		local info = {}
		info.text = LOOKS[i][2]
		info.value = LOOKS[i][1]
		info.checked = (Skin.Mode() == LOOKS[i][1])
		info.func = function()
			local v = this.value
			UIDropDownMenu_SetSelectedValue(lookDrop, v)
			UIDropDownMenu_SetText(LookName(v), lookDrop)
			Skin.Set(v)
		end
		UIDropDownMenu_AddButton(info)
	end
end

local SY = -40   -- everything else sits under the Look row
MakeLabel(settings, "Drivers", 14, SY - 12, "GameFontNormal")
local cAlerts = MakeCheck("UberOptAlerts", settings, "Tell me about new fares I can take", 14, SY - 30, function(v) U.cdb.alerts = v end)
local cSound = MakeCheck("UberOptSound", settings, "Play a sound with it", 14, SY - 54, function(v) U.cdb.alertSound = v end)
MakeLabel(settings, "Riders", 14, SY - 90, "GameFontNormal")
local cInvite = MakeCheck("UberOptInvite", settings, "Invite my driver as soon as they claim", 14, SY - 108, function(v) U.cdb.autoInvite = v end)
MakeLabel(settings, "Everyone", 14, SY - 144, "GameFontNormal")
local cTip = MakeCheck("UberOptTooltip", settings, "Show UBER ratings on player tooltips", 14, SY - 162, function(v) U.cdb.tooltip = v end)
local cMini = MakeCheck("UberOptMinimap", settings, "Show the minimap button", 14, SY - 186, function(v)
	U.cdb.minimapHidden = not v
	if U.UpdateMinimapButton then U.UpdateMinimapButton() end
end)
MakeLabel(settings, "Ride channel", 14, SY - 222, "GameFontNormal")
local chanText = MakeLabel(settings, "", 18, SY - 242, "GameFontHighlightSmall")
chanText:SetWidth(330)
MakeButton("UberRejoin", settings, "Rejoin channel", 14, SY - 262, 130, function() U.Comm.Rejoin() end)
local about = MakeLabel(settings, "", 14, SY - 296, "GameFontDisableSmall")
about:SetWidth(330)
about:SetText("UBER " .. U.VERSION .. ". Rides and reviews are shared between players running UBER on your faction.")

local lookReady = false
local function RefreshSettings()
	if not lookReady then
		lookReady = true
		UIDropDownMenu_Initialize(lookDrop, LookInit)
		UIDropDownMenu_SetWidth(110, lookDrop)
	end
	UIDropDownMenu_SetSelectedValue(lookDrop, Skin.Mode())
	UIDropDownMenu_SetText(LookName(Skin.Mode()), lookDrop)
	cAlerts:SetChecked(U.cdb.alerts)
	cSound:SetChecked(U.cdb.alertSound)
	cInvite:SetChecked(U.cdb.autoInvite)
	cTip:SetChecked(U.cdb.tooltip)
	cMini:SetChecked(not U.cdb.minimapHidden)
	chanText:SetText("Channel " .. U.Comm.CHANNEL .. ": " .. U.Comm.StatusText())
end

-------------------------------------------------------------------------------
-- Side tabs, spellbook style
-------------------------------------------------------------------------------
local panes = { board = board, request = req, you = you, settings = settings }
local tabs = {}
for i = 1, table.getn(TABS) do
	local info = TABS[i]
	local t = CreateFrame("CheckButton", "UberTab" .. i, Config)
	t:SetWidth(32); t:SetHeight(32)
	t:SetPoint("TOPLEFT", Config, "TOPLEFT", W - 4, -48 - (i - 1) * 44)
	local bg = t:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
	bg:SetWidth(64); bg:SetHeight(64)
	bg:SetPoint("TOPLEFT", t, "TOPLEFT", -3, 11)
	t:SetNormalTexture(info.icon)
	t:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
	local ct = t:GetCheckedTexture()
	if ct and ct.SetBlendMode then ct:SetBlendMode("ADD") end
	t.key = info.key
	t.tip = info.tip
	t:SetScript("OnClick", function()
		UI.tab = this.key
		UI.Refresh()
	end)
	t:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
		GameTooltip:SetText(this.tip)
		GameTooltip:Show()
	end)
	t:SetScript("OnLeave", function() GameTooltip:Hide() end)
	tabs[i] = t
end

-- the modern look's tabs (a row of chips across the top) and its close x.
-- Only made when the modern look is on.
local chips = {}
local CHIP_NAMES = { board = "Board", request = "Ride", you = "You", settings = "Settings" }
local function BuildModernHeader()
	for i = 1, table.getn(TABS) do
		local key = TABS[i].key
		local c = MakeButton("UberChip" .. i, Config, CHIP_NAMES[key], 14 + (i - 1) * 94, -72, 90, function()
			UI.tab = this.key
			UI.Refresh()
		end)
		c:SetHeight(24)
		c.key = key
		chips[i] = c
	end
	local x = CreateFrame("Button", "UberFrameCloseX", Config)
	x:SetWidth(22); x:SetHeight(22)
	x:SetPoint("TOPRIGHT", Config, "TOPRIGHT", -8, -8)
	x.text = x:CreateFontString(nil, "OVERLAY")
	x.text:SetFont("Fonts\\FRIZQT__.TTF", 15)
	x.text:SetPoint("CENTER", x, "CENTER", 0, 1)
	x.text:SetText("x")
	local c = Skin.C.LABEL
	x.text:SetTextColor(c[1], c[2], c[3])
	x:SetScript("OnEnter", function() this.text:SetTextColor(1, 1, 1) end)
	x:SetScript("OnLeave", function() local l = Skin.C.LABEL; this.text:SetTextColor(l[1], l[2], l[3]) end)
	x:SetScript("OnClick", function() Config:Hide() end)
end

-- place the header for the chosen look (once, at login)
function UI.Layout()
	if Skin.Modern() then
		BuildModernHeader()
		logoFrame:SetWidth(48); logoFrame:SetHeight(48)
		logoFrame:SetPoint("TOPLEFT", Config, "TOPLEFT", 12, -12)
		title:SetPoint("TOPLEFT", Config, "TOPLEFT", 68, -16)
		title:SetWidth(120); title:SetJustifyH("LEFT")
		title:SetFont("Fonts\\FRIZQT__.TTF", 20)
		byline:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
		byline:SetWidth(120); byline:SetJustifyH("LEFT")
		local c = Skin.C.LABEL
		byline:SetTextColor(c[1], c[2], c[3])
		statusLine:SetPoint("TOPRIGHT", Config, "TOPRIGHT", -36, -18)
		statusLine:SetWidth(190); statusLine:SetJustifyH("RIGHT")
		subLine:SetPoint("TOPRIGHT", statusLine, "BOTTOMRIGHT", 0, -6)
		subLine:SetWidth(190); subLine:SetJustifyH("RIGHT")
		close:Hide()
		for i = 1, table.getn(tabs) do tabs[i]:Hide() end
	else
		logoFrame:SetWidth(80); logoFrame:SetHeight(80)
		logoFrame:SetPoint("TOPLEFT", Config, "TOPLEFT", -14, 14)
		title:SetPoint("TOP", Config, "TOP", 16, -18)
		title:SetWidth(280); title:SetJustifyH("CENTER")
		byline:SetPoint("TOP", title, "BOTTOM", 0, -2)
		byline:SetWidth(200); byline:SetJustifyH("CENTER")
		statusLine:SetPoint("TOP", byline, "BOTTOM", 0, -4)
		statusLine:SetWidth(W - 110); statusLine:SetJustifyH("CENTER")
		subLine:SetPoint("TOP", statusLine, "BOTTOM", 0, -4)
		subLine:SetWidth(W - 110); subLine:SetJustifyH("CENTER")
	end
end


-------------------------------------------------------------------------------
-- Scale grip (bottom-right corner): drag to scale, right-click to reset
-------------------------------------------------------------------------------
local function SetWindowScale(s, absLeft, absTop)
	if s < MIN_SCALE then s = MIN_SCALE end
	if s > MAX_SCALE then s = MAX_SCALE end
	s = math.floor(s * 100 + .5) / 100
	if not absLeft then
		local eff = Config:GetEffectiveScale()
		absLeft = Config:GetLeft() * eff
		absTop = Config:GetTop() * eff
	end
	Config:SetScale(s)
	local eff = Config:GetEffectiveScale()
	Config:ClearAllPoints()
	Config:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", absLeft / eff, absTop / eff)
	if U.cdb then U.cdb.scale = s end
end

local grip = CreateFrame("Button", "UberScaleGrip", Config)
grip:SetWidth(16); grip:SetHeight(16)
grip:SetPoint("BOTTOMRIGHT", Config, "BOTTOMRIGHT", -10, 10)
grip:SetFrameLevel(Config:GetFrameLevel() + 10)
grip:EnableMouse(true)
grip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
grip:SetNormalTexture(U.MEDIA .. "SizeGrabber-Up")
grip:SetPushedTexture(U.MEDIA .. "SizeGrabber-Down")
grip:SetHighlightTexture(U.MEDIA .. "SizeGrabber-Highlight")
grip:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText("Drag to resize")
	GameTooltip:AddLine("Right-click to reset", 1, 1, 1)
	GameTooltip:Show()
end)
grip:SetScript("OnLeave", function()
	if not this.sizing then GameTooltip:Hide() end
end)
grip:SetScript("OnMouseDown", function()
	if arg1 == "LeftButton" then
		local eff = Config:GetEffectiveScale()
		this.left = Config:GetLeft() * eff
		this.top = Config:GetTop() * eff
		this.sizing = true
		this:SetButtonState("PUSHED", 1)
	elseif arg1 == "RightButton" then
		SetWindowScale(1)
	end
end)
grip:SetScript("OnMouseUp", function()
	if this.sizing then
		this.sizing = false
		this:SetButtonState("NORMAL")
		GameTooltip:Hide()
	end
end)
grip:SetScript("OnUpdate", function()
	if not this.sizing then return end
	local cx, cy = GetCursorPosition()
	local wantEff = ((cx - this.left) / W + (this.top - cy) / H) / 2
	SetWindowScale(wantEff / UIParent:GetEffectiveScale(), this.left, this.top)
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText("Scale: " .. math.floor((U.cdb.scale or 1) * 100 + .5) .. "%")
	GameTooltip:Show()
end)

U.On("PLAYER_LOGIN", function()
	if U.cdb and U.cdb.scale and U.cdb.scale ~= 1 then Config:SetScale(U.cdb.scale) end
end)

-------------------------------------------------------------------------------
-- Refresh and public functions
-------------------------------------------------------------------------------
function UI.Refresh()
	if not Config:IsShown() or not U.cdb then return end
	for key, pane in pairs(panes) do
		if key == UI.tab then pane:Show() else pane:Hide() end
	end
	for i = 1, table.getn(tabs) do tabs[i]:SetChecked(tabs[i].key == UI.tab) end
	for i = 1, table.getn(chips) do
		if chips[i].key == UI.tab then chips[i]:LockHighlight() else chips[i]:UnlockHighlight() end
	end
	if U.Comm.Connected() then
		statusLine:SetText("|cff40ff40Connected|r")
	else
		statusLine:SetText("|cffffff00Connecting to the ride channel...|r")
	end
	subLine:SetText("Your rating: " .. U.Ratings.ColoredText(U.Me()))
	if UI.tab == "board" then RefreshBoard()
	elseif UI.tab == "request" then RefreshRequest()
	elseif UI.tab == "you" then RefreshYou()
	elseif UI.tab == "settings" then RefreshSettings() end
end

function UI.Toggle()
	if Config:IsShown() then Config:Hide() else UI.Show() end
end

function UI.Show(tab)
	if tab then UI.tab = tab end
	if UI.tab == "board" and not tab and U.Rides.MyRide() then UI.tab = "request" end
	Config:Show()
	UI.Refresh()
end

Config:SetScript("OnShow", function() PlaySound("igCharacterInfoOpen") end)
Config:SetScript("OnHide", function() PlaySound("igCharacterInfoClose") end)

U.Listen("RIDES", UI.Refresh)
U.Listen("RATINGS", UI.Refresh)
U.Listen("PENDING", UI.Refresh)
U.Listen("CHANNEL", UI.Refresh)
-- ages on the board tick over
U.Every(20, UI.Refresh)

end)
