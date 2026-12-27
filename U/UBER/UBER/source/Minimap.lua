-------------------------------------------------------------------------------
-- UBER minimap button. Left-click opens the window; right-click and drag
-- moves it around the minimap.
-------------------------------------------------------------------------------
local U = UBER

U.Try("Minimap.lua", function()

local button = CreateFrame("Button", "UberMinimapButton", Minimap)
button:SetWidth(31); button:SetHeight(31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetWidth(30); icon:SetHeight(30)
icon:SetPoint("CENTER", button, "CENTER", 0, 0)
icon:SetTexture(U.MEDIA .. "Logo")

-- a small count of open fares this character can take
local badge = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
badge:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)

function U.UpdateMinimapButton()
	local cdb = U.cdb or {}
	local angle = math.rad(cdb.minimapPos or 200)
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * 80, math.sin(angle) * 80)
	if cdb.minimapHidden then button:Hide() else button:Show() end
end

local function OpenFares()
	local kind = U.MyKind()
	if not kind or not U.Rides or not U.db then return 0 end
	local n = 0
	local list = U.Rides.List(kind)
	for i = 1, table.getn(list) do
		if U.Rides.CanDrive(list[i]) then n = n + 1 end
	end
	return n
end

local function UpdateBadge()
	local n = OpenFares()
	if n > 0 then badge:SetText("|cff40ff40" .. n .. "|r") else badge:SetText("") end
end
U.Listen("RIDES", UpdateBadge)
U.Every(30, UpdateBadge)

button:RegisterForClicks("LeftButtonUp")
button:SetScript("OnClick", function() U.UI.Toggle() end)

button:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_LEFT")
	GameTooltip:SetText("UBER")
	if U.db then
		GameTooltip:AddLine("Your rating: " .. U.Ratings.ColoredText(U.Me()), 1, 1, 1)
		local r = U.Rides.MyRide()
		if r then
			GameTooltip:AddLine("Your ride: " .. U.KIND_NAME[r.kind] .. " to " .. r.to .. (r.driver and (", " .. r.driver) or ", waiting"), .6, .9, 1)
		end
		local n = OpenFares()
		if n > 0 then GameTooltip:AddLine(n .. " open " .. (n == 1 and "fare" or "fares") .. " you can take", .25, 1, .25) end
		if U.Review.Owed() > 0 then GameTooltip:AddLine("Review owed", 1, .5, .25) end
		if not U.Comm.Connected() then GameTooltip:AddLine("Connecting to the ride channel...", 1, 1, 0) end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click to open", .6, .6, .6)
	GameTooltip:AddLine("Right-click and drag to move", .6, .6, .6)
	GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

button:RegisterForDrag("RightButton")
button:SetScript("OnDragStart", function()
	this:SetScript("OnUpdate", function()
		local mx, my = Minimap:GetCenter()
		local px, py = GetCursorPosition()
		local scale = Minimap:GetEffectiveScale()
		px, py = px / scale, py / scale
		U.cdb.minimapPos = math.deg(math.atan2(py - my, px - mx))
		U.UpdateMinimapButton()
	end)
end)
button:SetScript("OnDragStop", function() this:SetScript("OnUpdate", nil) end)

U.On("PLAYER_LOGIN", function() U.UpdateMinimapButton(); UpdateBadge() end)

end)
