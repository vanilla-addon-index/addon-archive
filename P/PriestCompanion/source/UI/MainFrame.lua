-- Priest Companion
-- Main Frame

local PC = PriestCompanion

--------------------------------------------------
-- Layout
--------------------------------------------------

local FRAME_WIDTH = 520
local FRAME_HEIGHT = 480

--------------------------------------------------
-- Main Frame
--------------------------------------------------

local frame =
    CreateFrame(
        "Frame",
        "PriestCompanionMainFrame",
        UIParent
    )

frame:SetWidth(
    FRAME_WIDTH
)

frame:SetHeight(
    FRAME_HEIGHT
)

frame:SetPoint(
    "CENTER",
    UIParent,
    "CENTER",
    0,
    0
)

frame:SetFrameStrata(
    "DIALOG"
)

frame:SetBackdrop({
    bgFile =
        "Interface\\DialogFrame\\UI-DialogBox-Background",

    edgeFile =
        "Interface\\DialogFrame\\UI-DialogBox-Border",

    tile = true,
    tileSize = 32,
    edgeSize = 32,

    insets = {
        left = 11,
        right = 12,
        top = 12,
        bottom = 11
    }
})

frame:SetMovable(true)
frame:EnableMouse(true)

frame:RegisterForDrag(
    "LeftButton"
)

frame:SetScript(
    "OnDragStart",
    function()
        this:StartMoving()
    end
)

frame:SetScript(
    "OnDragStop",
    function()
        this:StopMovingOrSizing()
    end
)

frame:Hide()

PC.UI.MainFrame = frame

--------------------------------------------------
-- Decorated Title (Vanilla dialog header)
--------------------------------------------------

-- Match the compact title plaque used in Puppeteer's settings frame.
-- The full 256x64 atlas has large transparent sides; crop the plaque.
local titleFrame = CreateFrame("Frame", nil, frame)
titleFrame:SetWidth(190)
titleFrame:SetHeight(38)
titleFrame:SetPoint("TOP", frame, "TOP", 0, 12)

local titleTexture = titleFrame:CreateTexture(nil, "ARTWORK")
titleTexture:SetTexture(
    "Interface\\DialogFrame\\UI-DialogBox-Header"
)
titleTexture:SetTexCoord(
    58 / 256,
    197 / 256,
    0,
    40 / 64
)
titleTexture:SetAllPoints(titleFrame)

local title = titleFrame:CreateFontString(
    nil,
    "OVERLAY",
    "GameFontNormal"
)
title:SetPoint("CENTER", titleFrame, "CENTER", 0, 0)
title:SetText("Priest Companion")

--------------------------------------------------
-- Close Button
--------------------------------------------------

local closeButton =
    CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelCloseButton"
    )

closeButton:SetPoint(
    "TOPRIGHT",
    frame,
    "TOPRIGHT",
    -5,
    -5
)

closeButton:SetScript(
    "OnClick",
    function()
        this:GetParent():Hide()
    end
)

--------------------------------------------------
-- ESC closes the window
--------------------------------------------------

table.insert(
    UISpecialFrames,
    "PriestCompanionMainFrame"
)

--------------------------------------------------
-- Options
--------------------------------------------------

local optionsTab = CreateFrame(
    "Button",
    "PriestCompanionMainFrameTab1",
    frame,
    "CharacterFrameTabButtonTemplate"
)
optionsTab:SetText("Options")
PanelTemplates_TabResize(0, optionsTab)
optionsTab:ClearAllPoints()
optionsTab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 6)

PanelTemplates_SetNumTabs(frame, 1)
PanelTemplates_SetTab(frame, 1)

function PC.UI.OpenOptions(section)
    local panel = PC.UI.OptionsPanel
    if section and panel then
        if frame:IsShown() then
            panel.SelectSection(section)
        else
            panel.ActiveSection = section
        end
    end
    frame:Show()
end
