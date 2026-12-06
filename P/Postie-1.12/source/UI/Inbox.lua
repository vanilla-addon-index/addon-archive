-- The inbox: three buttons between the page arrows, the logo, a status line
-- and Select mode.  Everything that needs the game lives here.
local P = Postie;
local UI = {};
P.Inbox = UI;

local LOGO = "Interface\\AddOns\\Postie\\Media\\Logo.tga";

-- The logo in the band at the top.  With pfUI the band is the space above
-- the list, and the logo is large on the inbox tabs and on Postie; small on
-- Send Mail, where the address line begins at 46.  With the game's own look
-- the band is the narrow title bar, and the logo takes the place of the
-- game's "Inbox" title there.  The status line takes the logo's place while
-- there is something to say.
local LOGO_WIDTH, LOGO_HEIGHT = 140, 52;
local SMALL_WIDTH, SMALL_HEIGHT = 84, 31;
local TITLE_WIDTH, TITLE_HEIGHT = 66, 24;
local STATUS_HEIGHT = 14;

-- The title bar of the game's own window: the portrait at the left, the
-- close button at the right, and the title between them.  The logo goes in
-- the middle of what is between the two and on the middle line of the bar.
-- Read from Josef's screenshot of 2026-12-02: the portrait's ring ends at 64,
-- the close button begins at 352, and the bar's middle line is 16 below the
-- top.  The close button is measured when the window is open, for the game's
-- numbers are not the same in every client.
local BAND = { left = 70, right = 352, middle = 16 };
local MENU_WIDTH = 120;   -- the Contacts menu as the game draws it: 70 and two ends of 25

-- The part of the window that is actually drawn, in the frame's own units
-- (the frame is 384 x 512).  With the game's look that is the frame itself.
-- With pfUI it is the background pfUI draws inside the frame: 12 in from
-- the left and the top, 30 free at the right and 72 at the bottom, where
-- the tabs hang.  These are the numbers for when the window is not open to
-- measure; everything Postie places itself is measured from there and
-- centred in it, so that it neither sticks out of what the player sees as
-- the window nor hangs to one side of it.
local FRAME = { left = 0, right = 384, top = 0, bottom = 512 };
local SKINNED = { left = 12, right = 354, top = 12, bottom = 440 };

-- Where the middle of the Prev arrow is below the top of the frame, should
-- the window not be open to measure it.  In Josef's client it is about 460
-- (read from his screenshot of 2026-12-02); Blizzard's own 1.12.1 code, which
-- has a shorter list, says 408; pfUI's skin hangs it at 403.
local ARROW_Y = 460;
local ARROW_Y_SKINNED = 403;

UI.selectMode = false;
UI.selection = {};
UI.statusUntil = 0;
UI.mailboxOpen = false;   -- true between the game's MAIL_SHOW and MAIL_CLOSED
UI.inboxSeen = false;
UI.hasUnread = true;
UI.closedEmptyAt = 0;

local function HideMiniMapMail()
	if MiniMapMailFrame and MiniMapMailFrame.Hide then
		MiniMapMailFrame:Hide();
	end
end

function UI:UpdateUnreadState()
	local count = P.API.Count() or 0;
	self.inboxSeen = true;
	if count >= 50 then
		self.hasUnread = true;
		return;
	end
	for i = 1, count do
		local m = P.API.Mail(i);
		if m and not m.wasRead then
			self.hasUnread = true;
			return;
		end
	end
	self.hasUnread = false;
end

local function NewButton(name, text, width, tooltip)
	local b = CreateFrame("Button", name, InboxFrame, "UIPanelButtonTemplate");
	b:SetWidth(width);
	b:SetHeight(22);
	b:SetText(text);
	P.Skin.Tooltip(b, tooltip);
	return b;
end

-- One hidden frame drives everything timed: the queue while it runs, and
-- delayed callbacks.  It is hidden the rest of the time, so nothing ticks
-- when Postie is idle.
function P:StartTicker()
	local t = self.ticker;
	if not t then
		t = CreateFrame("Frame", "PostieTicker");
		self.ticker = t;
		t:SetScript("OnUpdate", function() P:OnTick(); end);
	end
	t:Show();
end

function P:StopTicker()
	if self.ticker then self.ticker:Hide(); end
end

function P:Defer(delay, fn)
	self.timers = self.timers or {};
	table.insert(self.timers, { at = GetTime() + (delay or 0), fn = fn });
	self:StartTicker();
end

function P:OnTick()
	local now = GetTime();
	local opener = self.opener;
	local running = opener ~= nil and opener:IsRunning();
	if running then opener:Tick(now); end
	local timers = self.timers;
	if timers and table.getn(timers) > 0 then
		local due = timers;
		self.timers = {};
		for _, item in ipairs(due) do
			if item.at <= now then item.fn(); else table.insert(self.timers, item); end
		end
	end
	local ui = self.Inbox;
	if ui and ui.status and ui.statusUntil > 0 and now >= ui.statusUntil then
		ui:ClearStatus();
	end
	local idle = not running and (not self.timers or table.getn(self.timers) == 0);
	if idle and not (ui and ui.statusUntil > 0) then self:StopTicker(); end
end

function UI:Build()
	if self.frame then return; end
	self.opener = P.Opener:New(P.API, {
		OnStart = function() UI:OnStart(); end,
		OnProgress = function(text) UI:ShowStatus(text); end,
		OnFinish = function(result) UI:OnFinish(result); end,
	});
	P.opener = self.opener;

	self.openAll = NewButton("PostieOpenAllButton", "Open All", 62, "Take the money and items of every mail.\nLetters are left for you to read.");
	self.money = NewButton("PostieMoneyButton", "Money", 40, "Take the money of every mail and leave the items.");
	self.select = NewButton("PostieSelectButton", "Select", 44, "Tick mails in the list, then open only those.");
	self.openAll:SetScript("OnClick", function()
		if UI.opener:IsRunning() then return; end
		if UI.selectMode then UI:Start("selected"); else UI:Start("all"); end
	end);
	self.money:SetScript("OnClick", function()
		if not UI.opener:IsRunning() then UI:Start("money"); end
	end);
	self.select:SetScript("OnClick", function()
		if UI.opener:IsRunning() then
			UI.opener:Stop();
			return;
		end
		UI:SetSelectMode(not UI.selectMode);
	end);
	-- where the game and its skins put the window is measured when the
	-- mailbox opens; until then the known places are used
	self:LayoutButtons();

	-- The header holds the logo and the status line, the one in the place of
	-- the other.  It is its own frame so that it can be laid over the mailbox
	-- and over whatever a skin (pfUI) has put on it; UI:Stack sees to that
	-- above.  It does not catch mouse clicks.
	local header = CreateFrame("Frame", "PostieHeader", MailFrame);
	header:SetWidth(384);
	header:SetHeight(70);
	header:SetPoint("TOPLEFT", InboxFrame, "TOPLEFT", 0, 0);
	self.header = header;

	local tex = header:CreateTexture("PostieLogoTexture", "OVERLAY");
	tex:SetTexture(LOGO);
	-- The logo fills rows 33 to 222 of the 256-row picture.  The game takes
	-- the four numbers as left, right, top, bottom.
	tex:SetTexCoord(0, 1, 33 / 256, 223 / 256);
	self.logo = tex;

	self.status = header:CreateFontString("PostieStatusText", "OVERLAY", "GameFontNormalSmall");
	self.status:SetWidth(280);
	self.status:SetHeight(STATUS_HEIGHT);
	self.status:SetJustifyH("CENTER");
	self.status:SetText("");
	self.status:Hide();

	self.checks = {};
	for i = 1, INBOXITEMS_TO_DISPLAY do
		-- Lua 5.0: functions made inside a loop share the loop variable and
		-- would all see its last value, so give each one its own copy.
		local index = i;
		local cb = CreateFrame("CheckButton", "PostieSelect" .. i, InboxFrame, "UICheckButtonTemplate");
		cb:SetWidth(18);
		cb:SetHeight(18);
		cb:SetPoint("RIGHT", getglobal("MailItem" .. i), "RIGHT", 20, 0);
		cb:Hide();
		cb:SetScript("OnClick", function() UI:ToggleRow(index); end);
		table.insert(self.checks, cb);
	end

	StaticPopupDialogs["POSTIE_OPEN_COD"] = {
		text = "Take %s Cash on Delivery items and pay",
		button1 = TEXT(ACCEPT),
		button2 = TEXT(CANCEL),
		OnAccept = function() UI:Start(UI.codMode, true); end,
		OnShow = function()
			MoneyFrame_Update(this:GetName() .. "MoneyFrame", UI.codTotal or 0);
		end,
		hasMoneyFrame = 1,
		timeout = 0,
		hideOnEscape = 1,
	};

	local f = CreateFrame("Frame", "PostieInboxEvents", InboxFrame);
	self.frame = f;
		f:RegisterEvent("MAIL_INBOX_UPDATE");
		f:RegisterEvent("MAIL_CLOSED");
		f:RegisterEvent("MAIL_SHOW");
		f:RegisterEvent("UPDATE_PENDING_MAIL");
		f:RegisterEvent("UI_ERROR_MESSAGE");
		f:SetScript("OnEvent", function() UI:OnEvent(); end);
	end

	function UI:OnEvent()
		if event == "MAIL_INBOX_UPDATE" then
			self:UpdateUnreadState();
			self.opener:OnInboxUpdate();
			-- the game refreshes the list in its own handler; tick the boxes after that
			P:Defer(0, function() UI:RefreshSelect(); end);
		elseif event == "MAIL_CLOSED" then
			self.mailboxOpen = false;
			self.opener:OnMailClosed();
			self:ClearStatus();
			if self.inboxSeen and not self.hasUnread then
				self.closedEmptyAt = GetTime();
				HideMiniMapMail();
			end
			self.inboxSeen = false;
		elseif event == "MAIL_SHOW" then
			self.mailboxOpen = true;
			self.inboxSeen = false;
			self.hasUnread = true;
			self.closedEmptyAt = 0;
			self:Layout();
			-- The game may not have computed the place of everything at the
			-- moment the window appears, so there may have been nothing to
			-- measure: lay out once more at the next tick.
			P:Defer(0, function()
				if UI.mailboxOpen then UI:Layout(); end
			end);
			self:RefreshSelect();
		elseif event == "UPDATE_PENDING_MAIL" then
			if self.closedEmptyAt > 0 and (GetTime() - self.closedEmptyAt) <= 2.5 then
				HideMiniMapMail();
			end
			self:NewMailSound();
		elseif event == "UI_ERROR_MESSAGE" then
			self.opener:OnError(arg1);
		end
	end

-- What the game says about unread mail: the flag behind its envelope on the
-- minimap.  Not known yet (the game answers nothing): counts as "no mail".
function UI:HasMailFlag()
	local ok, has = pcall(HasNewMail);
	return (ok and has) and true or false;
end

-- The sound for mail that arrives while you play: the game's flag goes from
-- "no mail" to "mail".  It does not play when the game only tells the same
-- flag again, or while it is still starting up with mail that was already
-- there.  The game says nothing when it cannot play a file, so Postie says
-- in the chat window when it could not even ask.
function UI:NewMailSound()
	local before = self.hadMail;
	self.hadMail = self:HasMailFlag();
	if not self.hadMail or before ~= false then return false; end
	if (GetTime() - (self.loginAt or 0)) < 3 then return false; end
	if not P.Setting("soundOn") then return false; end
	local played, err = P.Sound.Play();
	if not played and not self.soundError then
		P.Print("Postie could not play its mail sound: " .. tostring(err));
	end
	self.soundError = not played;
	return played;
end

-- Says an error in Postie's own layout in the chat window and keeps it for
-- /postie layout, for the game shows errors in add-ons only when asked to.
-- Without this the things that were not placed yet simply never appear.
function UI:Report(what, err)
	err = tostring(err);
	-- the same error is said once, not at every tab and every mailbox
	if err ~= self.layoutError then
		P.Print("Postie could not finish its " .. what .. ": " .. err .. "  Type /postie layout to see it again.");
	end
	self.layoutError = err;
end

-- Runs every time the mailbox opens, so it also runs after pfUI's own skin.
-- The window is open by now, so what pfUI drew can be measured.
function UI:Layout()
	local ok, err = pcall(UI.DoLayout, self);
	if not ok then self:Report("layout", err); end
end

function UI:DoLayout()
	self:LayoutHeader();
	InboxTitleText:Hide();
	SendMailTitleText:Hide();
	if P.Skin.IsMailboxSkinned() then
		if not self.skinned then
			P.Skin.Button(self.openAll);
			P.Skin.Button(self.money);
			P.Skin.Button(self.select);
			for _, cb in ipairs(self.checks) do P.Skin.Checkbox(cb); end
			self.skinned = true;
		end
		if P.Send and P.Send.Skin then P.Send:Skin(); end
	end
	if P.Tabs and P.Tabs.Layout then P.Tabs:Layout(); end
	self:LayoutButtons();
	self:LayoutChecks();
	self:LayoutPages();
	self:Stack();
end

-- The Send Mail tab of the game.
function UI:IsSendTab()
	return P.Tabs ~= nil and PanelTemplates_GetSelectedTab(MailFrame) == 2;
end

-- Postie's About tab, which has no mail and no status line either.
function UI:IsAboutTab()
	return P.Tabs ~= nil and PanelTemplates_GetSelectedTab(MailFrame) == P.Tabs.ABOUT;
end

-- True on the tabs that show Postie's status line in the band at the top.
function UI:HasStatusLine()
	return not self:IsSendTab() and not self:IsAboutTab();
end

-- The place of a frame in the mailbox, in the frame's own units and counted
-- from the frame's top left corner: left, top, right, bottom.  nil when
-- there is nothing to measure, as before the window was ever shown, or when
-- the game will not tell.  The game gives every frame's place in its own
-- units (Blizzard's own MouseIsOver counts on that), so two frames need
-- only be taken from each other; no scale comes into it.
function UI:Place(object)
	local ok, left, top, right, bottom = pcall(UI.Measure, self, object);
	if not ok then
		self.measureError = tostring(left);
		return nil;
	end
	return left, top, right, bottom;
end

function UI:Measure(object)
	if not (object and object.GetLeft and MailFrame.GetLeft) then return nil; end
	local frameLeft, frameTop = MailFrame:GetLeft(), MailFrame:GetTop();
	local left, right, top, bottom = object:GetLeft(), object:GetRight(), object:GetTop(), object:GetBottom();
	if not (frameLeft and frameTop and left and right and top and bottom and right > left and top > bottom) then
		return nil;
	end
	return left - frameLeft, frameTop - top, right - frameLeft, frameTop - bottom;
end

-- The window as it is drawn now, in the frame's own units.  Before the
-- mailbox has been shown there is nothing to measure, and the known numbers
-- are used; pfUI's are read from its own skin of the mailbox.
function UI:Window()
	local w = {};
	local known = FRAME;
	if P.Skin.IsMailboxSkinned() then known = SKINNED; end
	for key, value in pairs(known) do w[key] = value; end
	local left, top, right, bottom = self:Place(MailFrame.backdrop);
	-- what was measured must be the window: inside the frame, near its corner
	if not left or left < 0 or top < 0 or right > 384 or bottom > 512 then return w; end
	w.left, w.top, w.right, w.bottom = left, top, right, bottom;
	return w;
end

function UI:CenterX(w)
	return (w.left + w.right) / 2;
end

-- The title bar of the game's own window: where the free part of it ends
-- (left is the portrait, which does not move) and where its middle line is.
-- Before the mailbox has been shown there is nothing to measure, and the
-- known numbers are used.
function UI:Band()
	local b = { left = BAND.left, right = BAND.right, middle = BAND.middle };
	local left, top, _, bottom = self:Place(InboxCloseButton);
	-- the close button leaves room for the row on Send Mail and sits in the bar
	local room = b.left + TITLE_WIDTH + 6 + 22 + 4 + MENU_WIDTH;
	if left and left > room and top >= -8 and bottom <= 64 then
		b.right = left;
		b.middle = (top + bottom) / 2;
	end
	return b;
end

-- How far below the top of the frame the middle of the Prev arrow is.
-- Its height does not change when the list moves.
function UI:ArrowY()
	local _, top, _, bottom = self:Place(InboxPrevPageButton);
	if top and bottom <= 512 then return (top + bottom) / 2; end
	if P.Skin.IsMailboxSkinned() then return ARROW_Y_SKINNED; end
	return ARROW_Y;
end

-- The tick boxes of Select mode stand to the right of the mail rows.  pfUI's
-- window ends only a little to the right of the list, so with its skin they
-- hang from the window's edge instead of from the rows, each on the middle
-- line of its row.
function UI:LayoutChecks()
	local w = self:Window();
	for i, cb in ipairs(self.checks) do
		local row = getglobal("MailItem" .. i);
		cb:ClearAllPoints();
		if P.Skin.IsMailboxSkinned() then
			local _, top, _, bottom = self:Place(row);
			local middle = (top and bottom) and (top + bottom) / 2 or 70 + (i - 1) * 45 + 22.5;
			cb:SetPoint("RIGHT", MailFrame, "TOPRIGHT", w.right - 1 - 384, -middle);
		else
			cb:SetPoint("RIGHT", row, "RIGHT", 20, 0);
		end
	end
end

-- The three buttons between the arrows: the whole row in the middle of the
-- window and on the line of the arrows.  The row used to hang from the Prev
-- arrow, which pfUI moves into a corner of the list, and so stood to one
-- side.
function UI:LayoutButtons()
	local x, y = self:CenterX(self:Window()), self:ArrowY();
	local total = self.openAll:GetWidth() + 4 + self.money:GetWidth() + 4 + self.select:GetWidth();
	local first = x - total / 2;
	local top = y - self.openAll:GetHeight() / 2;
	self.openAll:ClearAllPoints();
	self.money:ClearAllPoints();
	self.select:ClearAllPoints();
	self.openAll:SetPoint("TOPLEFT", InboxFrame, "TOPLEFT", first, -top);
	self.money:SetPoint("LEFT", self.openAll, "RIGHT", 4, 0);
	self.select:SetPoint("LEFT", self.money, "RIGHT", 4, 0);
end

-- The two pages are laid out for the frame's own middle, 192.  With pfUI the
-- window does not reach as far to the right, so they move to its middle.
function UI:LayoutPages()
	local shift = self:CenterX(self:Window()) - 192;
	for _, page in ipairs({ P.Settings, P.About }) do
		if page and page.panel then
			page.panel:ClearAllPoints();
			page.panel:SetPoint("TOPLEFT", MailFrame, "TOPLEFT", shift, 0);
		end
	end
end

-- The header and the pages are laid over the mailbox and over what a skin
-- has put on it.  The level is read from the game every time the mailbox
-- opens, for it is not the same in every client and every session: on a
-- fixed level the logo once ended up under pfUI's background.
local function Raise(frame, level)
	frame:SetFrameLevel(level);
	-- the children get their levels too, so that they are above the page
	-- whether or not the game moves them along with it
	local children = { frame:GetChildren() };
	for _, child in ipairs(children) do Raise(child, level + 1); end
end

function UI:Stack()
	local ok, err = pcall(UI.DoStack, self);
	if not ok then self:Report("stacking", err); end
end

function UI:DoStack()
	local top = 0;
	local below = { MailFrame, InboxFrame, SendMailFrame, InboxCloseButton };
	if MailFrame.backdrop then table.insert(below, MailFrame.backdrop); end
	if InboxFrame.backdrop then table.insert(below, InboxFrame.backdrop); end
	for _, frame in ipairs(below) do
		if frame and frame.GetFrameLevel then top = math.max(top, frame:GetFrameLevel()); end
	end
	self.header:SetFrameLevel(top + 2);
	for _, page in ipairs({ P.Settings, P.About }) do
		if page and page.panel and page.panel.GetChildren then Raise(page.panel, top + 2); end
	end
end

-- The band at the top holds the logo in the middle of the window: large on
-- the inbox tabs and on Postie with pfUI, and small on Send Mail, where the
-- address line starts at 46 and the add button and the Contacts menu stand
-- to the right of it.  With the game's own look the band is the narrow title
-- bar: there the logo is small too and stands where the game's title would,
-- on Send Mail in one row with the add button and the Contacts menu.
-- On the About tab the logo stands in the about page itself, large and in
-- the middle, so the one in the band is not shown there.
function UI:LayoutHeader()
	local ok, err = pcall(UI.DoLayoutHeader, self);
	if not ok then self:Report("layout", err); end
end

function UI:DoLayoutHeader()
	local w = self:Window();
	local skinned = P.Skin.IsMailboxSkinned();
	local band = self:Band();
	-- where the logo goes on Send Mail, and what stands to the right of it:
	-- the add button (22 high) and the Contacts menu (32 high).  This is
	-- worked out on every tab, so that the controls have their place before
	-- Send Mail is first shown.
	local smallX, smallY, sendX, sendY, menuY;
	if skinned then
		-- the small logo at the left of the band, the rest in a row after it
		smallX, smallY = w.left + 12 + SMALL_WIDTH / 2, w.top + 1 + SMALL_HEIGHT / 2;
		sendX, sendY, menuY = w.left + 12 + SMALL_WIDTH + 10, -(w.top + 3), -w.top;
	else
		-- logo, add button and menu as one row in the middle of the title bar
		local middle = (band.left + band.right) / 2;
		local first = middle - (TITLE_WIDTH + 6 + 22 + 4 + MENU_WIDTH) / 2;
		local menuTop = band.middle - 16;
		if menuTop < 0 then menuTop = 0; end
		smallX, smallY = first + TITLE_WIDTH / 2, band.middle;
		sendX, sendY, menuY = first + TITLE_WIDTH + 6, -(band.middle - 11), -menuTop;
	end
	-- the logo: in the middle of the window, and on Send Mail as above
	local width, height = LOGO_WIDTH, LOGO_HEIGHT;
	local x, y = self:CenterX(w), w.top + 2 + LOGO_HEIGHT / 2;
	if not skinned then
		width, height = TITLE_WIDTH, TITLE_HEIGHT;
		x, y = (band.left + band.right) / 2, band.middle;
	end
	if self:IsSendTab() then
		-- small here: 84 x 31 with pfUI, the title's size with the game's look
		width, height = SMALL_WIDTH, SMALL_HEIGHT;
		if not skinned then width, height = TITLE_WIDTH, TITLE_HEIGHT; end
		x, y = smallX, smallY;
	end
	self.logo:ClearAllPoints();
	self.logo:SetPoint("CENTER", self.header, "TOPLEFT", x, -y);
	self.logo:SetWidth(width);
	self.logo:SetHeight(height);
	self.logoX, self.logoY = x, y;
	-- the status line takes the logo's place
	self.status:ClearAllPoints();
	self.status:SetPoint("TOP", self.header, "TOPLEFT", x, -(y - STATUS_HEIGHT / 2));
	self:ShowTitle();
	if P.Send and P.Send.Layout then P.Send:Layout(sendX, sendY, menuY); end
end

-- The band shows the logo, or the status line while there is one.  On the
-- About tab it shows neither.  A line without text can answer nil when
-- asked for its text, which must not count as a status.
function UI:ShowTitle()
	local text = self.status:GetText();
	local busy = text ~= nil and text ~= "" and self:HasStatusLine();
	if busy then self.status:Show(); else self.status:Hide(); end
	if busy or self:IsAboutTab() then self.logo:Hide(); else self.logo:Show(); end
end

-- For when the logo does not show.  The place of the logo is filled with a
-- plain colour: if the colour can be seen, the place is right and the
-- picture file is what the game does not read.
function UI:LogoCheck()
	self.logo:SetTexture(1, 0.82, 0);
	P.Print("The logo's place is now plain gold. If you see a gold rectangle, the place is right and the picture file is at fault. Type /postie logo to put the picture back.");
end

function UI:LogoRestore()
	self.logo:SetTexture(LOGO);
	self:LayoutHeader();
	P.Print(string.format("The logo is back: %s, shown %g x %g, its middle at (%g, %g) in the frame, on level %g.",
		LOGO, self.logo:GetWidth(), self.logo:GetHeight(), self.logoX or 0, self.logoY or 0, self.header:GetFrameLevel()));
end

-- The address line and the postage sit where the status line goes, so there
-- is no status line on Send Mail, and none over the About page.
function UI:ShowStatus(text)
	if not self:HasStatusLine() then return; end
	self.status:SetText(text or "");
	self.statusUntil = 0;
	self:ShowTitle();
end

function UI:ClearStatus()
	if self.status then
		self.status:SetText("");
		self:ShowTitle();
	end
	self.statusUntil = 0;
end

function UI:OnStart()
	self.openAll:Disable();
	self.money:Disable();
	self.select:SetText("Stop");
	self:ShowStatus(self.opener:Progress());
	P:StartTicker();
end

function UI:OnFinish(result)
	self.openAll:Enable();
	self.money:Enable();
	self.select:SetText("Select");
	if result.stats.mode == "selected" then
		self.selection = {};
		self.selectMode = false;
	end
	self.openAll:SetText(self.selectMode and "Open marked" or "Open All");
	P.Print(self:Summary(result));
	if self:HasStatusLine() then
		self:ShowStatus(self:Headline(result));
		self.statusUntil = GetTime() + 8;
	end
	P:StartTicker();
	P:Defer(0, function() UI:RefreshSelect(); end);
end

function UI:Headline(result)
	if result.status == "done" then
		if result.stats.processed == 0 then return "Nothing to open"; end
		return string.format("Done: %s handled", P.Plural(result.stats.processed, "mail"));
	end
	if result.status == "aborted" then return "Stopped"; end
	return "Stopped: " .. tostring(result.message or "error");
end

function UI:Summary(result)
	local s = result.stats;
	local head;
	if result.status == "done" then
		head = "Done.";
	elseif result.status == "aborted" then
		head = "Stopped.";
	else
		head = "Stopped: " .. tostring(result.message or "unknown error");
	end
	if s.processed > 0 then
		local part = P.Plural(s.processed, "mail") .. " handled";
		if s.money > 0 then part = part .. ", " .. P.FormatMoney(s.money) .. " collected"; end
		if s.items > 0 then part = part .. ", " .. P.Plural(s.items, "item") .. " taken"; end
		head = head .. " " .. part .. ".";
	else
		head = head .. " No mail was handled.";
	end
	local notes = {};
	if s.letters > 0 then
		table.insert(notes, P.Plural(s.letters, "letter") .. " left in the inbox to read.");
	end
	if s.emptied > 0 and s.deleted == 0 then
		table.insert(notes, P.Plural(s.emptied, "emptied mail") .. " left in the inbox.");
	end
	local skipped = P.Opener:SkippedText(s);
	if skipped ~= "" then table.insert(notes, skipped .. "."); end
	if table.getn(notes) > 0 then head = head .. " " .. table.concat(notes, " "); end
	return head;
end

function UI:SetSelectMode(on)
	self.selectMode = on;
	if not on then self.selection = {}; end
	if not self.opener:IsRunning() then
		self.openAll:SetText(on and "Open marked" or "Open All");
	end
	self:RefreshSelect();
end

function UI:RefreshSelect()
	if not self.checks then return; end
	local present = {};
	local count = P.API.Count() or 0;
	for index = 1, count do
		local m = P.API.Mail(index);
		if m then present[P.Scanner.Key(m)] = true; end
	end
	for key in pairs(self.selection) do
		if not present[key] then self.selection[key] = nil; end
	end
	for i = 1, INBOXITEMS_TO_DISPLAY do
		local cb = self.checks[i];
		local row = getglobal("MailItem" .. i .. "Button");
		if self.selectMode and row:IsShown() and row.index then
			local m = P.API.Mail(row.index);
			cb:Show();
			if m and self.selection[P.Scanner.Key(m)] then cb:SetChecked(1); else cb:SetChecked(nil); end
		else
			cb:Hide();
		end
	end
end

function UI:ToggleRow(i)
	local row = getglobal("MailItem" .. i .. "Button");
	if not row.index then return; end
	local m = P.API.Mail(row.index);
	if not m then return; end
	local key = P.Scanner.Key(m);
	if self.selection[key] then
		self.selection[key] = nil;
		self.checks[i]:SetChecked(nil);
	else
		self.selection[key] = true;
		self.checks[i]:SetChecked(1);
	end
end

-- How many Cash on Delivery mails there are, and what they would cost.
-- With a filter, only the mails that tab shows are counted.
function UI:CollectCOD(filter)
	local count, total = 0, 0;
	local list = P.Scanner.Scan(P.API);
	for _, m in ipairs(list) do
		local shown = (not filter) or P.Filter.Matches(filter, m);
		if shown and m.hasItem and m.cod > 0 and not P.Scanner.IsLetter(m) then
			count = count + 1;
			total = total + m.cod;
		end
	end
	return count, total;
end

function UI:Start(mode, allowCOD)
	if self.opener:IsRunning() then return; end
	local skipCOD = P.Setting("skipCOD");
	if allowCOD then skipCOD = false; end
	-- On the Auction and Letters tabs, only the mails shown there are opened.
	local filter = nil;
	if mode == "all" or mode == "money" then filter = P.InboxFilter.name; end
	if not skipCOD and not allowCOD and mode ~= "money" then
		local count, total = self:CollectCOD(filter);
		if count > 0 then
			self.codMode = mode;
			self.codTotal = total;
			StaticPopup_Show("POSTIE_OPEN_COD", count);
			return;
		end
	end
	local ok, err = self.opener:Start(mode, {
		skipCOD = skipCOD,
		skipAuction = P.Setting("skipAuction"),
		deleteEmpty = P.Setting("deleteEmpty"),
		delay = P.Setting("delay"),
		timeout = P.Setting("timeout"),
		selection = self.selection,
		filter = filter,
	});
	if not ok then P.Print(err); end
end

-- Settings are in place at ADDON_LOADED; the mailbox frames and pfUI are
-- ready at PLAYER_LOGIN.
local boot = CreateFrame("Frame", "PostieBoot");
boot:RegisterEvent("ADDON_LOADED");
boot:RegisterEvent("PLAYER_LOGIN");
boot:SetScript("OnEvent", function()
	if event == "ADDON_LOADED" and arg1 == "Postie" then
		P.InitDB();
	elseif event == "PLAYER_LOGIN" then
		P.InitDB();
		UI:Build();
		-- mail that is already there when the game starts is not "new"
		UI.loginAt = GetTime();
		UI.hadMail = UI:HasMailFlag();
		if P.InboxFilter and P.InboxFilter.Build then P.InboxFilter:Build(); end
		if P.Tabs and P.Tabs.Build then P.Tabs:Build(); end
		if P.Settings and P.Settings.Build then P.Settings:Build(); end
		if P.About and P.About.Build then P.About:Build(); end
		if P.Send and P.Send.Build then P.Send:Build(); end
		if P.RegisterSlash then P.RegisterSlash(); end
		UI:LayoutHeader();
		UI:Stack();
	end
end);
