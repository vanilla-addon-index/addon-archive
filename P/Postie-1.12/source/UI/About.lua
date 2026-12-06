-- The About tab: the Postie logo, who made the add-on, and for whom.
--
-- The window of this client is 384 x 512, and the game keeps its row of tabs
-- at the bottom of it.  Everything here is placed above that row.  Each
-- distance is measured from the top of the window.
local P = Postie;
local A = {};
P.About = A;

local PANEL = "PostieAboutFrame";

local LOGO = "Interface\\AddOns\\Postie\\Media\\Logo.tga";
local GUILD_LOGO = "Interface\\AddOns\\Postie\\Media\\ThunderClan.tga";

-- The Postie logo fills rows 33 to 222 of its 256-row picture (512 x 190).
local LOGO_TOP, LOGO_WIDTH, LOGO_HEIGHT = 64, 220, 82;
local RULE_TOP = 186;
local GUILD_TOP, GUILD_SIZE = 220, 116;      -- the picture is square

local LINE_HEIGHT = 16;

-- name, text, font, colour (nil is the font's own), distance from the top
local LINES = {
	{ "PostieAboutDeveloper", "Developed by Apollyx", "GameFontHighlight", nil, 158 },
	{ "PostieAboutDedicated", "Dedicated to", "GameFontNormalSmall", { 1, 0.82, 0 }, 198 },
	{ "PostieAboutNames", "Praxis & Noctisidus", "GameFontHighlight", nil, 346 },
	{ "PostieAboutWhole", "and the whole", "GameFontHighlightSmall", { 0.62, 0.62, 0.62 }, 364 },
	{ "PostieAboutGuild", "ThunderClan Warriors guild", "GameFontNormalSmall", { 1, 0.82, 0 }, 384 },
	{ "PostieAboutGame", "OctoWow", "GameFontHighlight", nil, 404 },
};

function A:Build()
	if self.built then return; end
	self.built = true;

	-- The page covers the whole window and lies over the game's two tabs,
	-- like the settings page.
	local panel = CreateFrame("Frame", PANEL, MailFrame);
	panel:SetWidth(384);
	panel:SetHeight(512);
	panel:SetPoint("TOPLEFT", MailFrame, "TOPLEFT", 0, 0);
	panel:Hide();
	self.panel = panel;

	-- the logo, large and in the middle at the top
	local logo = panel:CreateTexture("PostieAboutLogo", "OVERLAY");
	logo:SetTexture(LOGO);
	logo:SetTexCoord(0, 1, 33 / 256, 223 / 256);
	logo:SetWidth(LOGO_WIDTH);
	logo:SetHeight(LOGO_HEIGHT);
	logo:SetPoint("TOP", panel, "TOP", 0, -LOGO_TOP);
	self.logo = logo;

	-- a thin gold line between who made Postie and for whom
	local rule = panel:CreateTexture("PostieAboutRule", "OVERLAY");
	rule:SetTexture(1, 0.82, 0);
	rule:SetAlpha(0.4);
	rule:SetWidth(240);
	rule:SetHeight(1);
	rule:SetPoint("TOP", panel, "TOP", 0, -RULE_TOP);
	self.rule = rule;

	-- the guild's own logo, above the names of the guild
	local guild = panel:CreateTexture("PostieAboutGuildLogo", "OVERLAY");
	guild:SetTexture(GUILD_LOGO);
	guild:SetWidth(GUILD_SIZE);
	guild:SetHeight(GUILD_SIZE);
	guild:SetPoint("TOP", panel, "TOP", 0, -GUILD_TOP);
	self.guild = guild;

	self.lines = {};
	for _, line in ipairs(LINES) do
		local fs = panel:CreateFontString(line[1], "OVERLAY", line[3]);
		fs:SetPoint("TOP", panel, "TOP", 0, -line[5]);
		fs:SetHeight(LINE_HEIGHT);
		fs:SetJustifyH("CENTER");
		fs:SetJustifyV("MIDDLE");
		fs:SetText(line[2]);
		local colour = line[4];
		if colour then fs:SetTextColor(colour[1], colour[2], colour[3]); end
		table.insert(self.lines, fs);
	end
end

function A:Show()
	self:Build();
	self.panel:Show();
end

function A:Hide()
	if self.panel then self.panel:Hide(); end
end
