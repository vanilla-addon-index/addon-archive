-- /postie: settings and commands from the chat box.
local P = Postie;

local HELP = {
	"|cff33ccffPostie " .. Postie.version .. "|r commands:",
	"/postie open all|money|items  - open mail (same as the buttons)",
	"/postie stop                   - stop opening",
	"/postie options                - open the Postie settings tab",
	"/postie about                  - who made Postie, and for whom",
	"/postie logo check             - if the logo is missing: fill its place with a colour",
	"/postie tabs                   - how the six tabs were made to fit",
	"/postie layout                 - where Postie placed things, and on which frame level",
	"/postie select                 - tick mails to open only those",
	"/postie cod on|off             - skip Cash on Delivery items (on = skip)",
	"/postie auction on|off         - leave auction house mail alone",
	"/postie delete on|off          - delete emptied mails if the server keeps them (off = keep)",
	"/postie delay <seconds>        - pause between steps (0.1 to 10)",
	"/postie sendcod on|off         - ask before sending an item Cash on Delivery",
	"/postie guild online|all       - who the Guild menu shows",
	"/postie friends online|all     - who the Friends menu shows",
	"/postie sound on|off           - play a sound when mail arrives",
	"/postie sound test             - play the sound now",
	"/postie sound use <number>     - another sound, from the list of /postie sound",
	"/postie fav add|remove <name>  - edit the favorites",
	"/postie fav list               - show the favorites",
};

local function OnOff(value)
	value = string.lower(value or "");
	if value == "on" then return true; end
	if value == "off" then return false; end
	return nil;
end

local function ShowSettings()
	local settings = P.db.settings;
	P.Print(string.format("Cash on Delivery skipped: %s. Auction mail skipped: %s.",
		settings.skipCOD and "on" or "off", settings.skipAuction and "on" or "off"));
	P.Print(string.format("Pause between steps: %.1f seconds. Send COD confirmation: %s.",
		settings.delay, settings.confirmCOD and "on" or "off"));
	P.Print(string.format("Guild menu: %s. Friends menu: %s.",
		settings.guildOnlineOnly and "online members" or "all members",
		settings.friendsOnlineOnly and "online friends" or "all friends"));
	P.Print(string.format("Mail sound: %s (%s).",
		settings.soundOn and "on" or "off", tostring(settings.sound)));
end

-- How Postie fitted the six tabs in the window, for when it looks wrong.
local function ShowTabs()
	local fit = P.Tabs.fit;
	if not fit then
		P.Print("The tabs are not measured yet. Open the mailbox once.");
		return;
	end
	local parts = {};
	for _, id in ipairs(P.Tabs.ORDER) do
		local tab = getglobal("MailFrameTab" .. id);
		table.insert(parts, string.format("%s %d", tab:GetText(), tab:GetWidth()));
	end
	P.Print(string.format("Tabs (%s look): %s. Together %d pixels, %d apart; the row ends near %d of the window's 384.",
		fit.look, table.concat(parts, ", "), fit.width, fit.gap,
		fit.start + fit.width + (P.Tabs.COUNT - 1) * fit.gap));
end

-- Where Postie placed its things and on which frame level, for when
-- something is hidden or sticks out of the window.
local function ShowLayout()
	local ui = P.Inbox;
	local w = ui:Window();
	P.Print(string.format("Window as drawn: %g to %g across (middle %g), %g to %g down.",
		w.left, w.right, ui:CenterX(w), w.top, w.bottom));
	local band = ui:Band();
	P.Print(string.format("Title bar (the game's own window): from %g to %g, its middle line %g down.",
		band.left, band.right, band.middle));
	local frames = {
		{ "mailbox", MailFrame }, { "inbox", InboxFrame }, { "Postie header", ui.header },
	};
	if MailFrame.backdrop then table.insert(frames, { "mailbox skin", MailFrame.backdrop }); end
	if InboxFrame.backdrop then table.insert(frames, { "inbox skin", InboxFrame.backdrop }); end
	if P.Settings.panel then table.insert(frames, { "settings page", P.Settings.panel }); end
	if P.About.panel then table.insert(frames, { "about page", P.About.panel }); end
	local parts = {};
	for _, item in ipairs(frames) do
		table.insert(parts, item[1] .. " " .. item[2]:GetFrameLevel());
	end
	P.Print("Frame levels: " .. table.concat(parts, ", ") .. ".");
	local logo, status = ui.logo, ui.status;
	if logo and logo.IsShown then
		P.Print(string.format("Logo: %s, %g x %g, its middle at (%g, %g) in the frame. Status line: %s.",
			logo:IsShown() and "shown" or "hidden", logo:GetWidth() or 0, logo:GetHeight() or 0,
			ui.logoX or 0, ui.logoY or 0, status:IsShown() and "shown" or "hidden"));
	end
	if ui.measureError then P.Print("The game would not tell where a frame is: " .. ui.measureError); end
	if ui.layoutError then P.Print("The last layout stopped on an error: " .. ui.layoutError); end
	if not (ui.measureError or ui.layoutError) then P.Print("No error in the last layout."); end
end

function P.RegisterSlash()
	SLASH_POSTIE1 = "/postie";
	SlashCmdList["POSTIE"] = function(msg)
		local words = P.Words(msg);
		local cmd = string.lower(words[1] or "");
		local arg = words[2];
		local name;

		if cmd == "" then
			for _, line in ipairs(HELP) do P.Print(line); end
			ShowSettings();
		elseif cmd == "open" then
			local mode = string.lower(arg or "all");
			if mode == "selected" then
				P.Print("Use the Select button to open marked mails.");
			else
				P.Inbox:Start(mode == "attachments" and "items" or mode);
			end
		elseif cmd == "stop" then
			P.opener:Stop();
		elseif cmd == "select" then
			P.Inbox:SetSelectMode(not P.Inbox.selectMode);
		elseif cmd == "options" or cmd == "settings" or cmd == "config" then
			P.Tabs:Open("settings");
		elseif cmd == "about" then
			P.Tabs:Open("about");
		elseif cmd == "tabs" then
			ShowTabs();
		elseif cmd == "layout" then
			ShowLayout();
		elseif cmd == "logo" then
			if arg == "check" then
				P.Inbox:LogoCheck();
			else
				P.Inbox:LogoRestore();
			end
		elseif cmd == "cod" then
			local value = OnOff(arg);
			if value == nil then P.Print("Usage: /postie cod on|off (on = skip Cash on Delivery).");
			else P.db.settings.skipCOD = value; P.Print("Cash on Delivery items will " .. (value and "be skipped." or "be taken.")); end
		elseif cmd == "auction" then
			local value = OnOff(arg);
			if value == nil then P.Print("Usage: /postie auction on|off (on = leave auction mail alone).");
			else P.db.settings.skipAuction = value; P.Print("Auction mail will " .. (value and "be left alone." or "be opened.")); end
		elseif cmd == "delete" then
			local value = OnOff(arg);
			if value == nil then P.Print("Usage: /postie delete on|off (on = delete emptied mails).");
			else P.db.settings.deleteEmpty = value; P.Print("Emptied mails will " .. (value and "be deleted." or "be kept.")); end
		elseif cmd == "sendcod" then
			local value = OnOff(arg);
			if value == nil then P.Print("Usage: /postie sendcod on|off.");
			else P.db.settings.confirmCOD = value; P.Print("Sending Cash on Delivery will " .. (value and "ask first." or "not ask.")); end
		elseif cmd == "delay" then
			local value = tonumber(arg);
			if not value or value < 0.1 or value > 10 then
				P.Print("Usage: /postie delay <seconds>, from 0.1 to 10.");
			else
				P.db.settings.delay = value;
				P.Print(string.format("Pause between steps is now %.1f seconds.", value));
			end
		elseif cmd == "guild" then
			if arg == "online" then P.db.settings.guildOnlineOnly = true; P.Print("The Guild menu shows online members.");
			elseif arg == "all" then P.db.settings.guildOnlineOnly = false; P.Print("The Guild menu shows all members.");
			else P.Print("Usage: /postie guild online|all"); end
		elseif cmd == "friends" then
			if arg == "online" then P.db.settings.friendsOnlineOnly = true; P.Print("The Friends menu shows online friends.");
			elseif arg == "all" then P.db.settings.friendsOnlineOnly = false; P.Print("The Friends menu shows all friends.");
			else P.Print("Usage: /postie friends online|all"); end
		elseif cmd == "sound" then
			local value = OnOff(arg);
			if value ~= nil then
				P.db.settings.soundOn = value;
				P.Settings:ShowSound();
				P.Print("The sound for new mail is " .. (value and "on." or "off."));
				-- so that you hear what you turned on
				if value then P.Sound.Play(); end
			elseif arg == "test" then
				local played, err = P.Sound.Play();
				if played then
					P.Print("Playing " .. tostring(P.db.settings.sound) .. ".  If you hear nothing, this client cannot play that file.");
				else
					P.Print("Postie could not play its mail sound: " .. tostring(err));
				end
			elseif arg == "use" then
				local pick = tonumber(words[3]);
				if pick then pick = P.Sound.FILES[pick]; else pick = P.Sound.Path(words[3]) and words[3]; end
				if pick then
					P.Settings:SetSound(pick);
				else
					P.Print("Usage: /postie sound use <number>.  /postie sound lists the sounds.");
				end
			else
				local parts = {};
				for i, file in ipairs(P.Sound.FILES) do table.insert(parts, i .. ". " .. file); end
				P.Print(string.format("The sound for new mail is %s (%s), %s.",
					P.Sound.Label(P.db.settings.sound), tostring(P.db.settings.sound),
					P.db.settings.soundOn and "on" or "off"));
				P.Print("Sounds: " .. table.concat(parts, ", ") .. ".  /postie sound test plays it.");
			end
		elseif cmd == "fav" or cmd == "favorite" or cmd == "favorites" then
			name = words[3];
			for i = 4, table.getn(words) do name = name .. words[i]; end
			local sub = string.lower(arg or "");
			if sub == "add" then
				local ok, message = P.AddFavorite(name);
				P.Print(message);
			elseif sub == "remove" or sub == "delete" then
				local ok, message = P.RemoveFavorite(name);
				P.Print(message);
			elseif sub == "list" then
				local favorites = P.Favorites();
				if table.getn(favorites) == 0 then P.Print("No favorites yet. Type a name and press + on the Send Mail tab.");
				else P.Print("Favorites: " .. table.concat(favorites, ", ")); end
			else
				P.Print("Usage: /postie fav add|remove <name>, or /postie fav list");
			end
		else
			P.Print("Unknown command. Type /postie for the list.");
		end
	end
end
