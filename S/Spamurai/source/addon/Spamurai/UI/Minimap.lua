-- The minimap button. Left-click opens the window, right-click opens
-- Settings. It can be dragged around the minimap and it can be hidden.
-- The icon is one of the game's own textures.
local S = Spamurai;
local L = S.L;
local M = {};
S.Minimap = M;

local PI = 3.1415926535898;
local TOOLTIP = "Spamurai - " .. S.TAGLINE .. "\n" .. "Left-click: open" .. "\n" .. "Right-click: Settings" .. "\n" .. "Drag: move the icon";

function M.Create()
	if M.button then return; end
	if not Minimap then return; end
	local button = CreateFrame("Button", "SpamuraiMinimapButton", Minimap);
	M.button = button;
	button:SetFrameLevel(8);
	button:SetWidth(31);
	button:SetHeight(31);
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp");
	button:RegisterForDrag("LeftButton");
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight");

	local icon = button:CreateTexture("SpamuraiMinimapIcon", "BACKGROUND");
	icon:SetWidth(17);
	icon:SetHeight(17);
	icon:SetTexture("Interface\\Minimap\\UI-Minimap-Background");
	icon:SetVertexColor(.12,.10,.06,1);
	icon:SetPoint("TOPLEFT", button, "TOPLEFT", 9, -9);

	local border = button:CreateTexture("SpamuraiMinimapBorder", "OVERLAY");
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder");
	border:SetWidth(53);
	border:SetHeight(53);
	border:SetPoint("TOPLEFT", button, "TOPLEFT");
	local letter=button:CreateFontString("SpamuraiMinimapLetter","OVERLAY","GameFontNormalLarge");
	letter:SetFont("Fonts\\FRIZQT__.TTF",20,"OUTLINE"); letter:SetText("S"); letter:SetTextColor(1,.79,.22);
	letter:SetPoint("TOPLEFT",button,"TOPLEFT",9,-7); letter:SetWidth(19); letter:SetHeight(22);

	button:SetScript("OnClick", function()
		if arg1 == "RightButton" then
			S.UI.Show("settings");
		else
			S.UI.Toggle();
		end
	end);
	button:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_BOTTOMLEFT");
		GameTooltip:SetText(TOOLTIP, 1, 1, 0.82, 1, 1);
		GameTooltip:Show();
	end);
	button:SetScript("OnLeave", function() GameTooltip:Hide(); end);
	button:SetScript("OnDragStart", function()
		if button:GetParent() ~= Minimap then return; end
		button:SetScript("OnUpdate", M.OnDrag);
	end);
	button:SetScript("OnDragStop", function()
		button:SetScript("OnUpdate", nil);
		M.ApplyPosition();
	end);
	M.Apply();
end

-- While the icon is dragged: the angle from the middle of the minimap to
-- the cursor is where it goes.
function M.OnDrag()
	local middleX, middleY = Minimap:GetCenter();
	local cursorX, cursorY = GetCursorXY();
	if not (middleX and middleY and cursorX and cursorY) then return; end
	local angle = math.atan2(cursorY - middleY, cursorX - middleX) * 180 / PI;
	S.SetSetting("ui.minimapAngle", angle);
	M.ApplyPosition();
end

-- Puts the icon where its saved angle says. pfUI's own button collector
-- may have moved the icon into its dock: then the dock decides.
function M.ApplyPosition()
	local button = M.button;
	if not button then return; end
	if button:GetParent() ~= Minimap then return; end
	local angle = S.Setting("ui.minimapAngle") or 205;
	local radius = 66;
	local width = Minimap:GetWidth();
	if type(width) == "number" and width > 40 then radius = width / 2 - 4; end
	local radians = angle * PI / 180;
	button:ClearAllPoints();
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(radians) * radius, math.sin(radians) * radius);
end

function M.Apply()
	local button = M.button;
	if not button then return; end
	if S.Setting("ui.minimap") then
		button:Show();
	else
		button:Hide();
	end
	M.ApplyPosition();
end
