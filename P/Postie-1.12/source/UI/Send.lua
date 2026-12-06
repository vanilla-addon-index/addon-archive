-- The Send Mail tab: one Contacts menu in the band at the top, for favorites,
-- your other characters, guild members and friends.  Favorites also come
-- first when the game completes a name, and Postie asks before an item is
-- sent Cash on Delivery (the game already asks before sending money).
--
-- That band is the only free place on this tab.  The game's subject line
-- takes the whole row under the address line, and the letter starts at once
-- below it.  The logo is small here, so the band holds both.
local P = Postie;
local SEND = {};
P.Send = SEND;

-- The game's menus hold 32 lines.  A longer list is split into pages, with
-- room left for Back and More.
local PAGE = 30;

local SECTIONS = {
	{ id = "favorites", title = "Favorites", empty = "(no favorites yet)" },
	{ id = "alts", title = "Your characters", empty = "(no other characters yet)" },
	{ id = "guild", title = "Guild", empty = "You are not in a guild" },
	{ id = "friends", title = "Friends", empty = "(no friends on your list)" },
};

-- One line of a menu.  With value, the line opens a submenu instead of acting.
-- The level is passed on every line: in this client a line without a level
-- goes to the first level, whatever level is open (later clients guess).
local function Entry(text, func, disabled, isTitle, color, value)
	local info = {};
	info.text = text;
	info.notCheckable = 1;
	if color then
		info.textR = color.r;
		info.textG = color.g;
		info.textB = color.b;
	end
	if value then
		info.hasArrow = 1;
		info.value = value;
	elseif isTitle then
		info.isTitle = 1;
		info.disabled = 1;
	elseif disabled then
		info.disabled = 1;
	else
		info.func = func;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
end

local function Gray()
	return { r = 0.62, g = 0.62, b = 0.62 };
end

local function Pick(name)
	return function()
		SendMailNameEditBox:SetText(name);
		SendMailFrame_CanSend();
		CloseDropDownMenus();
	end
end

-- "guild" or "guild:3" -> "guild", 3
local function Split(value)
	local s, e, id, page = string.find(value or "", "^(%a+):?(%d*)$");
	if not id then return nil, 1; end
	return id, tonumber(page) or 1;
end

-- The names of one section, in the order they are shown.
function SEND:Section(id)
	local list = {};
	local onlineOnly;
	if id == "favorites" then
		for _, name in ipairs(P.Favorites()) do table.insert(list, { name = name }); end
	elseif id == "alts" then
		for _, name in ipairs(P.Alts(UnitName("player"))) do table.insert(list, { name = name }); end
	elseif id == "guild" then
		onlineOnly = P.Setting("guildOnlineOnly");
		if IsInGuild() and GetNumGuildMembers(true) > 0 then
			local me = UnitName("player");
			for i = 1, GetNumGuildMembers(true) do
				local name, rank, rankIndex, level, class, zone, note, officernote, online = GetGuildRosterInfo(i);
				if name and name ~= me and (not onlineOnly or online) then
					table.insert(list, { name = name, online = online and true or false, rank = rankIndex or 99 });
				end
			end
			table.sort(list, function(a, b)
				if a.online ~= b.online then return a.online; end
				if a.rank ~= b.rank then return a.rank < b.rank; end
				return a.name < b.name;
			end);
		end
	elseif id == "friends" then
		onlineOnly = P.Setting("friendsOnlineOnly");
		for i = 1, GetNumFriends() do
			local name, level, class, area, connected, status = GetFriendInfo(i);
			if name and (not onlineOnly or connected) then
				table.insert(list, { name = name, online = connected and true or false });
			end
		end
		table.sort(list, function(a, b)
			if a.online ~= b.online then return a.online; end
			return a.name < b.name;
		end);
	end
	for _, item in ipairs(list) do item.gray = (item.online == false); end
	return list;
end

-- Called by the game each time the menu or one of its submenus opens.
function SEND:FillContacts()
	if UIDROPDOWNMENU_MENU_LEVEL == 2 then
		local id, page = Split(UIDROPDOWNMENU_MENU_VALUE);
		page = page or 1;
		for _, section in ipairs(SECTIONS) do
			if section.id == id then
				if id == "guild" and IsInGuild() and GetNumGuildMembers(true) == 0 then
					-- the list is still on its way; ask for it
					GuildRoster();
					Entry("The guild list is loading, open the menu again", nil, true);
					return;
				end
				local list = self:Section(id);
				if table.getn(list) == 0 then
					Entry(section.empty, nil, true);
					return;
				end
				local first = (page - 1) * PAGE + 1;
				local last = math.min(first + PAGE - 1, table.getn(list));
				for i = first, last do
					local item = list[i];
					Entry(item.name, Pick(item.name), false, false, item.gray and Gray() or nil);
				end
				if page > 1 then Entry("Back", nil, false, false, nil, id .. ":" .. (page - 1)); end
				if last < table.getn(list) then Entry("More", nil, false, false, nil, id .. ":" .. (page + 1)); end
				return;
			end
		end
		return;
	end

	-- the top level
	for _, section in ipairs(SECTIONS) do
		if section.id ~= "alts" or table.getn(P.Alts(UnitName("player"))) > 0 then
			Entry(section.title, nil, false, false, nil, section.id);
		end
	end
	local current = P.NormalizeName(SendMailNameEditBox:GetText());
	if current ~= "" and not P.IsFavorite(current) then
		Entry("Add \"" .. current .. "\" to favorites", function()
			local ok, message = P.AddFavorite(current);
			P.Print(message);
		end);
	end
end

function SEND:Build()
	if self.built then return; end
	self.built = true;

	local add = CreateFrame("Button", "PostieFavoriteAddButton", SendMailFrame, "UIPanelButtonTemplate");
	add:SetWidth(22);
	add:SetHeight(22);
	add:SetText("+");
	add:SetScript("OnClick", function()
		local ok, message = P.AddFavorite(SendMailNameEditBox:GetText());
		P.Print(message);
	end);
	P.Skin.Tooltip(add, "Add the name in the To field to your favorites");
	self.add = add;

	local dd = CreateFrame("Frame", "PostieContactsDropDown", SendMailFrame, "UIDropDownMenuTemplate");
	UIDropDownMenu_Initialize(dd, function() SEND:FillContacts(); end);
	UIDropDownMenu_SetWidth(70, dd);
	-- the game leaves very little room for the text; let it use the whole middle
	local labelField = getglobal("PostieContactsDropDownText");
	if labelField then labelField:SetWidth(64); end
	UIDropDownMenu_SetText("Contacts", dd);
	UIDropDownMenu_JustifyText("CENTER", dd);
	self.contacts = dd;

	self:Layout();

	if not self.hooked then
		-- Favorites come first in the name auto-completion; the game's own
		-- friends and guild completion follows unchanged.
		local gameAutocomplete = SendMailFrame_SendeeAutocomplete;
		SendMailFrame_SendeeAutocomplete = function()
			local text = SendMailNameEditBox:GetText();
			local length = string.len(text);
			if length > 0 then
				local lower = string.lower(text);
				for _, name in ipairs(P.Favorites()) do
					if string.find(string.lower(name), lower, 1, 1) == 1 then
						SendMailNameEditBox:SetText(name);
						SendMailNameEditBox:HighlightText(length, -1);
						return;
					end
				end
			end
			gameAutocomplete();
		end

		-- The game asks before sending money but not before sending an
		-- item Cash on Delivery.
		local gameSendClick = SendMailMailButton_OnClick;
		SendMailMailButton_OnClick = function()
			if P.Setting("confirmCOD") and SendMailCODButton:GetChecked()
					and MoneyInputFrame_GetCopper(SendMailMoney) > 0 then
				StaticPopup_Show("POSTIE_SEND_COD", SendMailNameEditBox:GetText());
				return;
			end
			gameSendClick();
		end

		StaticPopupDialogs["POSTIE_SEND_COD"] = {
			text = "Send this item Cash on Delivery to |cff33ccff%s|r for",
			button1 = TEXT(ACCEPT),
			button2 = TEXT(CANCEL),
			OnAccept = function()
				SetSendMailCOD(MoneyInputFrame_GetCopper(SendMailMoney));
				SendMailFrame_SendMail();
			end,
			OnCancel = function() SendMailMailButton:Enable(); end,
			OnShow = function()
				MoneyFrame_Update(this:GetName() .. "MoneyFrame", MoneyInputFrame_GetCopper(SendMailMoney));
			end,
			hasMoneyFrame = 1,
			timeout = 0,
			hideOnEscape = 1,
		};
		self.hooked = true;
	end

	self:RecordAlt();
end

-- Where the add button and the menu stand, in the band at the top of Send
-- Mail.  The inbox passes on where that is, for it knows where the logo is
-- and where the window begins; before that they stand as with the game's
-- look, to the right of the logo.  (x, y) is the add button, menuY the
-- menu's top.
function SEND:Layout(x, y, menuY)
	if not self.add then return; end
	if not x then x, y, menuY = 174, -5, 0; end
	self.add:ClearAllPoints();
	self.add:SetPoint("TOPLEFT", SendMailFrame, "TOPLEFT", x, y);
	self.contacts:ClearAllPoints();
	self.contacts:SetPoint("TOPLEFT", SendMailFrame, "TOPLEFT", x + 26, menuY);
end

function SEND:Skin()
	if self.skinned or not self.contacts then return; end
	self.skinned = true;
	P.Skin.Button(self.add);
	P.Skin.DropDown(self.contacts);
end

-- Remember this character so the others can pick it as a recipient.
function SEND:RecordAlt()
	local name = UnitName("player");
	if not name or name == "" or name == UNKNOWN then return; end
	local realm = "";
	if GetRealmName then realm = GetRealmName() or ""; end
	local faction = "";
	if UnitFactionGroup then faction = UnitFactionGroup("player") or ""; end
	P.db.chars[realm .. "|" .. faction .. "|" .. name] = { name = name, realm = realm, faction = faction };
end
