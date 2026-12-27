-------------------------------------------------------------------------------
-- UBER skins. "classic" is the game's own look (dialog border, gold buttons,
-- spellbook tabs). "modern" is flat: dark slate panels with a thin edge, soft
-- white text, muted blue labels and one mage-blue accent. Plain textures only.
--
-- Widgets are made the classic way and registered here. The look is read once
-- at login: in classic nothing more happens (no extra textures, no hooks); in
-- modern each registered widget is repainted once. Changing the look asks for
-- a /reload, which keeps the addon as light as possible.
-------------------------------------------------------------------------------
local U = UBER
local Skin = {}
U.Skin = Skin

U.Try("Skin.lua", function()

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = "Fonts\\FRIZQT__.TTF"

Skin.C = {
	bg      = { .045, .058, .078, .97 },
	card    = { .075, .093, .122, 1 },
	control = { .110, .135, .172, 1 },
	hover   = { .150, .183, .230, 1 },
	edge    = { 1, 1, 1, .09 },
	accent  = { .25, .70, .95, 1 },     -- mage blue
	accentHi = { .42, .80, 1, 1 },
	TITLE   = { 1, 1, 1 },
	TEXT    = { .93, .95, .97 },
	LABEL   = { .60, .71, .80 },
	OFF     = { .45, .51, .58 },
}
local C = Skin.C

-- classic font template -> modern size and color
local FONTS = {
	GameFontNormalHuge     = { 26, "TITLE" },
	GameFontNormalLarge    = { 16, "TITLE" },
	GameFontNormal         = { 13, "TEXT" },
	GameFontHighlight      = { 13, "TEXT" },
	GameFontNormalSmall    = { 11, "LABEL" },
	GameFontHighlightSmall = { 11, "TEXT" },
	GameFontDisable        = { 13, "OFF" },
	GameFontDisableSmall   = { 10, "OFF" },
}

local FLAT = {
	bgFile = WHITE, edgeFile = WHITE, tile = false, edgeSize = 1,
	insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

function Skin.Mode()
	if U.cdb and U.cdb.skin == "classic" then return "classic" end
	return "modern"
end
function Skin.Modern() return Skin.Mode() == "modern" end

local items = {}       -- widgets waiting for login; dropped once painted
local ready = false

-- kind: window | inset | card | button | edit | check | label | drop
function Skin.Register(kind, obj, opt)
	if not obj then return obj end
	local e = { kind = kind, obj = obj, opt = opt or {} }
	if ready then
		if Skin.Modern() then Skin.Apply(e) end
	else
		table.insert(items, e)
	end
	return obj
end

local function Tex(parent, layer, color)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetTexture(WHITE)
	if color then t:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
	return t
end
Skin.Tex = Tex

-------------------------------------------------------------------------------
-- Frames
-------------------------------------------------------------------------------
local function PaintFrame(f, kind)
	do
		f:SetBackdrop(FLAT)
		local c = (kind == "window") and C.bg or C.card
		f:SetBackdropColor(c[1], c[2], c[3], c[4])
		f:SetBackdropBorderColor(C.edge[1], C.edge[2], C.edge[3], C.edge[4])
		if kind == "window" then
			if not f.uberBand then
				f.uberBand = Tex(f, "OVERLAY", C.accent)
				f.uberBand:SetHeight(2)
				f.uberBand:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
				f.uberBand:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
				f.uberShadow = CreateFrame("Frame", nil, f)
				f.uberShadow:SetPoint("TOPLEFT", f, "TOPLEFT", -5, 5)
				f.uberShadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 5, -5)
				f.uberShadow:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
				local sh = Tex(f.uberShadow, "BACKGROUND", { 0, 0, 0, .4 })
				sh:SetAllPoints(f.uberShadow)
			end
			f.uberBand:Show(); f.uberShadow:Show()
		end
	end
end

-------------------------------------------------------------------------------
-- Buttons (UIPanelButtonTemplate). Modern hides the gold art and draws a flat
-- box; opt.primary fills it with the accent.
-------------------------------------------------------------------------------
local function ArtAlpha(b, a)
	local list = { b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture(), b:GetHighlightTexture() }
	for i = 1, 4 do if list[i] then list[i]:SetAlpha(a) end end
end

function Skin.PaintButton(b)
	if not b.uberBg then return end
	local enabled = not b.IsEnabled or b:IsEnabled() == 1 or b:IsEnabled() == true
	local bg, edge
	if not enabled then
		bg, edge = C.control, C.edge
	elseif b.uberOpt.primary then
		bg = b.uberOver and C.accentHi or C.accent
		edge = C.accentHi
	elseif b.uberActive then
		bg = { C.accent[1] * .4, C.accent[2] * .4, C.accent[3] * .4, 1 }
		edge = C.accent
	else
		bg = b.uberOver and C.hover or C.control
		edge = b.uberOver and C.accent or C.edge
	end
	b.uberBg:SetVertexColor(bg[1], bg[2], bg[3], bg[4] or 1)
	b.uberEdge:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
end

function Skin.PrepButton(b, opt)
	b.uberOpt = opt
	b.uberBg = Tex(b, "BACKGROUND", C.control)
	b.uberBg:SetAllPoints(b)
	ArtAlpha(b, 0)
	b.uberEdge = CreateFrame("Frame", nil, b)
	b.uberEdge:SetAllPoints(b)
	b.uberEdge:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
	-- keep the paint in step with hover, enabled and "selected"
	local oe, ol = b:GetScript("OnEnter"), b:GetScript("OnLeave")
	b:SetScript("OnEnter", function() this.uberOver = true; Skin.PaintButton(this); if oe then oe() end end)
	b:SetScript("OnLeave", function() this.uberOver = nil; Skin.PaintButton(this); if ol then ol() end end)
	local en, dis, lock, unlock = b.Enable, b.Disable, b.LockHighlight, b.UnlockHighlight
	b.Enable = function(self) en(self); Skin.PaintButton(self) end
	b.Disable = function(self) dis(self); Skin.PaintButton(self) end
	b.LockHighlight = function(self) lock(self); self.uberActive = true; Skin.PaintButton(self) end
	b.UnlockHighlight = function(self) unlock(self); self.uberActive = nil; Skin.PaintButton(self) end
end

local function FontButton(b)
	local fs = b:GetFontString()
	if fs then fs:SetFont(FONT, 11) end
	if b.uberOpt.primary then
		b:SetTextColor(1, 1, 1)
	else
		b:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
	end
	if b.SetHighlightTextColor then b:SetHighlightTextColor(1, 1, 1) end
	if b.SetDisabledTextColor then b:SetDisabledTextColor(C.OFF[1], C.OFF[2], C.OFF[3]) end
end

-------------------------------------------------------------------------------
-- Edit boxes (InputBoxTemplate)
-------------------------------------------------------------------------------
local function PaintEdit(e)
	local name = e:GetName()
	local parts = name and { getglobal(name .. "Left"), getglobal(name .. "Middle"), getglobal(name .. "Right") } or {}
	for i = 1, 3 do if parts[i] then parts[i]:SetAlpha(0) end end
	local box = CreateFrame("Frame", nil, e)
	box:SetPoint("TOPLEFT", e, "TOPLEFT", -6, 2)
	box:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", 2, -2)
	box:SetFrameLevel(math.max(0, e:GetFrameLevel() - 1))
	box:SetBackdrop(FLAT)
	box:SetBackdropColor(C.control[1], C.control[2], C.control[3], 1)
	box:SetBackdropBorderColor(C.edge[1], C.edge[2], C.edge[3], C.edge[4])
	e:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
end

-------------------------------------------------------------------------------
-- Check buttons (UICheckButtonTemplate)
-------------------------------------------------------------------------------
local function PaintCheck(c)
	local label = c:GetName() and getglobal(c:GetName() .. "Text")
	do
		c:SetNormalTexture(WHITE)
		c:SetPushedTexture(WHITE)
		c:SetHighlightTexture(WHITE)
		c:SetCheckedTexture(WHITE)
		local n, p, h, k = c:GetNormalTexture(), c:GetPushedTexture(), c:GetHighlightTexture(), c:GetCheckedTexture()
		local function box(t, inset)
			if not t then return end
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", c, "TOPLEFT", inset, -inset)
			t:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -inset, inset)
			t:SetTexCoord(0, 1, 0, 1)
		end
		box(n, 5); box(p, 5); box(h, 5); box(k, 8)
		if n then n:SetVertexColor(C.control[1], C.control[2], C.control[3], 1) end
		if p then p:SetVertexColor(C.hover[1], C.hover[2], C.hover[3], 1) end
		if h then h:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], .25) end
		if k then k:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end
		local edge = CreateFrame("Frame", nil, c)
		edge:SetPoint("TOPLEFT", c, "TOPLEFT", 4, -4)
		edge:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -4, 4)
		edge:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
		edge:SetBackdropBorderColor(C.LABEL[1], C.LABEL[2], C.LABEL[3], .6)
		if label then
			label:SetFont(FONT, 11)
			label:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
		end
	end
end

-------------------------------------------------------------------------------
-- Labels
-------------------------------------------------------------------------------
local function PaintLabel(fs, opt)
	local m = FONTS[opt.font or "GameFontNormalSmall"] or { 12, "TEXT" }
	fs:SetFont(FONT, opt.size or m[1])
	if not opt.keepColor then
		local c = C[opt.color or m[2]]
		fs:SetTextColor(c[1], c[2], c[3])
	end
end

-------------------------------------------------------------------------------
-- Drop-down menus (UIDropDownMenuTemplate)
-------------------------------------------------------------------------------
local function PaintDrop(d)
	local name = d:GetName()
	local parts = { getglobal(name .. "Left"), getglobal(name .. "Middle"), getglobal(name .. "Right") }
	for i = 1, 3 do if parts[i] then parts[i]:SetAlpha(0) end end
	local box = CreateFrame("Frame", nil, d)
	box:SetPoint("TOPLEFT", d, "TOPLEFT", 18, -2)
	box:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -16, 6)
	box:SetFrameLevel(math.max(0, d:GetFrameLevel() - 1))
	box:SetBackdrop(FLAT)
	box:SetBackdropColor(C.control[1], C.control[2], C.control[3], 1)
	box:SetBackdropBorderColor(C.edge[1], C.edge[2], C.edge[3], C.edge[4])
	local text = getglobal(name .. "Text")
	if text then text:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3]) end
end

-------------------------------------------------------------------------------
-- paints one widget in the modern look (never called in classic)
function Skin.Apply(e)
	local o = e.obj
	if e.kind == "window" or e.kind == "inset" or e.kind == "card" then
		PaintFrame(o, e.kind)
	elseif e.kind == "button" then
		Skin.PrepButton(o, e.opt)
		FontButton(o)
		Skin.PaintButton(o)
	elseif e.kind == "edit" then
		PaintEdit(o)
	elseif e.kind == "check" then
		PaintCheck(o)
	elseif e.kind == "label" then
		PaintLabel(o, e.opt)
	elseif e.kind == "drop" then
		PaintDrop(o)
	end
end

-- the look is settled once, at login
U.On("PLAYER_LOGIN", function()
	ready = true
	if Skin.Modern() then
		for i = 1, table.getn(items) do
			local ok, err = pcall(Skin.Apply, items[i])
			if not ok and U.debug then U.Print("|cffff5555skin|r " .. tostring(err)) end
		end
	end
	items = nil
	if U.UI and U.UI.Layout then U.UI.Layout() end
end)

-- a new look takes effect after a reload
StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs["UBER_RELOAD"] = {
	text = "UBER's new look takes effect after a reload. Reload now?",
	button1 = "Reload now",
	button2 = "Later",
	OnAccept = function() ReloadUI() end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

function Skin.Set(mode)
	if mode ~= "modern" then mode = "classic" end
	U.cdb.skinPicked = true
	if U.cdb.skin == mode then return end
	U.cdb.skin = mode
	U.Print("look set to " .. mode .. ". Type /reload to apply it.")
	StaticPopup_Show("UBER_RELOAD")
end



end)
