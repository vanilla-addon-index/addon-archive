-- Priest Companion
-- Compact / expanded Book of Prayer HUD for Vanilla 1.12.
-- Movable and resizable from the edges while unlocked.

local PC = PriestCompanion
local windowLayout = PC.UI.FloatingWindowLayout
local Tracker = PC.Modules.PrayerTracker

if not Tracker then
    return
end

--------------------------------------------------
-- Window
--------------------------------------------------

local frame = CreateFrame(
    "Frame",
    "PriestCompanionPrayerTrackerFrame",
    UIParent
)

PC.UI.PrayerTracker = frame

frame:SetFrameStrata("MEDIUM")
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")

if type(frame.SetResizable) == "function" then
    frame:SetResizable(true)
end

if type(frame.SetClampedToScreen) == "function" then
    frame:SetClampedToScreen(true)
end

frame:SetWidth(windowLayout.compactWidth)
frame:SetHeight(windowLayout.compactHeight)
frame:SetPoint("CENTER", UIParent, "CENTER", 0, -150)

frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 13,
    insets = {
        left = 4,
        right = 4,
        top = 4,
        bottom = 4
    }
})
frame:SetBackdropColor(0.04, 0.04, 0.09, 0.95)
frame:SetBackdropBorderColor(0.55, 0.55, 0.67, 1)
frame:Hide()

-- Keep all content in a fixed logical layout. When the user resizes the
-- outer window, scale this inner frame (including icons and font strings)
-- instead of enforcing large minimum dimensions for every text element.
local visual = CreateFrame("Frame", nil, frame)
visual:SetPoint("CENTER", frame, "CENTER", 0, 0)
visual:SetWidth(windowLayout.compactWidth)
visual:SetHeight(windowLayout.compactHeight)
visual:EnableMouse(false)

local title = visual:CreateFontString(
    nil,
    "OVERLAY",
    "GameFontNormal"
)
title:SetPoint("TOP", visual, "TOP", 0, -9)
title:SetText("Book of Prayer")

local currentIcon = visual:CreateTexture(
    nil,
    "ARTWORK"
)
currentIcon:SetWidth(36)
currentIcon:SetHeight(36)
currentIcon:SetPoint(
    "TOP",
    visual,
    "TOP",
    0,
    -25
)

local previousIcon = visual:CreateTexture(
    nil,
    "ARTWORK"
)
previousIcon:SetWidth(36)
previousIcon:SetHeight(36)
previousIcon:SetPoint(
    "TOP",
    visual,
    "TOP",
    -43,
    -30
)

local currentName = visual:CreateFontString(
    nil,
    "OVERLAY",
    "GameFontHighlight"
)
currentName:SetWidth(170)
currentName:SetJustifyH("CENTER")
currentName:SetPoint(
    "TOP",
    currentIcon,
    "BOTTOM",
    0,
    -2
)

local previousName = visual:CreateFontString(
    nil,
    "OVERLAY",
    "GameFontHighlightSmall"
)
previousName:SetWidth(88)
previousName:SetJustifyH("CENTER")
previousName:SetTextColor(0.80, 0.80, 0.86)
previousName:SetPoint(
    "TOP",
    previousIcon,
    "BOTTOM",
    0,
    -2
)

local arrow = visual:CreateFontString(
    nil,
    "OVERLAY",
    "GameFontNormal"
)
arrow:SetPoint(
    "CENTER",
    visual,
    "TOP",
    0,
    -48
)
arrow:SetText(">")

-- Exact Nampower event values take priority; ClassicAPI estimates
-- retain a tilde and are not represented as measured mana gains.
local manaText = visual:CreateFontString(
    nil, "OVERLAY", "GameFontHighlight"
)
manaText:SetPoint("BOTTOM", visual, "BOTTOM", 0, 8)
manaText:SetWidth(194)
manaText:SetJustifyH("CENTER")
manaText:SetTextColor(0.40, 1.00, 0.50)
manaText:Hide()

--------------------------------------------------
-- Movement and Resizing
--------------------------------------------------

local lastMode = nil
local appliedGeometryRevision = nil
local appliedX = nil
local appliedY = nil
local previewActive = false
local resizing = false
local resizeDirection = nil
local resizeStartScale = nil

-- Preview contents are UI-only; the real cast history is never modified.
local previewState = {
    last = "Flash Heal",
    previous = "Renew",
    eligible = true,
    refundActual = 38
}

local previewLabel = frame:CreateFontString(
    nil, "OVERLAY", "GameFontNormalSmall"
)
previewLabel:SetPoint("BOTTOM", frame, "TOP", 0, 2)
previewLabel:SetText("PREVIEW")
previewLabel:SetTextColor(0.40, 0.75, 1.00)
previewLabel:Hide()
local edges = {}

local resizeHint = frame:CreateTexture(nil, "OVERLAY")
resizeHint:SetTexture(
    "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"
)
resizeHint:SetWidth(12)
resizeHint:SetHeight(12)
resizeHint:SetPoint(
    "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4
)

local function SaveGeometry(direction, startingScale)
    if Tracker.GetOption("locked") then return end

    local centerX, centerY = frame:GetCenter()
    local parentX, parentY = UIParent:GetCenter()

    if centerX and parentX and centerY and parentY then
        local x = centerX - parentX
        local y = centerY - parentY

        if direction then
            -- Resizing changes the anchoring edge. After snapping to a
            -- proportional scale, restore the just-saved center.
            appliedX, appliedY = nil, nil
            Tracker.SaveGeometry(
                x, y, frame:GetWidth(), frame:GetHeight(),
                direction, startingScale
            )
        else
            appliedX, appliedY = x, y
            Tracker.SaveGeometry(x, y)
        end
    end
end

frame:SetScript(
    "OnDragStart",
    function()
        if not Tracker.GetOption("locked") then
            frame:StartMoving()
        end
    end
)

frame:SetScript(
    "OnDragStop",
    function()
        frame:StopMovingOrSizing()
        SaveGeometry()
    end
)

-- Eight edge/corner hit regions allow resizing similar to desktop windows.
local function CreateResizeEdge(
    direction,
    width,
    height,
    point,
    relativePoint,
    x,
    y
)
    local handle = CreateFrame("Frame", nil, frame)

    if direction == "TOP" or direction == "BOTTOM" then
        local leftPoint = "TOPLEFT"
        local rightPoint = "TOPRIGHT"

        if direction == "BOTTOM" then
            leftPoint = "BOTTOMLEFT"
            rightPoint = "BOTTOMRIGHT"
        end

        handle:SetPoint(
            leftPoint, frame, leftPoint, 12, 0
        )
        handle:SetPoint(
            rightPoint, frame, rightPoint, -12, 0
        )
        handle:SetHeight(height)
    elseif direction == "LEFT" or direction == "RIGHT" then
        local topPoint = "TOPLEFT"
        local bottomPoint = "BOTTOMLEFT"

        if direction == "RIGHT" then
            topPoint = "TOPRIGHT"
            bottomPoint = "BOTTOMRIGHT"
        end

        handle:SetPoint(
            topPoint, frame, topPoint, 0, -12
        )
        handle:SetPoint(
            bottomPoint, frame, bottomPoint, 0, 12
        )
        handle:SetWidth(width)
    else
        handle:SetWidth(width)
        handle:SetHeight(height)
        handle:SetPoint(
            point, frame, relativePoint, x, y
        )
    end

    handle:EnableMouse(true)
    handle.edge = direction

    handle:SetScript(
        "OnMouseDown",
        function()
            if arg1 == "LeftButton"
            and not Tracker.GetOption("locked")
            and type(frame.StartSizing) == "function" then
                resizing = true
                resizeDirection = this.edge
                resizeStartScale = Tracker.GetWindowScale()
                frame:StartSizing(this.edge)
            end
        end
    )

    handle:SetScript(
        "OnMouseUp",
        function()
            if not resizing or resizeDirection ~= this.edge then
                return
            end
            frame:StopMovingOrSizing()
            local direction = resizeDirection
            local startScale = resizeStartScale
            resizing = false
            resizeDirection, resizeStartScale = nil, nil
            SaveGeometry(direction, startScale)
        end
    )

    table.insert(edges, handle)
end

CreateResizeEdge("TOP", 75, 8, "TOP", "TOP", 0, 0)
CreateResizeEdge("BOTTOM", 75, 8, "BOTTOM", "BOTTOM", 0, 0)
CreateResizeEdge("LEFT", 8, 48, "LEFT", "LEFT", 0, 0)
CreateResizeEdge("RIGHT", 8, 48, "RIGHT", "RIGHT", 0, 0)
CreateResizeEdge("TOPLEFT", 12, 12, "TOPLEFT", "TOPLEFT", 0, 0)
CreateResizeEdge("TOPRIGHT", 12, 12, "TOPRIGHT", "TOPRIGHT", 0, 0)
CreateResizeEdge("BOTTOMLEFT", 12, 12, "BOTTOMLEFT", "BOTTOMLEFT", 0, 0)
CreateResizeEdge("BOTTOMRIGHT", 12, 12, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0)

local function UpdateResizeEdges(scale, locked)
    local edgeSize = math.max(3, math.floor(8 * scale + 0.5))
    local cornerSize = math.max(6, math.floor(12 * scale + 0.5))
    local i
    for i = 1, table.getn(edges) do
        local handle = edges[i]
        local direction = handle.edge
        if direction == "TOP" or direction == "BOTTOM" then
            handle:SetHeight(edgeSize)
        elseif direction == "LEFT" or direction == "RIGHT" then
            handle:SetWidth(edgeSize)
        else
            handle:SetWidth(cornerSize)
            handle:SetHeight(cornerSize)
        end
        handle:EnableMouse(not locked)
    end
    resizeHint:SetWidth(cornerSize)
    resizeHint:SetHeight(cornerSize)
end

frame:SetScript(
    "OnHide",
    function()
        frame:StopMovingOrSizing()
        resizing = false
        resizeDirection, resizeStartScale = nil, nil
    end
)

--------------------------------------------------
-- Appearance
--------------------------------------------------

local function UpdateIconLayout()
    local expanded = Tracker.GetOption("expanded")
    local baseWidth = expanded and windowLayout.expandedWidth or windowLayout.compactWidth
    local baseHeight = expanded and windowLayout.expandedHeight or windowLayout.compactHeight

    -- Scale the whole content uniformly, including icons and names.
    -- With no mana footer, the spell artwork and text get more space.
    -- The outer border stays crisp at small window sizes.
    local scaleX = frame:GetWidth() / baseWidth
    local scaleY = frame:GetHeight() / baseHeight
    local scale = Tracker.GetWindowScale()

    -- While an edge is moving, respond to its axis immediately.
    -- A corner uses the axis with the larger departure from the
    -- starting scale. Final dimensions snap to a uniform scale.
    if resizing and resizeDirection then
        if resizeDirection == "LEFT" or resizeDirection == "RIGHT" then
            scale = scaleX
        elseif resizeDirection == "TOP" or resizeDirection == "BOTTOM" then
            scale = scaleY
        elseif math.abs(scaleX - resizeStartScale) >=
            math.abs(scaleY - resizeStartScale) then
            scale = scaleX
        else
            scale = scaleY
        end
    end
    if scale < 0.40 then scale = 0.40 end
    if scale > 1.20 then scale = 1.20 end

    UpdateResizeEdges(scale, Tracker.GetOption("locked"))

    visual:SetWidth(baseWidth)
    visual:SetHeight(baseHeight)
    visual:SetScale(scale)

    local showName = Tracker.GetOption("showSpellName")
    local reserveMana = Tracker.GetOption("showManaRefund")
    local iconSize
    local iconY

    -- Keep the mana label at its current bottom anchor. Instead reserve
    -- space above it for the spell name and scale the icon accordingly.
    -- Reserve the space whenever the option is enabled so that the
    -- icon does not jump in size between eligible and repeated heals.
    local longName = false

    if showName
    and type(currentName.GetStringHeight) == "function" then
        local height = currentName:GetStringHeight() or 0

        if expanded
        and type(previousName.GetStringHeight) == "function" then
            local previousHeight = previousName:GetStringHeight() or 0
            height = math.max(height, previousHeight)
        end

        longName = height > 20
    end

    if expanded then
        if reserveMana then
            -- Plenty of horizontal room, but leave a clear footer gap.
            iconSize = showName and 48 or 64
            iconY = showName and -27 or -31

            if showName and longName then
                iconSize = 44
            end
        else
            iconSize = showName and 54 or 64
            iconY = showName and -29 or -38
        end
    else
        if reserveMana then
            -- Compact + mana has the tightest vertical budget.
            -- A wrapped name gets a slightly smaller icon.
            iconSize = showName and 43 or 54
            iconY = showName and -23 or -27

            if showName and longName then
                iconSize = 34
            end
        else
            iconSize = showName and 48 or 62
            iconY = showName and -25 or -36
        end
    end

    currentIcon:SetWidth(iconSize)
    currentIcon:SetHeight(iconSize)
    previousIcon:SetWidth(iconSize)
    previousIcon:SetHeight(iconSize)

    currentIcon:ClearAllPoints()
    previousIcon:ClearAllPoints()

    if expanded then
        currentIcon:SetPoint(
            "TOP", visual, "TOP", 48, iconY
        )
        previousIcon:SetPoint(
            "TOP", visual, "TOP", -48, iconY
        )
        currentName:SetWidth(94)
        previousName:SetWidth(94)
        arrow:ClearAllPoints()
        arrow:SetPoint(
            "CENTER", visual, "TOP", 0, -57
        )
    else
        currentIcon:SetPoint(
            "TOP", visual, "TOP", 0, iconY
        )
        previousIcon:SetPoint(
            "TOP", visual, "TOP", -43, -30
        )
        currentName:SetWidth(110)
    end
end

frame:SetScript(
    "OnSizeChanged",
    function()
        UpdateIconLayout()
    end
)

local function SetDimensions(expanded)
    local baseWidth = expanded and windowLayout.expandedWidth or windowLayout.compactWidth
    local baseHeight = expanded and windowLayout.expandedHeight or windowLayout.compactHeight
    local scale = Tracker.GetWindowScale(expanded)

    -- Compact minimum: about 47x45 px; expanded: about 85x52 px.
    -- Unlike the old independent-size layout, both modes maintain the
    -- same proportions as the Resurrection Assistant.
    if type(frame.SetMinResize) == "function" then
        frame:SetMinResize(baseWidth * 0.40, baseHeight * 0.40)
    end
    if type(frame.SetMaxResize) == "function" then
        frame:SetMaxResize(baseWidth * 1.20, baseHeight * 1.20)
    end

    frame:SetWidth(baseWidth * scale)
    frame:SetHeight(baseHeight * scale)
    UpdateIconLayout()

    if expanded then
        previousIcon:Show()
        previousName:Show()
        arrow:Show()
    else
        previousIcon:Hide()
        previousName:Hide()
        arrow:Hide()
    end
end

local function UpdateDisplay()
    local expanded = Tracker.GetOption("expanded")
    local locked = Tracker.GetOption("locked")

    local revision = Tracker.GetGeometryRevision()

    if expanded ~= lastMode
    or revision ~= appliedGeometryRevision then
        lastMode = expanded
        appliedGeometryRevision = revision
        SetDimensions(expanded)
    end

    local x = Tracker.GetOption("x") or 0
    local y = Tracker.GetOption("y") or -150

    if appliedX ~= x or appliedY ~= y then
        frame:ClearAllPoints()
        frame:SetPoint(
            "CENTER",
            UIParent,
            "CENTER",
            x,
            y
        )
        appliedX = x
        appliedY = y
    end

    frame:EnableMouse(not locked)

    if locked then
        resizeHint:Hide()
    else
        resizeHint:Show()
    end

    UpdateResizeEdges(Tracker.GetWindowScale(), locked)

    local state = Tracker.GetState()

    if previewActive then
        state = previewState
    end

    local spells = PC.Data.HealingSpells or {}
    local current = state.last
    local previous = state.previous
    local fallback =
        "Interface\\Icons\\INV_Misc_QuestionMark"

    currentIcon:SetTexture(
        state.lastIcon
        or (current and spells[current] and spells[current].icon)
        or fallback
    )

    previousIcon:SetTexture(
        state.previousIcon
        or (previous and spells[previous] and spells[previous].icon)
        or fallback
    )

    currentName:SetText(current or "Waiting for heal")
    previousName:SetText(previous or "No previous heal")

    -- This can change with the Show spell name checkbox even when
    -- the outer HUD has not been resized.
    UpdateIconLayout()

    -- A Nampower energize packet carries an actual server amount.
    -- Prefer it over the ClassicAPI cost-based fallback estimate.
    if Tracker.GetOption("showManaRefund") then
        if state.refundActual then
            manaText:SetText(
                "+" .. tostring(state.refundActual) .. " mana"
            )
            manaText:Show()
        elseif state.eligible and state.refundEstimate then
            manaText:SetText(
                "~" .. tostring(state.refundEstimate) .. " mana"
            )
            manaText:Show()
        else
            manaText:Hide()
        end
    else
        manaText:Hide()
    end

    if Tracker.GetOption("showSpellName") then
        currentName:Show()
        if expanded then
            previousName:Show()
        end
    else
        currentName:Hide()
        previousName:Hide()
    end

    -- The colored border is the only refund indicator: green when
    -- consecutive successful heals belong to different families,
    -- red for the same family, neutral until a comparison is known.
    -- Do not show percentage or measured mana in the HUD.
    if Tracker.GetOption("showRefund")
    and current and previous then
        if state.eligible then
            frame:SetBackdropBorderColor(0.25, 0.95, 0.32, 1)
            frame:SetBackdropColor(0.04, 0.10, 0.05, 0.95)
        else
            frame:SetBackdropBorderColor(0.97, 0.30, 0.30, 1)
            frame:SetBackdropColor(0.11, 0.04, 0.05, 0.95)
        end
    else
        frame:SetBackdropBorderColor(0.55, 0.55, 0.67, 1)
        frame:SetBackdropColor(0.04, 0.04, 0.09, 0.95)
    end

    local inCombat = false
    if type(UnitAffectingCombat) == "function" then
        inCombat = UnitAffectingCombat("player") and true or false
    end

    if previewActive
    or (Tracker.IsActive()
    and (Tracker.GetOption("outsideCombat") or inCombat)
    and not Tracker.ShouldAutoHide()) then
        frame:Show()
    else
        frame:Hide()
    end
end

-- Options uses these functions for temporary preview. Geometry remains
-- movable/resizable when unlocked, while the actual history is untouched.
function frame.SetPreview(value)
    previewActive = value == true

    if previewActive then
        previewLabel:Show()
    else
        previewLabel:Hide()
    end

    UpdateDisplay()
end

function frame.IsPreviewActive()
    return previewActive
end

-- OnUpdate runs only while the HUD is visible. After the inactivity
-- timeout it hides itself; the next successful heal calls Notify()
-- and UpdateDisplay(), restoring the HUD automatically.
local autoHideElapsed = 0
frame:SetScript(
    "OnUpdate",
    function()
        if previewActive or not Tracker.GetOption("autoHide") then
            autoHideElapsed = 0
            return
        end

        autoHideElapsed = autoHideElapsed + arg1

        if autoHideElapsed >= 0.15 then
            autoHideElapsed = 0

            if Tracker.ShouldAutoHide() then
                frame:Hide()
            end
        end
    end
)

Tracker.AddListener(UpdateDisplay)
UpdateDisplay()
