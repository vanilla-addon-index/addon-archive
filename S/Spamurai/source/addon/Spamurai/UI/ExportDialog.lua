-- The export page: the chosen messages as text in an edit box, ready to copy.
-- Add-on Lua in this client cannot write files, so the text is selected and
-- the player copies it with Ctrl+C. Long text comes in parts.
local S = Spamurai;
local U = S.Util;
local L = S.L;
local B = S.Build;
local ED = {};
S.ExportDialog = ED;

ED.format = "plain";
ED.keepLinks = false;

function ED.Build()
	if ED.frame then return; end
	local UI = S.UI;
	local frame = CreateFrame("Frame", "SpamuraiExport", UI.frame);
	ED.frame = frame;
	frame:SetWidth(UI.CONTENT_W);
	frame:SetHeight(UI.CONTENT_H);
	frame:SetPoint("TOPLEFT", UI.frame, "TOPLEFT", UI.CONTENT_X, UI.CONTENT_Y);
	frame:SetFrameLevel(UI.frame:GetFrameLevel() + 4);
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	});
	frame:SetBackdropColor(0, 0, 0, 1);
	frame:EnableMouse(true);
	frame:Hide();

	ED.title=B.Heading(frame, L.ExportTitle, 0, 0, 300);
	B.Label(frame, L.Format, 300, 0, 46, 22);
	ED.menu = B.DropDownAction(frame, 346, 0, 110, { { "plain", L.FormatPlain }, { "csv", L.FormatCsv } });
	ED.menu.spamuraiOnPick = function(value)
		ED.format = value or "plain";
		ED:Update();
	end;

	ED.links = CreateFrame("CheckButton", "SpamuraiExportLinks", frame, "UICheckButtonTemplate");
	ED.links:SetWidth(22);
	ED.links:SetHeight(22);
	ED.links:SetPoint("TOPLEFT", frame, "TOPLEFT", 474, -1);
	getglobal("SpamuraiExportLinksText"):SetText(L.KeepLinks);
	getglobal("SpamuraiExportLinksText"):SetWidth(280);
	ED.links.spamuraiKind = "check";
	table.insert(B.controls, ED.links);
	ED.links:SetChecked(nil);
	ED.links:SetScript("OnClick", function()
		ED.keepLinks = this:GetChecked() and true or false;
		ED:Update();
	end);
	S.Skin.Tooltip(ED.links, L.KeepLinksTip);

	ED.info = B.Text(frame, "GameFontHighlightSmall", "", UI.CONTENT_W, 18);
	ED.info:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -50);
	ED.info:SetJustifyH("LEFT");

	local back = frame:CreateTexture("SpamuraiExportBack", "BACKGROUND");
	back:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -72);
	back:SetWidth(UI.CONTENT_W - 8);
	back:SetHeight(324);
	back:SetTexture(0, 0, 0, 1);

	ED.scroll=CreateFrame("ScrollFrame","SpamuraiExportScroll",frame,"UIPanelScrollFrameTemplate");
	S.Skin.Scrollbar(ED.scroll);
	ED.scroll:SetPoint("TOPLEFT",frame,"TOPLEFT",6,-74); ED.scroll:SetWidth(UI.CONTENT_W-38); ED.scroll:SetHeight(320);
	ED.box = CreateFrame("EditBox", "SpamuraiExportBox", ED.scroll);
	ED.box:SetWidth(UI.CONTENT_W - 48);
	ED.box:SetHeight(320);
	ED.box:SetPoint("TOPLEFT", ED.scroll, "TOPLEFT", 0, 0);
	ED.box:SetMultiLine(true);
	ED.box:SetMaxLetters(0);
	ED.box:SetAutoFocus(false);
	ED.box:SetFontObject("GameFontHighlightSmall");
	ED.box:SetTextInsets(6, 6, 6, 6);
	ED.box:SetText("");
	ED.box:SetScript("OnEscapePressed", function() this:ClearFocus(); end);
	ED.box:SetScript("OnEditFocusGained", function() this:HighlightText(); end);
	ED.scroll:SetScrollChild(ED.box);
	ED.box:EnableMouseWheel(true);
	ED.box:SetScript("OnMouseWheel",function()
		ED.scroll:UpdateScrollChildRect();
		ED.scroll:SetVerticalScroll(math.max(0,math.min(ED.scroll:GetVerticalScrollRange(),ED.scroll:GetVerticalScroll()-(arg1 or 0)*42)));
	end);
	ED.box:SetScript("OnCursorChanged",function()
		if ED.updating or type(arg2)~="number" then return; end
		local y=-arg2; local offset=ED.scroll:GetVerticalScroll();
		if y<offset then ED.scroll:SetVerticalScroll(math.max(0,y));
		elseif y+(arg4 or 14)>offset+320 then ED.scroll:SetVerticalScroll(math.max(0,y+(arg4 or 14)-320)); end
	end);
	frame:SetScript("OnHide",function() ED.box:ClearFocus(); end);

	ED.previous = B.Button(frame, 4, -404, 100, 22, L.Previous, function()
		ED.part = ED.part - 1;
		ED:Update();
	end);
	ED.next = B.Button(frame, 110, -404, 100, 22, L.Next, function()
		ED.part = ED.part + 1;
		ED:Update();
	end);
	ED.select=B.Button(frame,216,-404,130,22,"Select text / Ctrl+C",function()
		ED.updating=true; ED.box:SetFocus(); ED.box:HighlightText(); ED.scroll:SetVerticalScroll(0); ED.updating=false;
	end);
	ED.back=B.Button(frame, UI.CONTENT_W - 104, -404, 100, 22, L.Back, function()
		ED.Close();
	end);
	B.Note(frame, L.ExportCopy .. "\n" .. L.ExportCsvNote, 0, -432, UI.CONTENT_W);
end

function ED:Update()
	if table.getn(ED.records) == 0 then
		ED.box:SetText("");
		ED.info:SetText(L.ExportEmpty);
		ED.previous:Disable();
		ED.next:Disable();
		return;
	end
	local meta = { realm = S.Init.RealmName(), char = S.Init.PlayerName() };
	local text;
	if ED.format == "csv" then
		text = S.Export.csv(ED.records, meta);
	else
		text = S.Export.plain(ED.records, meta, ED.keepLinks);
	end
	-- Keep ordinary player conversations in one copy operation. Very large
	-- archives retain bounded parts instead of putting unbounded text in the UI.
	ED.chunks = ED.scope and string.len(text)<=60000 and {text} or S.Export.chunks(text);
	local parts = table.getn(ED.chunks);
	if ED.part > parts then ED.part = parts; end
	if ED.part < 1 then ED.part = 1; end
	local piece = ED.chunks[ED.part] or "";
	ED.updating=true;
	ED.box:SetText(piece);
	local lines=0;
	for line in string.gfind(piece.."\n","([^\n]*)\n") do lines=lines+math.max(1,math.ceil(string.len(line)/95)); end
	ED.box:SetHeight(math.max(320,lines*14+16));
	ED.scroll:UpdateScrollChildRect(); ED.box:SetFocus(); ED.box:HighlightText(); ED.scroll:SetVerticalScroll(0);
	ED.updating=false;
	local characters = 0;
	for i = 1, parts do characters = characters + string.len(ED.chunks[i]); end
	ED.info:SetText(string.format(L.ExportPart, table.getn(ED.records), characters, ED.part, parts));
	ED.title:SetText(ED.scope or L.ExportTitle);
	if ED.part <= 1 then ED.previous:Disable(); else ED.previous:Enable(); end
	if ED.part >= parts then ED.next:Disable(); else ED.next:Enable(); end
	ED.menu.spamuraiValue = ED.format;
	B.ShowDropDown(ED.menu);
end

function ED.Open(records,scope)
	S.UI.Build();
	ED.Build();
	ED.records = {};
	for i = 1, table.getn(records or {}) do ED.records[i] = records[i]; end
	ED.part = 1;
	ED.scope=scope;
	for _, page in pairs(S.UI.pages) do page:Hide(); end
	ED.frame:Show();
	ED:Update();
end

function ED.Close()
	ED.frame:Hide();
	S.UI.SetTab(S.UI.current);
end
