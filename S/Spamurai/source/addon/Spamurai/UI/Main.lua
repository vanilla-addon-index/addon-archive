-- The main window with its four tabs: History, Filters, Settings, About.
-- It is built the first time it opens, when pfUI and Prat have long loaded.
local S = Spamurai;
local U = S.Util;
local L = S.L;
local B = S.Build;
local UI = S.UI;

UI.W, UI.H = 984, 574;
UI.CONTENT_X, UI.CONTENT_Y = 188, -72;
UI.CONTENT_W, UI.CONTENT_H = 776, 462;

UI.TABS = { "history", "filters", "whispers", "settings", "about" };
UI.TAB_LABELS = { history = L.TabHistory, filters = L.TabFilters, whispers = L.WhisperSection, settings = L.Settings, about = L.TabAbout };
UI.MODULES = { history = "HistoryTab", filters = "FiltersTab", whispers = "WhispersTab", settings = "SettingsTab", about = "AboutTab" };
UI.current = "history";

function UI.Build()
	if UI.frame then return; end
	local frame = CreateFrame("Frame", "SpamuraiFrame", UIParent);
	UI.frame = frame;
	frame:SetWidth(UI.W);
	frame:SetHeight(UI.H);
	-- above the panels of the game, below menus, tooltips and the game's
	-- own confirmation dialogs
	frame:SetFrameStrata("DIALOG");
	frame:SetMovable(true);
	frame:EnableMouse(true);
	frame:SetClampedToScreen(true);
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	});
	frame:SetBackdropColor(0, 0, 0, 0.95);
	frame:SetBackdropBorderColor(.36,.29,.17,1);
	local background=frame:CreateTexture(nil,"BACKGROUND");
	background:SetPoint("TOPLEFT",frame,"TOPLEFT",5,-5); background:SetWidth(UI.W-10); background:SetHeight(UI.H-10); background:SetTexture(.071,.071,.071,1);
	S.Skin.Panel(frame,12,-64,154,472);
	S.Skin.Panel(frame,176,-64,UI.CONTENT_W+24,472);
	local logo = frame:CreateTexture("SpamuraiHeaderLogo","OVERLAY");
	logo:SetTexture(S.LOGO_TEXTURE); logo:SetTexCoord(0,1,0,S.LOGO_ROWS/S.LOGO_HEIGHT);
	logo:SetPoint("TOPLEFT",frame,"TOPLEFT",18,-8); logo:SetWidth(146); logo:SetHeight(49);
	frame:Hide();
	local drag=CreateFrame("Frame","SpamuraiDragHandle",frame);
	UI.dragHandle=drag; drag:SetPoint("TOPLEFT",frame,"TOPLEFT",180,-2); drag:SetWidth(UI.W-420); drag:SetHeight(54);
	drag:EnableMouse(true); drag:RegisterForDrag("LeftButton");
	drag:SetScript("OnDragStart", function() frame:StartMoving(); end);
	drag:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing();
		UI.SavePosition();
		UI.RestorePosition();
	end);
	frame:SetScript("OnHide", function() frame:StopMovingOrSizing(); UI.SavePosition(); end);

	local title = frame:CreateFontString("SpamuraiTitle", "OVERLAY", "GameFontNormalLarge");
	title:SetPoint("TOPLEFT", frame, "TOPLEFT", UI.CONTENT_X, -16);
	title:SetText(L.Title);
	title:SetTextColor(.85,.67,.33);
	local tagline = frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");
	tagline:SetPoint("LEFT",title,"RIGHT",18,0); tagline:SetText(L.Tagline);
	UI.status = frame:CreateFontString("SpamuraiStatusLine", "OVERLAY", "GameFontHighlightSmall");
	UI.status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 14);
	UI.status:SetWidth(440); UI.status:SetJustifyH("LEFT");
	UI.status:SetHeight(16);
	UI.totals=frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");
	UI.totals:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-20,14); UI.totals:SetWidth(440); UI.totals:SetHeight(16); UI.totals:SetJustifyH("RIGHT");

	local close = CreateFrame("Button", "SpamuraiCloseButton", frame, "UIPanelCloseButton");
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0);
	close:SetScript("OnClick", function() UI.Hide(); end);
	UI.smaller=B.Button(frame,UI.W-232,-18,60,22,"Smaller",function() UI.ChangeScale(-0.05); end);
	UI.larger=B.Button(frame,UI.W-168,-18,60,22,"Larger",function() UI.ChangeScale(0.05); end);
	UI.center=B.Button(frame,UI.W-104,-18,60,22,"Center",function() UI.ResetPosition(); end);

	UI.tabs, UI.pages = {}, {};
	for i = 1, table.getn(UI.TABS) do
		local key = UI.TABS[i];
		local tab = CreateFrame("Button", "SpamuraiTab" .. key, frame, "UIPanelButtonTemplate");
		tab:SetWidth(138);
		tab:SetHeight(34);
		tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -78-(i-1)*44);
		tab:SetText(UI.TAB_LABELS[key]);
		tab:SetScript("OnClick", function() UI.SetTab(key); end);
		UI.tabs[key] = tab;
		local page = CreateFrame("Frame", "SpamuraiPage" .. key, frame);
		page:SetWidth(UI.CONTENT_W);
		page:SetHeight(UI.CONTENT_H);
		page:SetPoint("TOPLEFT", frame, "TOPLEFT", UI.CONTENT_X, UI.CONTENT_Y);
		page:Hide();
		UI.pages[key] = page;
		local module = S[UI.MODULES[key]];
		if module and module.Build then module.Build(page); end
	end

	-- the game's list of windows that close on Escape
	if type(UISpecialFrames) == "table" then
		local there = false;
		for i = 1, table.getn(UISpecialFrames) do
			if UISpecialFrames[i] == "SpamuraiFrame" then there = true; end
		end
		if not there then table.insert(UISpecialFrames, "SpamuraiFrame"); end
	end

	S.Skin.Window(frame);
	S.Skin.All();
	frame:SetScript("OnUpdate",function()
		if (UI.lastStatus or 0)+1<GetTime() then UI.lastStatus=GetTime(); UI.UpdateStatus(); end
	end);
end

-- one line under the title: the tagline, or what is not as usual
function UI.UpdateStatus()
	if not UI.status then return; end
	local text, r, g, b = L.ProtectionActive, .48,.78,.44;
	if S.Status.bypass or not S.Setting("filter.enabled") then
		text, r, g, b = L.BypassBanner, 1, 0.82, 0;
	elseif S.Status.sessionDisabled then
		text, r, g, b = L.ErrorPausedBanner, 1, 0.55, 0.25;
	elseif S.Status.errors > 0 then
		text, r, g, b = L.ErrorBanner, 1, 0.55, 0.25;
	end
	UI.status:SetText(text);
	UI.status:SetTextColor(r, g, b);
	if UI.totals then
		UI.totals:SetText(string.format(L.StatusTotals,S.Recorder and S.Recorder.stats.suppressed or 0,S.Archive and S.Archive:recordCount() or 0));
	end
end

function UI.SetTab(key)
	if S.ExportDialog and S.ExportDialog.frame then S.ExportDialog.frame:Hide(); end
	if not UI.pages[key] then key = "history"; end
	UI.current = key;
	for i = 1, table.getn(UI.TABS) do
		local name = UI.TABS[i];
		local tab = UI.tabs[name];
		if name == key then
			UI.pages[name]:Show();
			tab:LockHighlight();
			tab:GetFontString():SetTextColor(1, 0.82, 0);
			S.Skin.Selected(tab,true);
		else
			UI.pages[name]:Hide();
			tab:UnlockHighlight();
			tab:GetFontString():SetTextColor(1, 1, 1);
			S.Skin.Selected(tab,false);
		end
	end
	UI.UpdateStatus();
	local module = S[UI.MODULES[key]];
	if module and module.Refresh then module:Refresh(); end
end

function UI.ApplyScale()
	if not UI.frame then return; end
	if UI.frame:IsShown() then UI.SavePosition(); end
	local width,height=UIParent:GetWidth(),UIParent:GetHeight();
	local scale=S.Setting("ui.windowScale") or 1;
	if width and width>0 and height and height>0 then scale=math.min(scale,(width-16)/UI.W,(height-16)/UI.H); end
	UI.frame:SetScale(math.max(0.1,scale)); UI.RestorePosition();
end
function UI.ChangeScale(delta)
	S.SetSetting("ui.windowScale",(S.Setting("ui.windowScale") or 1)+delta);
	S.ApplySetting("ui.windowScale");
end

-- The place is saved in the screen's own units, so it is the same place at
-- every UI scale.
function UI.SavePosition()
	local frame = UI.frame;
	if not frame then return; end
	local left, bottom = frame:GetLeft(), frame:GetBottom();
	if not left or not bottom then return; end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale();
	S.SetSetting("ui.windowX", left * scale);
	S.SetSetting("ui.windowY", bottom * scale);
end

function UI.RestorePosition()
	local frame = UI.frame;
	local x, y = S.Setting("ui.windowX"), S.Setting("ui.windowY");
	local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale();
	frame:ClearAllPoints();
	if type(x) == "number" and type(y) == "number" then
		local width,height=UIParent:GetWidth(),UIParent:GetHeight();
		if width and width>0 and height and height>0 then
			x=math.max(8,math.min(x,width-UI.W*scale-8)); y=math.max(8,math.min(y,height-UI.H*scale-8));
		end
		frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x/scale, y/scale);
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0);
	end
end

function UI.ResetPosition()
	S.SetSetting("ui.windowX", nil);
	S.SetSetting("ui.windowY", nil);
	if UI.frame then UI.RestorePosition(); end
end

function UI.Show(tab)
	if not S.DB then return; end
	UI.Build();
	UI.ApplyScale();
	UI.RestorePosition();
	UI.SetTab(tab or UI.current);
	UI.frame:Show();
end

function UI.Hide()
	if UI.frame then UI.frame:Hide(); end
end

function UI.Toggle(tab)
	if UI.frame and UI.frame:IsShown() then
		UI.Hide();
	else
		UI.Show(tab);
	end
end

-- A setting changed: the controls show it again and the open tab is rebuilt.
function UI.Notify(path)
	B.Refresh(path);
	UI.UpdateStatus();
	if not UI.frame or not UI.frame:IsShown() then return; end
	local module = S[UI.MODULES[UI.current]];
	if module and module.Refresh then module:Refresh(); end
end

function UI.Refresh()
	UI.Notify(nil);
end
