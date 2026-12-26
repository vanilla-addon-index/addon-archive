-- Priest Companion
-- Options Panel
-- Native Vanilla tabs inspired by Puppeteer's settings navigation.

local PC = PriestCompanion
local mainFrame = PC.UI.MainFrame

if not mainFrame then
    return
end

--------------------------------------------------
-- Options Container
--------------------------------------------------

local panel = CreateFrame(
    "Frame",
    "PriestCompanionOptionsPanel",
    mainFrame
)

panel:SetPoint(
    "TOPLEFT",
    mainFrame,
    "TOPLEFT",
    25,
    -55
)

panel:SetPoint(
    "BOTTOMRIGHT",
    mainFrame,
    "BOTTOMRIGHT",
    -25,
    25
)

-- The tabbed inner frame owns the border. This panel follows the main window.

PC.UI.OptionsPanel = panel
panel.ActiveSection = "general"

--------------------------------------------------
-- Secondary Tabs
--------------------------------------------------

local sectionButtons = {}

local function CreateSectionTab(id, label, index, previous)
    local button = CreateFrame(
        "Button",
        "PriestCompanionOptionsPanelTab" .. tostring(index),
        panel,
        "TabButtonTemplate"
    )

    button:SetText(label)
    button:SetHeight(22)
    button:RegisterForClicks("LeftButtonUp")
    PanelTemplates_TabResize(0, button)
    button:ClearAllPoints()

    if previous then
        button:SetPoint("LEFT", previous, "RIGHT", 0, 0)
    else
        -- The buttons sit directly on the inner content border.
        -- Inner content top is 28px from panel top.
        button:SetPoint(
            "TOPLEFT",
            panel,
            "TOPLEFT",
            15,
            -6
        )
    end

    button:SetScript(
        "OnClick",
        function()
            panel.SelectSection(id)
            PlaySound("igMainMenuOptionCheckBoxOn")
        end
    )

    sectionButtons[id] = button
    return button
end

local generalTab = CreateSectionTab("general", "General", 1)
local announcerTab = CreateSectionTab(
    "announcer", "Announcer", 2, generalTab
)
local toolsTab = CreateSectionTab(
    "tools", "Tools", 3, announcerTab
)
CreateSectionTab("mods", "Mods", 4, toolsTab)

PanelTemplates_SetNumTabs(panel, 4)

--------------------------------------------------
-- Shared Content Background
--------------------------------------------------

local content = CreateFrame(
    "Frame",
    nil,
    panel
)

content:SetPoint(
    "TOPLEFT",
    panel,
    "TOPLEFT",
    10,
    -28
)

content:SetPoint(
    "BOTTOMRIGHT",
    panel,
    "BOTTOMRIGHT",
    -10,
    12
)

content:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 11,
    edgeSize = 11,
    insets = {
        left = 4,
        right = 4,
        top = 4,
        bottom = 4
    }
})

content:SetBackdropColor(0.09, 0.09, 0.19, 0.94)
content:SetBackdropBorderColor(0.58, 0.58, 0.65, 1)

PC.UI.OptionsContent = content

-- Keep the tab textures above the content frame border.
local sectionID
local tabButton
for sectionID, tabButton in pairs(sectionButtons) do
    tabButton:SetFrameLevel(content:GetFrameLevel() + 2)
end

--------------------------------------------------
-- General Content
--------------------------------------------------

local general = CreateFrame("Frame", nil, content)
general:SetAllPoints(content)

local function CreateLabel(parent, text, x, y, width, font)
    local label = parent:CreateFontString(
        nil,
        "OVERLAY",
        font or "GameFontHighlightSmall"
    )

    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetText(text)

    return label
end

CreateLabel(general, "Priest Companion", 16, -14, 390, "GameFontNormal")
CreateLabel(general, "Priest tools, healing trackers and announcements for Vanilla WoW.",
    18, -41, 390)
local versionLabel = CreateLabel(general, "Addon Version", 18, -68, 390)
local flavorLabel = CreateLabel(general, "Client Flavor", 18, -88, 390)
CreateLabel(general, "Getting started", 18, -114, 390, "GameFontNormalSmall")
CreateLabel(general, "Open with /priest or /pc, or use the minimap button. Enable and configure the modules you want in the sections below.",
    18, -134, 390)

local function CreateShortcut(id, title, summary, details, x, y)
    local shortcut = CreateFrame("Button", nil, general)
    shortcut:SetWidth(190); shortcut:SetHeight(48)
    shortcut:SetPoint("TOPLEFT", general, "TOPLEFT", x, -y)
    shortcut:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 8, edgeSize = 9,
        insets = {left = 3, right = 3, top = 3, bottom = 3}
    })
    shortcut:SetBackdropColor(0.04, 0.04, 0.09, 0.8)
    shortcut:SetBackdropBorderColor(0.45, 0.45, 0.55, 1)
    CreateLabel(shortcut, title, 9, -6, 172, "GameFontNormalSmall")
    CreateLabel(shortcut, summary, 9, -22, 172)
    shortcut:SetScript("OnClick", function()
        if GameTooltip then GameTooltip:Hide() end
        panel.SelectSection(id)
    end)
    shortcut:SetScript("OnEnter", function()
        shortcut:SetBackdropBorderColor(0.9, 0.75, 0.3, 1)
        if GameTooltip then
            GameTooltip:SetOwner(shortcut, "ANCHOR_RIGHT")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(details, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    shortcut:SetScript("OnLeave", function()
        shortcut:SetBackdropBorderColor(0.45, 0.45, 0.55, 1)
        if GameTooltip then GameTooltip:Hide() end
    end)
    return shortcut
end
CreateShortcut("announcer", "Announcer", "Spell, mana and survival alerts.",
    "Configure independent Fear Ward, Resurrection, Mana and Aggro / Near Death / Death announcements and their channels.", 16, 174)
CreateShortcut("tools", "Tools", "Assistants, trackers and mana items.",
    "Configure Resurrection Assistant, Book of Prayer, Shield Tracker, Auto Mana and Fear Ward Assistant.", 216, 174)
CreateShortcut("mods", "Mods", "Extensions and compatibility.",
    "Inspect optional client extensions and the capabilities available to this client. Modules keep their existing fallback behavior where supported.", 16, 230)

-- Account-wide launcher visibility; independent from module Enable settings.
local minimapBox = CreateFrame("CheckButton", "PriestCompanionMinimapVisible",
    general, "UICheckButtonTemplate")
minimapBox:SetWidth(24)
minimapBox:SetHeight(24)
minimapBox:SetPoint("TOPLEFT", general, "TOPLEFT", 14, -300)
local minimapLabel = CreateLabel(general, "Show minimap button", 44, -305, 180)
minimapBox:SetScript("OnClick", function()
    local launcher = PC.UI.MinimapButton
    if launcher then
        launcher.SetShownOption(this:GetChecked() == 1 or this:GetChecked() == true)
    end
end)
local minimapLock = CreateFrame("CheckButton", "PriestCompanionMinimapLocked",
    general, "UICheckButtonTemplate")
minimapLock:SetWidth(24)
minimapLock:SetHeight(24)
minimapLock:SetPoint("TOPLEFT", general, "TOPLEFT", 230, -300)
CreateLabel(general, "Lock position", 260, -305, 150)
minimapLock:SetScript("OnClick", function()
    local launcher = PC.UI.MinimapButton
    if launcher then
        launcher.SetLockedOption(this:GetChecked() == 1 or this:GetChecked() == true)
    end
end)
local minimapReset = CreateFrame("Button", "PriestCompanionMinimapReset",
    general, "UIPanelButtonTemplate")
minimapReset:SetWidth(170)
minimapReset:SetHeight(23)
minimapReset:SetPoint("TOPLEFT", general, "TOPLEFT", 18, -334)
minimapReset:SetText("Reset minimap position")
minimapReset:SetScript("OnClick", function()
    local launcher = PC.UI.MinimapButton
    if launcher then launcher.ResetPosition() end
end)

function general.Refresh()
    local launcher = PC.UI.MinimapButton
    minimapBox:SetChecked((not launcher or launcher.GetShownOption()) and 1 or nil)
    minimapLock:SetChecked(launcher and launcher.GetLockedOption() and 1 or nil)
    versionLabel:SetText(
        "Addon Version: " ..
        tostring(PC.version or "unknown")
    )

    flavorLabel:SetText(
        "Client Flavor: " ..
        tostring(
            (PC.Environment and PC.Environment.flavor)
            or "unknown"
        )
    )
end

--------------------------------------------------
-- Page Switching
--------------------------------------------------

function panel.SelectSection(id)
    -- Compatibility for old callers that opened Options > Tracker.
    -- The Tracker page is now nested below Options > Tools.
    if id == "advanced" or id == "tracker" then
        id = "tools"
        local toolPanel = PC.UI.ToolsPanel
        if toolPanel then toolPanel.ActiveSubTab = "tracker" end
    end

    if id ~= "announcer" and id ~= "tools"
    and id ~= "mods" then
        id = "general"
    end
    panel.ActiveSection = id

    general:Hide()

    local mods = PC.UI.EnvironmentPanel
    local announcer = PC.UI.AnnouncerPanel
    local tools = PC.UI.ToolsPanel
    if mods then mods:Hide() end
    if announcer then announcer:Hide() end
    if tools then tools:Hide() end

    local selected
    if id == "general" then
        selected = general
    elseif id == "announcer" then
        selected = announcer
    elseif id == "tools" then
        selected = tools
    else
        selected = mods
    end
    if selected then
        selected:Show()
        if type(selected.Refresh) == "function" then
            selected.Refresh()
        end
    end

    if id == "announcer" then
        PanelTemplates_SetTab(panel, 2)
    elseif id == "tools" then
        PanelTemplates_SetTab(panel, 3)
    elseif id == "mods" then
        PanelTemplates_SetTab(panel, 4)
    else
        PanelTemplates_SetTab(panel, 1)
    end
end

function panel.Refresh()
    panel.SelectSection(panel.ActiveSection)
end

panel:SetScript(
    "OnShow",
    function()
        panel.Refresh()
    end
)

-- Mods and Tools content are attached by their UI files later in the TOC.
general:Hide()
