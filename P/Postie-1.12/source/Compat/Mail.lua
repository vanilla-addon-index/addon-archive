-- The only file that calls the game's mail and bag functions.
-- The rest of Postie goes through this table, so the queue can be tested
-- outside the client with a stand-in.
--
-- Signatures verified in Blizzard's own 1.12.1 code (MailFrame.lua):
--   GetInboxHeaderInfo(index) -> packageIcon, stationeryIcon, sender, subject,
--       money, CODAmount, daysLeft, hasItem, wasRead, wasReturned,
--       textCreated, canReply, isGM
--   TakeInboxMoney(index), TakeInboxItem(index), DeleteInboxItem(index)
--   GetContainerNumSlots(bag), GetContainerItemInfo(bag, slot)
local P = Postie;
local A = {};
P.API = A;

function A.Count()
	return GetInboxNumItems();
end

-- A plain record for the mail at index, or nil when there is none.
function A.Mail(index)
	local packageIcon, stationeryIcon, sender, subject, money, cod, daysLeft, hasItem, wasRead, wasReturned, textCreated, canReply, isGM
		= GetInboxHeaderInfo(index);
	if subject == nil and money == nil then return nil; end
	return {
		index = index,
		sender = sender or "",
		subject = subject or "",
		money = money or 0,
		cod = cod or 0,
		daysLeft = daysLeft or 0,
		hasItem = hasItem and true or false,
		wasRead = wasRead and true or false,
		textCreated = textCreated and true or false,
		canReply = canReply and true or false,
		isGM = isGM and true or false,
		packageIcon = packageIcon,
		stationeryIcon = stationeryIcon,
	};
end

function A.MarkRead(index)
	if GetInboxText then GetInboxText(index); end
end

function A.TakeMoney(index)
	TakeInboxMoney(index);
end

function A.TakeItem(index)
	TakeInboxItem(index);
end

function A.Delete(index)
	DeleteInboxItem(index);
end

-- 1.12 has no GetContainerNumFreeSlots in Blizzard's code, so count by hand.
function A.HasFreeBagSpace()
	for bag = 0, 4 do
		local slots = GetContainerNumSlots(bag);
		if slots and slots > 0 then
			local used = 0;
			for slot = 1, slots do
				if GetContainerItemInfo(bag, slot) then used = used + 1; end
			end
			if used < slots then return true; end
		end
	end
	return false;
end

function A.Now()
	return GetTime();
end

function A.IsMailOpen()
	return MailFrame ~= nil and MailFrame:IsVisible();
end

function A.IsBagFullError(message)
	return message == ERR_BAG_FULL or message == ERR_INV_FULL or message == ERR_ITEM_MAX_COUNT;
end

function A.IsMailServerError(message)
	if message == ERR_MAIL_DATABASE_ERROR then return true; end
	return string.find(string.lower(message or ""), "mail database", 1, 1) ~= nil;
end
