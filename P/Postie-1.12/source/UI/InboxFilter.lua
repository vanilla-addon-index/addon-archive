-- The Auction and Letters tabs.  The game's own inbox list is used, but while
-- one of these tabs is selected Postie fills the rows itself, from a shorter
-- list, the way the game fills them from the whole inbox.
local P = Postie;
local F = {};
P.InboxFilter = F;

F.name = nil;   -- nil is the plain inbox with every mail

function F:IsActive()
	return F.name ~= nil;
end

function F:Set(name)
	if name ~= nil and not P.Filter.IsValid(name) then name = nil; end
	F.name = name;
	InboxFrame.pageNum = 1;
	InboxFrame_Update();
	P:Defer(0, function() P.Inbox:RefreshSelect(); end);
end

-- A copy of the game's InboxFrame_Update (MailFrame.lua, 1.12.1) with one
-- change: the mail for each row is looked up in the filtered list.
function F:UpdateRows()
	local list = P.Filter.List(P.API, F.name);
	local numItems = table.getn(list);
	local page = P.Filter.Page(list, InboxFrame.pageNum, INBOXITEMS_TO_DISPLAY);
	InboxFrame.pageNum = page;
	local slot = (page - 1) * INBOXITEMS_TO_DISPLAY + 1;
	local icon, expireTime, senderText, subjectText, buttonIcon;
	for i = 1, INBOXITEMS_TO_DISPLAY do
		local button = getglobal("MailItem" .. i .. "Button");
		if slot <= numItems then
			local index = list[slot];
			local packageIcon, stationeryIcon, sender, subject, money, CODAmount, daysLeft, hasItem, wasRead, x, y, z, isGM
				= GetInboxHeaderInfo(index);

			if packageIcon and not isGM then
				icon = packageIcon;
			else
				icon = stationeryIcon;
			end
			if not sender then sender = UNKNOWN; end

			button:Show();
			button.index = index;
			button.hasItem = hasItem;
			button.cod = nil;
			button.money = nil;
			getglobal("MailItem" .. i .. "ButtonIcon"):SetTexture(icon);
			subjectText = getglobal("MailItem" .. i .. "Subject");
			subjectText:SetText(subject);
			senderText = getglobal("MailItem" .. i .. "Sender");
			senderText:SetText(sender);

			buttonIcon = getglobal("MailItem" .. i .. "ButtonIcon");
			if wasRead then
				senderText:SetTextColor(0.75, 0.75, 0.75);
				subjectText:SetTextColor(0.75, 0.75, 0.75);
				getglobal("MailItem" .. i .. "ButtonSlot"):SetVertexColor(0.5, 0.5, 0.5);
				SetDesaturation(buttonIcon, 1);
			else
				senderText:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b);
				subjectText:SetTextColor(HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b);
				getglobal("MailItem" .. i .. "ButtonSlot"):SetVertexColor(1.0, 0.82, 0);
				SetDesaturation(buttonIcon, nil);
			end
			if daysLeft >= 1 then
				daysLeft = GREEN_FONT_COLOR_CODE .. floor(daysLeft) .. " " .. GetText("DAYS_ABBR", nil, floor(daysLeft)) .. " " .. FONT_COLOR_CODE_CLOSE;
			else
				daysLeft = RED_FONT_COLOR_CODE .. SecondsToTime(floor(daysLeft * 24 * 60 * 60)) .. FONT_COLOR_CODE_CLOSE;
			end
			expireTime = getglobal("MailItem" .. i .. "ExpireTime");
			expireTime:SetText(daysLeft);
			if InboxItemCanDelete(index) then
				expireTime.tooltip = TIME_UNTIL_DELETED;
			else
				expireTime.tooltip = TIME_UNTIL_RETURNED;
			end
			expireTime:Show();

			if CODAmount > 0 then
				getglobal("MailItem" .. i .. "ButtonCOD"):Show();
				button.cod = CODAmount;
			else
				getglobal("MailItem" .. i .. "ButtonCOD"):Hide();
				button.cod = nil;
			end
			if money > 0 then
				button.money = money;
			else
				button.money = nil;
			end
			if InboxFrame.openMailID == index then
				button:SetChecked(1);
				SetPortraitToTexture("OpenMailFrameIcon", stationeryIcon);
			else
				button:SetChecked(nil);
			end
		else
			button:Hide();
			-- the game leaves old values in hidden rows; do not keep them
			button.index = nil;
			button.hasItem = nil;
			button.cod = nil;
			button.money = nil;
			getglobal("MailItem" .. i .. "Sender"):SetText("");
			getglobal("MailItem" .. i .. "Subject"):SetText("");
			getglobal("MailItem" .. i .. "ExpireTime"):Hide();
		end
		slot = slot + 1;
	end

	if page == 1 then
		InboxPrevPageButton:Disable();
	else
		InboxPrevPageButton:Enable();
	end
	if page * INBOXITEMS_TO_DISPLAY < numItems then
		InboxNextPageButton:Enable();
	else
		InboxNextPageButton:Disable();
	end
end

function F:Build()
	if self.hooked then return; end
	self.hooked = true;
	local gameUpdate = InboxFrame_Update;
	InboxFrame_Update = function()
		if F:IsActive() then
			F:UpdateRows();
		else
			gameUpdate();
		end
	end
end
