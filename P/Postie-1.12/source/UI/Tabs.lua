-- Six tabs in the mailbox: Inbox, Auction, Letters, Send Mail, Postie and
-- About.  Inbox and Send Mail are the game's own.  Auction and Letters show
-- the inbox with only one kind of mail, Postie holds the settings, and About
-- shows who made the add-on and for whom.
local P = Postie;
local T = {};
P.Tabs = T;

T.SETTINGS = 5;
T.ABOUT = 6;
T.COUNT = 6;             -- tabs in the row, the game's two included
T.ORDER = { 1, 3, 4, 2, 5, 6 };
T.LABELS = { [3] = "Auction", [4] = "Letters", [5] = "Postie", [6] = "About" };
T.PADDING = -16;       -- the text may sit a little over the tab's rounded ends, so six tabs fit
T.GAP = -8;            -- the game's own overlap between two tabs
T.remember = nil;      -- the mail tab to come back to when the mailbox is opened again

-- Where the row begins and where it has to end, so that it stays clear of
-- the frame's border (384 wide).  With the game's own look the first tab is
-- where the game puts it.  pfUI hangs the row under its backdrop, which runs
-- from 12 to 354, and begins the row a few pixels inside that.
local ROW_START, ROW_END = 24, 370;
local SKIN_START, SKIN_END = 16, 354;
local SKIN_GAP = 3;
local SKIN_PAD = 20;     -- pfUI's own: the text and 10 pixels on each side

local function Tab(id)
	return getglobal("MailFrameTab" .. id);
end

local function HidePages()
	P.Settings:Hide();
	P.About:Hide();
end

-- The frame art the game uses for the inbox tab.
local function InboxArt()
	MailFrameTopLeft:SetTexture("Interface\\ItemTextFrame\\UI-ItemText-TopLeft");
	MailFrameTopRight:SetTexture("Interface\\Spellbook\\UI-SpellbookPanel-TopRight");
	MailFrameBotLeft:SetTexture("Interface\\ItemTextFrame\\UI-ItemText-BotLeft");
	MailFrameBotRight:SetTexture("Interface\\Spellbook\\UI-SpellbookPanel-BotRight");
	MailFrameTopLeft:SetPoint("TOPLEFT", "MailFrame", "TOPLEFT", 0, 0);
end

function T:Build()
	if self.built then return; end
	self.built = true;
	for id = 3, T.ABOUT do
		local tab = Tab(id);
		if not tab then
			tab = CreateFrame("Button", "MailFrameTab" .. id, MailFrame, "CharacterFrameTabButtonTemplate");
		end
		tab:SetID(id);
		tab:SetText(T.LABELS[id]);
		tab:SetScript("OnClick", function() MailFrameTab_OnClick(); end);
	end

	-- The game sizes a tab to its text each time the tab is shown.  Postie's
	-- rule for all six is the game's, with less room, so that they fit.
	-- (pfUI gives a tab its own OnShow when it skins it.)
	for id = 1, T.COUNT do
		local tab = Tab(id);
		tab:SetScript("OnShow", function()
			PanelTemplates_TabResize(T.PADDING);
			-- the game makes the highlight as wide as the tab; as before,
			-- Postie's is four pixels narrower than the tab
			getglobal(this:GetName() .. "HighlightTexture"):SetWidth(this:GetTextWidth() + 40 + T.PADDING - 4);
		end);
	end

	PanelTemplates_SetNumTabs(MailFrame, T.COUNT);
	self:Layout();

	local gameClick = MailFrameTab_OnClick;
	MailFrameTab_OnClick = function(tab)
		if not tab then tab = this:GetID(); end
		T:Click(tab, gameClick);
	end
end

-- tab: 1 inbox, 3 auction, 4 letters, 2 send mail, 5 settings, 6 about.
-- gameClick: the game's own function, for the two tabs that are its own.
function T:Click(tab, gameClick)
	local automatic = (event == "MAIL_SHOW");
	if automatic and tab == 1 and T.remember then
		-- The game opens the plain inbox every time the mailbox opens.
		-- Come back to the mail tab that was selected before instead.
		tab = T.remember;
	end

	if tab == T.SETTINGS then
		T:ShowSettings();
		return;
	end
	if tab == T.ABOUT then
		T:ShowAbout();
		return;
	end

	local filter = P.Filter.TabToName(tab);
	if filter then
		if not (P.Inbox.mailboxOpen or automatic) then
			P.Print("Open a mailbox to see your mail.");
			return;
		end
		T.remember = tab;
		HidePages();
		PanelTemplates_SetTab(MailFrame, tab);
		InboxFrame:Show();
		SendMailFrame:Hide();
		InboxArt();
		P.InboxFilter:Set(filter);
		T:Switched();
		PlaySound("igSpellBookOpen");
		return;
	end

	HidePages();
	if tab == 1 then
		T.remember = nil;
		P.InboxFilter:Set(nil);
	end
	gameClick(tab);
	T:Switched();
end

-- After every change of tab: the logo is small on Send Mail and away on
-- About, and there is no status line on either.
function T:Switched()
	local inbox = P.Inbox;
	inbox:LayoutHeader();
	if not inbox:HasStatusLine() then inbox:ClearStatus(); end
end

function T:ShowSettings()
	PanelTemplates_SetTab(MailFrame, T.SETTINGS);
	InboxFrame:Hide();
	SendMailFrame:Hide();
	InboxArt();
	P.About:Hide();
	P.Settings:Show();
	T:Switched();
	PlaySound("igSpellBookOpen");
end

function T:ShowAbout()
	PanelTemplates_SetTab(MailFrame, T.ABOUT);
	InboxFrame:Hide();
	SendMailFrame:Hide();
	InboxArt();
	P.Settings:Hide();
	P.About:Show();
	T:Switched();
	PlaySound("igSpellBookOpen");
end

-- Runs every time the mailbox opens, so it also runs after pfUI's own skin.
function T:Layout()
	local skinned = P.Skin.IsMailboxSkinned();
	local gap = T.GAP;
	if skinned then
		gap = SKIN_GAP;
		self:Skin();
	end
	local previous = nil;
	for _, id in ipairs(T.ORDER) do
		local tab = Tab(id);
		if id == 1 then
			if not skinned then
				-- the game's own place for the first tab
				tab:ClearAllPoints();
				tab:SetPoint("BOTTOMLEFT", MailFrame, "BOTTOMLEFT", 24, 44);
			end
		else
			tab:ClearAllPoints();
			tab:SetPoint("LEFT", previous, "RIGHT", gap, 0);
		end
		previous = tab;
	end
	if not skinned then
		T:Fit(gap);
	end
end

-- The six tabs with the game's own look.  Each is sized by the game's own
-- rule with T.PADDING; should the row still reach past ROW_END (a client
-- whose tab font is wider than this one), every tab gives up the same number
-- of pixels until it does not.
function T:Fit(gap)
	local pad = T.PADDING;
	local width = 0;
	for pass = 1, 6 do
		for id = 1, T.COUNT do
			PanelTemplates_TabResize(pad, Tab(id));
		end
		width = 0;
		for _, id in ipairs(T.ORDER) do
			width = width + Tab(id):GetWidth();
		end
		local tooFar = ROW_START + width + (T.COUNT - 1) * gap - ROW_END;
		if tooFar <= 0 then break; end
		pad = pad - math.ceil(tooFar / T.COUNT);
	end
	T.fit = { look = "game", gap = gap, padding = pad, start = ROW_START, width = width };
end

function T:Skin()
	for id = 3, T.ABOUT do
		local tab = Tab(id);
		if not tab.postieSkinned then
			P.Skin.Tab(tab);
			tab.postieSkinned = true;
		end
	end
	-- pfUI sizes a tab when it is shown.  The window is open by now, so the
	-- tabs are already visible and that will not happen again until it is
	-- closed and reopened.  Do it for all six, including the game's two.
	-- pfUI's own width is the text and 20 pixels; six of those are wider than
	-- the backdrop, so every tab gives up the same number of pixels.
	local pad = SKIN_PAD;
	local texts = 0;
	for _, id in ipairs(T.ORDER) do
		texts = texts + Tab(id):GetTextWidth();
	end
	local room = SKIN_END - SKIN_START - (T.COUNT - 1) * SKIN_GAP;
	if texts + T.COUNT * pad > room then
		pad = pad - math.ceil((texts + T.COUNT * pad - room) / T.COUNT);
	end
	if pad < 6 then pad = 6; end
	for id = 1, T.COUNT do
		local tab = Tab(id);
		if tab.backdrop then tab:SetWidth(tab:GetTextWidth() + pad); end
	end
	T.fit = { look = "pfUI", gap = SKIN_GAP, padding = pad, start = SKIN_START, width = texts + T.COUNT * pad };
end

-- "settings" opens the Postie tab and "about" the About tab, with or
-- without a mailbox nearby; anything else opens the inbox.
function T:Open(which)
	if not MailFrame:IsVisible() then
		ShowUIPanel(MailFrame);
	end
	if which == "settings" then
		MailFrameTab_OnClick(T.SETTINGS);
	elseif which == "about" then
		MailFrameTab_OnClick(T.ABOUT);
	else
		MailFrameTab_OnClick(1);
	end
end
