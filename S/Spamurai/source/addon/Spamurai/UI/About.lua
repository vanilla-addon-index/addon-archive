-- The About tab: the logo, the slogan, who made Spamurai, what it is made
-- for, and the honest state of its compatibility.
local S = Spamurai;
local L = S.L;
local B = S.Build;
local A = {};
S.AboutTab = A;

-- Prepare only: amount, attachments and delivery remain in the native mail UI.
-- Never replace another draft, and never invoke SendMail.
local function emptyDraft()
	for _, name in ipairs({ "SendMailNameEditBox", "SendMailSubjectEditBox", "SendMailBodyEditBox" }) do
		local field = getglobal(name);
		if not field or type(field.GetText) ~= "function" or type(field.SetText) ~= "function" then return nil; end
		local ok, text = pcall(field.GetText, field);
		if not ok or type(text) ~= "string" then return nil; end
		if text ~= "" then return false; end
	end
	local ok, amount = pcall(MoneyInputFrame_GetCopper, SendMailMoney);
	if not ok or type(amount) ~= "number" or amount ~= amount then return nil; end
	if amount ~= 0 then return false; end
	if not SendMailCODButton or type(SendMailCODButton.GetChecked) ~= "function" then return nil; end
	local read, cod = pcall(SendMailCODButton.GetChecked, SendMailCODButton);
	if not read then return nil; end
	if cod and cod ~= 0 then return false; end
	local slots = ATTACHMENTS_MAX_SEND or 12;
	if type(slots) ~= "number" or slots < 1 or slots > 24 or slots ~= math.floor(slots) then return nil; end
	for i = 1, slots do
		local read, item = pcall(GetSendMailItem, i);
		if not read then return nil; end
		if item then return false; end
	end
	return true;
end

function A.PrepareDonation()
	local function notice(text) A.donationStatus:SetText(text); return false; end
	if not MailFrame or type(MailFrame.IsShown) ~= "function" or not MailFrame:IsShown() then
		return notice(L.DonationMailbox);
	end
	for _, name in ipairs({ "GetRealmName", "UnitName", "MailFrameTab_OnClick", "MoneyInputFrame_GetCopper", "GetSendMailItem", "SendMailFrame_CanSend" }) do
		if type(getglobal(name)) ~= "function" then return notice(L.DonationUnavailable); end
	end
	if not SendMailMoney or not SendMailFrame or type(SendMailFrame.IsShown) ~= "function" then return notice(L.DonationUnavailable); end
	local ok, realm = pcall(GetRealmName);
	if not ok or type(realm) ~= "string" or string.lower(string.gsub(realm, "[^%a]", "")) ~= "nzoth" then return notice(L.DonationRealm); end
	local named, name = pcall(UnitName, "player");
	if not named or type(name) ~= "string" then return notice(L.DonationUnavailable); end
	if string.lower(name) == "apollyx" then return notice(L.DonationSelf); end
	local empty = emptyDraft();
	if empty == nil then return notice(L.DonationUnavailable); end
	if not empty then return notice(L.DonationDraft); end
	local opened = pcall(MailFrameTab_OnClick, 2);
	if not opened or not MailFrame:IsShown() or not SendMailFrame:IsShown() then return notice(L.DonationUnavailable); end
	-- Other mail addons can restore a draft when the tab changes.
	empty = emptyDraft();
	if empty == nil then return notice(L.DonationUnavailable); end
	if not empty then return notice(L.DonationDraft); end
	local prepared = pcall(function()
		SendMailNameEditBox:SetText("Apollyx");
		SendMailSubjectEditBox:SetText(L.DonationSubject);
		SendMailBodyEditBox:SetText(L.DonationLetter);
		SendMailFrame_CanSend();
	end);
	if not prepared then return notice(L.DonationUnavailable); end
	A.donation:Hide(); S.UI.Hide();
	return true;
end

function A.Build(page)
	local width = S.UI.CONTENT_W;

	-- the original logo, prepared as a TGA this client can read
	local logo = page:CreateTexture("SpamuraiAboutLogo", "OVERLAY");
	logo:SetTexture(S.LOGO_TEXTURE);
	logo:SetTexCoord(0, 1, 0, S.LOGO_ROWS / S.LOGO_HEIGHT);
	logo:SetWidth(480);
	logo:SetHeight(480 * S.LOGO_ROWS / 1024);
	logo:SetPoint("TOP", page, "TOP", 0, -10);

	local function line(top, text, template, height, r, g, b)
		local fs = page:CreateFontString(B.Name("AboutLine"), "OVERLAY", template);
		fs:SetPoint("TOP", page, "TOP", 0, top);
		fs:SetWidth(width - 40);
		fs:SetHeight(height);
		fs:SetJustifyH("CENTER");
		fs:SetJustifyV("TOP");
		fs:SetText(text);
		if r then fs:SetTextColor(r, g, b); end
		return fs;
	end

	line(-176, L.Title, "GameFontNormalLarge", 20, 1, 0.82, 0);
	line(-198, L.Tagline, "GameFontHighlight", 16);
	line(-218, string.format(L.Version, S.VERSION) .. " - " .. L.PublicBeta, "GameFontNormalSmall", 14, 0.72, 0.72, 0.72);
	line(-236, L.DevelopedBy, "GameFontHighlight", 16, 1, 0.82, 0);
	line(-256, L.BuiltFor, "GameFontNormalSmall", 14, 0.72, 0.72, 0.72);
	line(-274, L.MadeFor, "GameFontNormalSmall", 14, 1, 0.82, 0);
	line(-290, L.MadeForList, "GameFontHighlightSmall", 42);
	line(-346, L.AboutFeatures, "GameFontHighlightSmall", 42, 0.86, 0.86, 0.86);
	line(-390, L.AboutPrivacy, "GameFontNormalSmall", 28, 0.72, 0.72, 0.72);
	A.donateButton = B.Button(page, (width - 220) / 2, -426, 220, 28, L.DonationTitle, function()
		A.donationStatus:SetText(""); A.donation:Show();
	end);

	local panel = CreateFrame("Frame", "SpamuraiDonation", page);
	A.donation = panel;
	panel:SetWidth(520); panel:SetHeight(260);
	panel:SetPoint("CENTER", page, "CENTER", 0, 0);
	panel:SetFrameLevel(page:GetFrameLevel() + 6);
	panel:EnableMouse(true);
	panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 });
	panel:SetBackdropColor(.071, .071, .071, 1);
	panel:SetBackdropBorderColor(.85, .67, .33, 1);
	B.Heading(panel, L.DonationTitle, 22, -18, 476);
	B.Label(panel, L.DonationBody, 22, -48, 476, 38);
	B.Heading(panel, L.DonationRecipient, 22, -96, 476);
	B.Label(panel, L.DonationNote, 22, -126, 476, 40);
	A.donationStatus = B.Label(panel, "", 22, -174, 476, 34);
	A.donationStatus:SetTextColor(1, .65, .25);
	A.prepareDonation = B.Button(panel, 22, -218, 306, 26, L.DonationPrepare, A.PrepareDonation);
	A.closeDonation = B.Button(panel, 340, -218, 158, 26, L.DonationClose, function() panel:Hide(); end);
	page:SetScript("OnHide", function() panel:Hide(); end);
	panel:Hide();
end

function A:Refresh()
end
