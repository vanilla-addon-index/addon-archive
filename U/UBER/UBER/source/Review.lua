-------------------------------------------------------------------------------
-- UBER review pop-up. When a ride ends, both sides must review the other
-- before they can list or claim another ride. The pop-up has no close button,
-- Escape does not close it, and it comes back after combat and at every login
-- until it is filled in.
-------------------------------------------------------------------------------
local U = UBER
local Review = {}
U.Review = Review

U.Try("Review.lua", function()

local STAR_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local WORDS = { "Terrible", "Poor", "Okay", "Good", "Great" }
local W, H = 360, 230

local function Pending() return U.cdb.pending end

function Review.Owed()
	if not U.cdb then return 0 end
	return table.getn(Pending())
end

-- r: the ride. target: the other person. role: what they were ("rider" or "driver").
function Review.Queue(r, target, role)
	if not r or not target or U.cdb.reviewed[r.id] then return end
	local list = Pending()
	for i = 1, table.getn(list) do
		if list[i].id == r.id then return end
	end
	table.insert(list, {
		id = r.id, target = target, role = role, kind = r.kind,
		from = r.from, to = r.to, price = r.price, paid = r.paid or 0,
		arrived = r.arrived, at = time(),
	})
	U.Fire("PENDING")
	U.After(1.5, function() Review.ShowNext() end)
end

function Review.PaidChanged(r)
	local list = Pending()
	for i = 1, table.getn(list) do
		if list[i].id == r.id then list[i].paid = r.paid or 0 end
	end
	if Review.frame and Review.frame:IsShown() then Review.Fill() end
end

-------------------------------------------------------------------------------
-- The pop-up
-------------------------------------------------------------------------------
local f, stars = nil, {}
local chosen, hover = 0, 0
local paidAnswer = nil   -- the driver's answer: true, false, or nil (not yet)
local asksPaid = false

local function PaintStars()
	local n = hover > 0 and hover or chosen
	for i = 1, 5 do
		if i <= n then
			stars[i].tex:SetVertexColor(1, 1, 1)
			stars[i].tex:SetAlpha(1)
		else
			stars[i].tex:SetVertexColor(.35, .35, .35)
			stars[i].tex:SetAlpha(.7)
		end
	end
	if n > 0 then f.word:SetText(WORDS[n]) else f.word:SetText("Pick 1 to 5 stars") end
	if f.payYes then
		if paidAnswer == true then f.payYes:LockHighlight() else f.payYes:UnlockHighlight() end
		if paidAnswer == false then f.payNo:LockHighlight() else f.payNo:UnlockHighlight() end
	end
	if chosen > 0 and (not asksPaid or paidAnswer ~= nil) then f.submit:Enable() else f.submit:Disable() end
end

local function Build()
	f = CreateFrame("Frame", "UberReviewFrame", UIParent)
	f:Hide()
	f:SetWidth(W); f:SetHeight(H)
	f:SetPoint("TOP", UIParent, "TOP", 0, -140)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function() this:StartMoving() end)
	f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
	f:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	f:SetBackdropColor(0, 0, 0, .95)
	U.Skin.Register("window", f)
	Review.frame = f

	local logo = f:CreateTexture(nil, "ARTWORK")
	logo:SetWidth(56); logo:SetHeight(56)
	logo:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -14)
	logo:SetTexture(U.MEDIA .. "Logo")

	local title = U.Skin.Register("label", f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge"), { font = "GameFontNormalLarge" })
	title:SetPoint("TOPLEFT", f, "TOPLEFT", 78, -20)
	title:SetText("Rate your ride")

	f.what = U.Skin.Register("label", f:CreateFontString(nil, "ARTWORK", "GameFontHighlight"), { font = "GameFontHighlight" })
	f.what:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	f.what:SetWidth(W - 100); f.what:SetJustifyH("LEFT")

	f.who = U.Skin.Register("label", f:CreateFontString(nil, "ARTWORK", "GameFontNormal"), { font = "GameFontNormal" })
	f.who:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -80)
	f.who:SetWidth(W - 44); f.who:SetJustifyH("LEFT")

	f.paid = U.Skin.Register("label", f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall"), { font = "GameFontHighlightSmall" })
	f.paid:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -4)
	f.paid:SetWidth(W - 44); f.paid:SetJustifyH("LEFT")

	-- five stars
	for i = 1, 5 do
		local b = CreateFrame("Button", "UberReviewStar" .. i, f)
		b:SetWidth(36); b:SetHeight(36)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", 70 + (i - 1) * 44, -122)
		local t = b:CreateTexture(nil, "ARTWORK")
		t:SetAllPoints(b)
		t:SetTexture(STAR_TEX)
		t:SetTexCoord(0, .25, 0, .25)
		b.tex = t
		b.n = i
		b:SetScript("OnEnter", function() hover = this.n; PaintStars() end)
		b:SetScript("OnLeave", function() hover = 0; PaintStars() end)
		b:SetScript("OnClick", function() chosen = this.n; PaintStars() end)
		stars[i] = b
	end
	f.word = U.Skin.Register("label", f:CreateFontString(nil, "ARTWORK", "GameFontNormal"), { font = "GameFontNormal" })
	f.word:SetPoint("TOP", f, "TOP", 0, -164)

	-- drivers only: was the rider's payment made in full?
	f.payQ = U.Skin.Register("label", f:CreateFontString(nil, "ARTWORK", "GameFontNormal"), { font = "GameFontNormal" })
	f.payQ:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -194)
	f.payQ:SetText("Was payment made in full?")
	local function PayButton(name, label, x, answer)
		local b = CreateFrame("Button", name, f, "UIPanelButtonTemplate")
		b:SetWidth(60); b:SetHeight(22)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -190)
		b:SetText(label)
		b:SetScript("OnClick", function() paidAnswer = answer; PaintStars() end)
		U.Skin.Register("button", b)
		return b
	end
	f.payYes = PayButton("UberReviewPaidYes", "Yes", 206, true)
	f.payNo = PayButton("UberReviewPaidNo", "No", 272, false)

	f.more = U.Skin.Register("label", f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall"), { font = "GameFontDisableSmall" })
	f.more:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 22, 22)
	f.more:SetWidth(200); f.more:SetJustifyH("LEFT")

	f.submit = CreateFrame("Button", "UberReviewSubmit", f, "UIPanelButtonTemplate")
	f.submit:SetWidth(110); f.submit:SetHeight(24)
	f.submit:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 18)
	f.submit:SetText("Submit")
	f.submit:SetScript("OnClick", function() Review.Submit() end)
	U.Skin.Register("button", f.submit, { primary = true })
end

function Review.Fill()
	local e = Pending()[1]
	if not e then return end
	local kindName = U.KIND_NAME[e.kind] or "Ride"
	f.what:SetText(kindName .. " to " .. (e.to or "?") .. " with |cffffffff" .. e.target .. "|r")
	f.who:SetText("Rate your experience with this " .. ((e.role == "driver") and "driver" or "rider") .. ".")
	local paid, price = e.paid or 0, e.price or 0
	local line = (e.arrived and "|cff40ff40Arrived.|r " or "") .. "Price " .. U.Money(price) .. ". "
	if paid <= 0 then
		line = line .. "|cff999999UBER saw no gold traded.|r"
	elseif paid >= price then
		line = line .. "|cff40ff40UBER saw " .. U.Money(paid) .. " traded.|r"
	else
		line = line .. "|cffffaa33UBER saw only " .. U.Money(paid) .. " traded.|r"
	end
	f.paid:SetText(line)
	local more = table.getn(Pending()) - 1
	if more > 0 then
		f.more:SetText(more .. " more after this one")
	else
		f.more:SetText("Reviews keep every rider and driver honest.")
	end
	-- the payment question is for drivers reviewing their rider
	asksPaid = (e.role == "rider")
	if asksPaid then
		f:SetHeight(H + 34)
		f.payQ:Show(); f.payYes:Show(); f.payNo:Show()
	else
		f:SetHeight(H)
		f.payQ:Hide(); f.payYes:Hide(); f.payNo:Hide()
	end
	chosen, hover, paidAnswer = 0, 0, nil
	PaintStars()
end

function Review.ShowNext(force)
	if not U.cdb or Review.Owed() == 0 then
		if f then f:Hide() end
		return
	end
	if U.InCombat() and not force then return end
	if not f then Build() end
	if f:IsShown() then return end
	Review.Fill()
	f:Show()
	PlaySound("igMainMenuOpen")
end

function Review.Submit()
	local e = Pending()[1]
	if not e or chosen < 1 then return end
	if e.role == "rider" and paidAnswer == nil then return end
	local paid = nil
	if e.role == "rider" then paid = paidAnswer end
	local trade = (e.price or 0) > 0 and (e.paid or 0) >= e.price
	U.Ratings.Submit(e.id, e.target, chosen, e.role, paid, trade)
	U.cdb.reviewed[e.id] = time()
	table.remove(Pending(), 1)
	U.Print("thanks, your review of " .. e.target .. " is in.")
	f:Hide()
	U.Fire("PENDING")
	U.After(.5, function() Review.ShowNext() end)
end

-- stay out of the way in combat, come back right after
U.On("PLAYER_REGEN_DISABLED", function()
	if f and f:IsShown() then f:Hide() end
end)
U.On("PLAYER_REGEN_ENABLED", function()
	U.After(1, function() Review.ShowNext() end)
end)

-- comes back at login, and if anything hid it
U.On("PLAYER_ENTERING_WORLD", function()
	U.After(8, function() Review.ShowNext() end)
end)
U.Every(5, function()
	if Review.Owed() > 0 and not (f and f:IsShown()) and not U.InCombat() and not UnitIsDeadOrGhost("player") then
		Review.ShowNext()
	end
end)

-- forget old "already reviewed" marks
U.Listen("LOADED", function()
	local now = time()
	for id, t in pairs(U.cdb.reviewed) do
		if now - t > 60 * 86400 then U.cdb.reviewed[id] = nil end
	end
end)

end)
