local VERSION = "1.0.0-octowow.2"

local SHIELD_ORDER = {"lightning", "water", "earth"}
local SHIELDS = {
    lightning = {name="Lightning Shield", profile="Storm", texture="Orb01.tga"},
    water = {name="Water Shield", profile="Water", texture="Orb02.tga", scale=0.83},
    earth = {name="Earth Shield", profile="Earth", texture="Orb03.tga"},
}
local TEXTURE_PATH = "Interface\\AddOns\\Juggler\\Textures\\"
local SHIELD_BY_AURA = {}
for _, id in ipairs(SHIELD_ORDER) do SHIELD_BY_AURA[SHIELDS[id].name] = id end

local db, display, config, auraTooltip
local anchors, shells, chargeArt, mini, pulseArt = {}, {}, {}, {}, {}
local overflowCount
local pages, controls = {}, {}
local preview, page, lastTab = false, "visuals", "visuals"
local currentShield, editingShield = "lightning", "lightning"
local shieldPresent, confirmedMissing, shieldCharges = false, false, 0
local sourceName = "not checked"
local pulseDriver, pulseBegan, pulseUntil, nextReminderAt = nil, 0, 0, 0
local inCombat = false
local expiryAt, expiryWarned = nil, false
local alertDriver, alertStarted, alertArt = nil, 0, {}
local refreshDriver, refreshBegan, refreshArt = nil, 0, {}
local ApplyStyle, UpdateControls, UpdateLayout, PositionDisplay, DetectShield, StopPulse, LoadProfile, UpdateEmpty
local Open, BeginPlacement, FinishPlacement, EndEditorUI
local placement = { active=false, original=nil, grid=nil, popup=nil, lines={} }

local function SetSize(region, width, height)
    region:SetWidth(width)
    region:SetHeight(height)
end

local function SetShown(region, shown)
    if shown then region:Show() else region:Hide() end
end

local function IsChecked(button)
    local checked = button:GetChecked()
    return checked == 1 or checked == true
end

local function Say(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff59b6ff[Juggler]|r " .. msg)
    end
end

local function Clamp(n, lo, hi)
    n = tonumber(n)
    if not n then return nil end
    return math.max(lo, math.min(hi, math.floor(n + 0.5)))
end

local PROFILE_FIELDS = {
    "size", "gap", "orientation", "depleteFrom", "pulseEnabled",
    "pulseRate", "pulseMaxAlpha", "pulseDuration", "showEmpty", "dimAlpha", "refreshEnabled",
    "pulseOnEnter", "pulseOnLost", "pulseOnAggro", "aggroDelay",
    "pulseInCombat", "pulseAfterCombat",
}

local function EditingProfile()
    return db.profiles[editingShield]
end

local function NewProfile()
    local p = {}
    for _, key in ipairs(PROFILE_FIELDS) do p[key] = db[key] end
    return p
end

LoadProfile = function(which)
    local p = db.profiles and db.profiles[which]
    if not p then return end
    for _, key in ipairs(PROFILE_FIELDS) do db[key] = p[key] end
end

local function ChangeProfileField(key, value)
    local p = EditingProfile()
    p[key] = value
    if editingShield == currentShield then db[key] = value end
end

local function GetParentAnchor()
    return PlayerFrame or UIParent
end

local function EnsureDirectionForOrientation()
    if db.orientation == "horizontal" then
        if db.depleteFrom ~= "left" and db.depleteFrom ~= "right" and
            db.depleteFrom ~= "left-right-middle" and db.depleteFrom ~= "right-left-middle" then
            db.depleteFrom = "left"
        end
    else
        if db.depleteFrom ~= "up" and db.depleteFrom ~= "down" then db.depleteFrom = "up" end
    end
end

local function OrbArt(parent)
    local root = CreateFrame("Frame", nil, parent)
    local texture = root:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints(root)
    texture:SetTexture(TEXTURE_PATH .. SHIELDS[currentShield].texture)
    root.texture = texture
    return root
end

local function RefreshArt(art, size, dim, which)
    local shield = SHIELDS[which or currentShield]
    SetSize(art, size, size)
    art.texture:ClearAllPoints()
    art.texture:SetPoint("CENTER", art, "CENTER")
    local drawn = size * (shield.scale or 1)
    SetSize(art.texture, drawn, drawn)
    art.texture:SetTexture(TEXTURE_PATH .. shield.texture)
    if dim then
        art.texture:SetVertexColor(0.25, 0.30, 0.42, 1)
    else
        art.texture:SetVertexColor(1, 1, 1, 1)
    end
end

local function StopRefresh()
    if refreshDriver then refreshDriver:Hide() end
    for i = 1, 3 do if refreshArt[i] then refreshArt[i]:SetAlpha(0) end end
end

local function BeginRefresh()
    if not (db and db.refreshEnabled and display and db.enabled and db.locked) then return end
    StopRefresh()
    refreshBegan = GetTime()
    if refreshDriver then refreshDriver:Show() end
end

local function UpdateRefresh()
    local t = GetTime() - refreshBegan
    if t >= 0.75 or not db or not db.refreshEnabled or preview then
        StopRefresh()
        return
    end
    local a = 0.24 * math.sin(math.pi * t / 0.75)
    for i = 1, 3 do if refreshArt[i] then refreshArt[i]:SetAlpha(a) end end
end

StopPulse = function()
    pulseUntil = 0
    if pulseDriver then pulseDriver:Hide() end
    for i = 1, 3 do if pulseArt[i] then pulseArt[i]:SetAlpha(0) end end
end

-- Two-second reminders, never continuous pulsing. The schedule starts when a
-- real shield buff is confirmed missing during combat; it repeats every 15s.
-- Incoming hits and aggro are never used to infer shield state.
local function StartPulse()
    local now = GetTime()
    if not (db and db.pulseEnabled and db.pulseInCombat and db.enabled and db.locked and
        confirmedMissing and not shieldPresent and inCombat) then return end
    if preview or not pulseDriver or now < nextReminderAt or
        (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return end
    pulseBegan = now
    pulseUntil = now + (db.pulseDuration or 20) / 10
    nextReminderAt = now + 15
    pulseDriver:Show()
end

-- An already-started pulse may finish after combat ends, but no new one starts.
local function PulseAllowed(now)
    return pulseDriver and pulseDriver:IsShown() and pulseUntil > now and
        db and db.pulseEnabled and db.enabled and db.locked and
        confirmedMissing and not shieldPresent and not preview
end

local function UpdatePulse()
    local now = GetTime()
    if not PulseAllowed(now) then
        StopPulse()
        return
    end
    local breath = (1 - math.cos((now - pulseBegan) *
        (2 * math.pi * (db.pulseRate / 4)))) * 0.5
    local fadeIn = math.min(1, (now - pulseBegan) / 0.35)
    local alpha = (db.pulseMaxAlpha / 100) * breath * fadeIn
    for i = 1, 3 do if pulseArt[i] then pulseArt[i]:SetAlpha(alpha) end end
end

local function StopAlert()
    if alertDriver then alertDriver:Hide() end
    for i = 1, 3 do if alertArt[i] then alertArt[i]:SetAlpha(0) end end
end

local function StartAlert()
    if not (db and db.enabled and db.locked and shieldPresent) or preview then return end
    alertStarted = GetTime()
    if alertDriver then alertDriver:Show() end
end

local function UpdateAlert()
    local elapsed = GetTime() - alertStarted
    if elapsed >= 1.2 or not shieldPresent or preview or not db.enabled then
        StopAlert()
        return
    end
    -- Three short flashes in a 1.2-second window, then restore normal art.
    local phase = math.mod(elapsed, 0.4) / 0.4
    local alpha = 0.76 * math.sin(math.pi * phase) ^ 4
    for i = 1, 3 do if alertArt[i] then alertArt[i]:SetAlpha(alpha) end end
end

local function UpdateExpiry()
    if expiryAt and not expiryWarned and shieldPresent and GetTime() >= expiryAt - 60 then
        expiryWarned = true
        if GetTime() < expiryAt then StartAlert() end
    end
end



UpdateEmpty = function()
    local a = db.showEmpty and (db.dimAlpha / 100) or 0
    for i = 1, 3 do if shells[i] then shells[i]:SetAlpha(a) end end
end

local function PositionCustom(x, y)
    display:ClearAllPoints()
    display:SetPoint("CENTER", GetParentAnchor(), "CENTER", x, y)
end

PositionDisplay = function()
    if not display then return end
    if db.positionMode == "custom" then
        PositionCustom(db.x, db.y)
    elseif PlayerFrame then
        display:ClearAllPoints()
        display:SetPoint("BOTTOM", PlayerFrame, "TOP", 0, 4)
    else
        display:ClearAllPoints()
        display:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    end
end

local function SavePosition()
    local x, y = display:GetCenter()
    local fx, fy = GetParentAnchor():GetCenter()
    if x and y and fx and fy then
        db.positionMode = "custom"
        db.x = math.floor(x - fx + 0.5)
        db.y = math.floor(y - fy + 0.5)
        PositionDisplay()
    end
end

local function ResetPosition()
    db.positionMode, db.x, db.y = "player", 0, 0
    PositionDisplay()
    Say("Orbs positioned above the player frame.")
end

local function SlotOrder()
    if db.orientation == "horizontal" then
        if db.depleteFrom == "left" then return {3, 2, 1} end
        if db.depleteFrom == "left-right-middle" then return {3, 1, 2} end
        if db.depleteFrom == "right-left-middle" then return {2, 1, 3} end
        return {1, 2, 3}
    else
        if db.depleteFrom == "up" then return {3, 2, 1} else return {1, 2, 3} end
    end
end

local function DirectionLabel()
    if db.orientation == "horizontal" then
        if db.depleteFrom == "left" then return "Empty: Left -> Right" end
        if db.depleteFrom == "left-right-middle" then return "Empty: Left -> Right -> Middle" end
        if db.depleteFrom == "right-left-middle" then return "Empty: Right -> Left -> Middle" end
        return "Empty: Right -> Left"
    else
        return db.depleteFrom == "up" and "Empty: Top -> Bottom" or "Empty: Bottom -> Top"
    end
end

local function UpdateMaelstromLayout()
    JugglerMaelstrom.UpdateLayout(db.size, db.gap, db.orientation)
end

UpdateLayout = function()
    if not display then return end
    EnsureDirectionForOrientation()
    local step = db.size + db.gap
    local span = db.size * 3 + db.gap * 2
    local horizontal = db.orientation == "horizontal"
    local width = horizontal and math.max(230, span + 40) or math.max(120, db.size + 30)
    local height = horizontal and math.max(85, db.size + 42) or math.max(150, span + 30)
    SetSize(display, width, height)
    local order = SlotOrder()
    for pos = 1, 3 do
        local slot = order[pos]
        local anchor = anchors[slot]
        SetSize(anchor, db.size, db.size)
        anchor:ClearAllPoints()
        anchor:SetPoint("CENTER", display, "CENTER",
            horizontal and (pos - 2) * step or 0,
            horizontal and 0 or (2 - pos) * step)
        RefreshArt(shells[slot], db.size, true)
        if controls.previewArt and controls.previewArt[slot] then
            RefreshArt(controls.previewArt[slot], db.size, false)
        end
        RefreshArt(chargeArt[slot], db.size, false)
        if pulseArt[slot] then RefreshArt(pulseArt[slot], db.size, false) end
        if refreshArt[slot] then RefreshArt(refreshArt[slot], db.size, false) end
        if alertArt[slot] then RefreshArt(alertArt[slot], db.size, false) end
    end
    overflowCount:ClearAllPoints()
    if horizontal then
        overflowCount:SetPoint("LEFT", anchors[order[3]], "RIGHT", 4, 0)
    else
        overflowCount:SetPoint("TOP", anchors[order[3]], "BOTTOM", 0, -3)
    end
    if controls.orient then controls.orient:SetText(horizontal and "Stack: Horizontal" or "Stack: Vertical") end
    if controls.direction then controls.direction:SetText(DirectionLabel()) end
    UpdateEmpty()
    UpdateMaelstromLayout()
end

ApplyStyle = function()
    for i = 1, 3 do
        if shells[i] then RefreshArt(shells[i], db.size, true) end
        if chargeArt[i] then RefreshArt(chargeArt[i], db.size, false) end
        if controls.homeOrbs and controls.homeOrbs[i] then RefreshArt(controls.homeOrbs[i], 43, false) end
        if mini[i] then RefreshArt(mini[i], 34, false, editingShield) end
        if pulseArt[i] then RefreshArt(pulseArt[i], db.size, false) end
        if refreshArt[i] then RefreshArt(refreshArt[i], db.size, false) end
        if alertArt[i] then RefreshArt(alertArt[i], db.size, false) end
        if controls.previewArt and controls.previewArt[i] then
            RefreshArt(controls.previewArt[i], db.size, false)
        end
    end
    UpdateEmpty()
    if UpdateControls then UpdateControls() end
end

local function Preview(on)
    preview = on == true
    if preview then StopPulse() end
    for i = 1, 3 do
        if controls.previewArt and controls.previewArt[i] then
            SetShown(controls.previewArt[i], preview or not db.locked)
        end
    end
    if display then SetShown(display, db.enabled or preview or not db.locked) end
    if UpdateControls then UpdateControls() end
end

local function SetDisplayEnabled(enabled)
    db.enabled = enabled
    if not enabled then
        StopPulse()
        StopRefresh()
        StopAlert()
    end
    SetShown(display, enabled or preview or not db.locked)
    UpdateControls()
end

local function Lock(on)
    StopPulse()
    StopRefresh()
    db.locked = on == true
    display:EnableMouse(not db.locked)
    if db.locked then
        display:SetBackdropColor(0, 0, 0, 0)
        display:SetBackdropBorderColor(0, 0, 0, 0)
        if controls.dragLabel then controls.dragLabel:Hide() end
        Preview(false)
    else
        display:SetBackdropColor(0.06, 0.13, 0.26, 0.18)
        display:SetBackdropBorderColor(0.34, 0.67, 1, 1)
        if controls.dragLabel then controls.dragLabel:Show() end
        Preview(true)
        Say("Drag anywhere inside the outlined box, then lock to save.")
    end
    if UpdateControls then UpdateControls() end
end


-- Movable standalone options window. Shield and Maelstrom frames remain separate.
local settingsBody
local navButtons = {}
local pageTitles = {overview="Home", visuals="Visuals", combat="Combat", maelstrom="Maelstrom", general="General"}
local navStrip, pageHeading, resetConfirm

local function ApplyWindowScale()
    if not config then return end
    local scale = (db.windowScale or 100) / 100
    if UIParent.GetHeight then
        local available = (UIParent:GetHeight() or 800) - 35
        if available > 300 then scale = math.min(scale, available / 728) end
    end
    if UIParent.GetWidth then
        local availableWidth = (UIParent:GetWidth() or 1050) - 40
        if availableWidth > 400 then scale = math.min(scale, availableWidth / 795) end
    end
    config:SetScale(scale)
end

local function SaveWindowPosition()
    if not config then return end
    local x, y = config:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local relativeScale = UIParent:GetEffectiveScale() / config:GetEffectiveScale()
    if ux and uy then ux, uy = ux * relativeScale, uy * relativeScale end
    if x and y and ux and uy then
        db.windowX = math.floor(x - ux + 0.5)
        db.windowY = math.floor(y - uy + 0.5)
    end
end

local function ResetWindow()
    db.windowX, db.windowY, db.windowScale = 0, 0, 100
    if config then
        ApplyWindowScale()
        config:ClearAllPoints()
        config:SetPoint("CENTER", UIParent, "CENTER", db.windowX, db.windowY)
    end
    if controls.windowScale then controls.windowScale:SetValue(100) end
end

local function SetNumber(which, n)
    local key = ({size="size", gap="gap", rate="pulseRate", alpha="pulseMaxAlpha",
        duration="pulseDuration", dim="dimAlpha", aggro="aggroDelay"})[which]
    if not key then return end
    ChangeProfileField(key, n)
    if editingShield == currentShield then
        if which == "size" or which == "gap" then UpdateLayout()
        elseif which == "dim" then UpdateEmpty() end
    end
end

local function SetEditingShield(which)
    if not SHIELDS[which] then return end
    editingShield = which
    local p = EditingProfile()
    for key, value in pairs({
        size=p.size, gap=p.gap, rate=p.pulseRate, alpha=p.pulseMaxAlpha,
        duration=p.pulseDuration, dim=p.dimAlpha, aggro=p.aggroDelay,
    }) do
        if controls[key] then controls[key]:SetValue(value) end
    end
    for i = 1, 3 do
        if mini[i] then RefreshArt(mini[i], 34, false, editingShield) end
    end
    UpdateControls()
end

local function Nudge(dx, dy)
    if db.locked then Say("Unlock the orbs before using fine positioning."); return end
    local x, y = display:GetCenter()
    local fx, fy = GetParentAnchor():GetCenter()
    if x and y and fx and fy then
        db.positionMode = "custom"
        db.x = math.floor(x - fx + dx + 0.5)
        db.y = math.floor(y - fy + dy + 0.5)
        PositionDisplay()
    end
end

local function ToggleDirection()
    local p = EditingProfile()
    if p.orientation == "horizontal" then
        local nextDirection = (p.depleteFrom == "left" and "right")
            or (p.depleteFrom == "right" and "left-right-middle")
            or (p.depleteFrom == "left-right-middle" and "right-left-middle") or "left"
        ChangeProfileField("depleteFrom", nextDirection)
    else
        ChangeProfileField("depleteFrom", p.depleteFrom == "up" and "down" or "up")
    end
    if editingShield == currentShield then UpdateLayout() end
    UpdateControls()
end

local function ResetAll()
    db.enabled, db.pulseEnabled = true, true
    db.maelstromEnabled = true
    db.maelstromX, db.maelstromY, db.maelstromWidth = 0, 0, 100
    db.maelstromWhiteCore = 3
    db.maelstromScale = 100
    if JugglerMaelstrom then
        JugglerMaelstrom.SetWhiteCore(db.maelstromWhiteCore)
        JugglerMaelstrom.SetEnabled(true)
        JugglerMaelstrom.SetTuning(db.maelstromX, db.maelstromY, db.maelstromWidth, db.maelstromScale)
    end
    for key, value in pairs({maelX=0, maelY=0, maelWidth=100, maelWhite=3, maelScale=100}) do
        if controls[key] then controls[key]:SetValue(value) end
    end
    db.pulseOnEnter, db.pulseOnLost, db.pulseOnAggro = true, true, true
    db.pulseInCombat, db.pulseAfterCombat = true, false
    db.aggroDelay = 20
    db.pulseRate, db.pulseMaxAlpha, db.pulseDuration = 2, 29, 20
    db.showEmpty, db.dimAlpha, db.refreshEnabled = true, 28, true
    db.size, db.gap, db.orientation = 36, 0, "horizontal"
    db.depleteFrom = "left"
    db.positionMode, db.x, db.y = "player", 0, 0
    db.snapEnabled, db.gridSize = true, 20
    db.locked = true
    db.lastShield = nil
    ResetWindow()
    if placement.active then EndEditorUI() end
    db.profiles = {}
    for _, id in ipairs(SHIELD_ORDER) do db.profiles[id] = NewProfile() end
    editingShield = currentShield
    StopPulse(); StopRefresh()
    SetEditingShield(currentShield)
    UpdateLayout()
    PositionDisplay()
    DetectShield()
    ApplyStyle()
    Lock(true)
    Say("Juggler settings restored to defaults.")
end

local buttonCount = 0
local function Button(parent, label, x, y, width, callback)
    buttonCount = buttonCount + 1
    local b = CreateFrame("Button", "JugglerButton" .. buttonCount, parent, "UIPanelButtonTemplate")
    SetSize(b, width, 23)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", callback)
    return b
end

local function Text(parent, label, x, y, template)
    local t = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    t:SetText(label)
    return t
end

local function Toggle(parent, label, x, y, callback)
    buttonCount = buttonCount + 1
    local t = CreateFrame("CheckButton", "JugglerCheck" .. buttonCount, parent, "UICheckButtonTemplate")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    SetSize(t, 25, 25)
    Text(parent, label, x + 28, y - 5, "GameFontHighlightSmall")
    t:SetScript("OnClick", callback)
    return t
end

local function Panel(parent, top, height, heading)
    local p = CreateFrame("Frame", nil, parent)
    p:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -top)
    SetSize(p, 537, height)
    p:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = {left = 4, right = 4, top = 4, bottom = 4},
    })
    p:SetBackdropColor(0.025, 0.045, 0.080, 0.72)
    p:SetBackdropBorderColor(0.32, 0.45, 0.63, 0.82)
    Text(p, heading, 14, -10, "GameFontNormal")
    return p
end

local function Slider(parent, id, label, y, lo, hi, value, callback, options)
    options = options or {}
    local step = options.step or 1
    Text(parent, label, 18, y, "GameFontNormalSmall")
    local readout = Text(parent, "", 404, y, "GameFontHighlightSmall")
    readout:SetWidth(108)
    readout:SetJustifyH("RIGHT")
    local s = CreateFrame("Slider", "JugglerPopup" .. id .. "Slider", parent, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", 59, y - 24)
    s:SetWidth(402)
    s:SetMinMaxValues(lo, hi)
    s:SetValueStep(step)
    local title = _G[s:GetName() .. "Text"]
    if title then title:SetText("") end
    local loText, hiText = _G[s:GetName() .. "Low"], _G[s:GetName() .. "High"]
    if loText then loText:SetText(options.low or tostring(lo)) end
    if hiText then hiText:SetText(options.high or tostring(hi)) end
    if id == "MaelWhite" then
        if loText then loText:SetText("Blue only") end
        if hiText then hiText:SetText("White core") end
    elseif id == "Rate" then
        if loText then loText:SetText("0.25 / sec") end
        if hiText then hiText:SetText("4.00 / sec") end
    end
    local lastValue
    local function snapped(v)
        return math.max(lo, math.min(hi, lo + math.floor((v - lo) / step + 0.5) * step))
    end
    s:SetScript("OnValueChanged", function()
        local v = s:GetValue()
        local n = snapped(v)
        if math.abs(v - n) > 0.001 then s:SetValue(n); return end
        if id == "MaelWhite" then readout:SetText(n * 20 .. "%")
        elseif id == "MaelWidth" or id == "MaelScale" or id == "WindowScale" then readout:SetText(n .. "%")
        elseif id == "MaelX" or id == "MaelY" then readout:SetText((n > 0 and "+" or "") .. n .. " px")
        elseif id == "Rate" then readout:SetText(string.format("%.2f / sec", n / 4))
        elseif id == "Alpha" or id == "Dim" then readout:SetText(n .. "%")
        elseif id == "Duration" or id == "Aggro" then readout:SetText(string.format("%.1f sec", n / 10))
        else readout:SetText(tostring(n)) end
        if lastValue ~= n then lastValue = n; callback(n) end
    end)
    local minus = Button(parent, "-", 15, y - 25, 31, function()
        s:SetValue(snapped(s:GetValue() - step))
    end)
    local plus = Button(parent, "+", 475, y - 25, 31, function()
        s:SetValue(snapped(s:GetValue() + step))
    end)
    minus:SetHeight(22)
    plus:SetHeight(22)
    s:SetValue(value)
    return s
end

local function ScrollPage(name, height)
    local pane = CreateFrame("Frame", "Juggler" .. name .. "Options", settingsBody)
    pane:SetAllPoints(settingsBody)
    pane:Hide()
    local scroll = CreateFrame("ScrollFrame", "Juggler" .. name .. "Scroll", pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -3)
    scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -24, 1)
    local body = CreateFrame("Frame", nil, scroll)
    SetSize(body, 552, height)
    scroll:EnableMouseWheel(true)
    scroll:SetScrollChild(body)
    return pane, body
end

local function ProfileBox(parent, top, withOrbs)
    local box = Panel(parent, top, 62, "SHIELD PROFILE")
    local buttons = {}
    for i, id in ipairs(SHIELD_ORDER) do
        local profileID = id
        buttons[id] = Button(box, SHIELDS[id].profile, 18 + (i - 1) * 115, -28, 104,
            function() SetEditingShield(profileID) end)
    end
    controls.profileButtons = controls.profileButtons or {}
    table.insert(controls.profileButtons, buttons)
    local hint = Text(box, "", 369, -33, "GameFontDisableSmall")
    controls.profileLabels = controls.profileLabels or {}
    table.insert(controls.profileLabels, hint)
    if withOrbs then
        for i = 1, 3 do
            local art = OrbArt(box)
            art:SetPoint("TOPLEFT", box, "TOPLEFT", 382 + (i - 1) * 42, -21)
            SetSize(art, 34, 34)
            mini[i] = art
        end
        -- No profile caption in the Visuals box; the orb art occupies this space.
        hint:Hide()
    end
    return box
end

Open = function(which)
    if placement.active then
        if placement.popup then placement.popup:Show() end
        return
    end
    if not config then return end
    which = which or "visuals"
    if which == "help" or which == "reset" or which == "window" then which = "general" end
    if not pages[which] then which = "visuals" end
    page, lastTab = which, which
    for name, pane in pairs(pages) do SetShown(pane, name == which) end
    for name, button in pairs(navButtons) do
        local selected = name == which
        button:SetBackdropColor(selected and 0.13 or 0.035,
            selected and 0.23 or 0.075, selected and 0.37 or 0.13, selected and 0.94 or 0.80)
        button:SetBackdropBorderColor(selected and 0.36 or 0.28,
            selected and 0.68 or 0.34, selected and 1.0 or 0.43, selected and 0.94 or 0.75)
        button.text:SetTextColor(selected and 1 or 0.76, selected and 0.88 or 0.78,
            selected and 0.42 or 0.82)
        SetShown(button.accent, selected)
    end
    if pageHeading then pageHeading:SetText(pageTitles[which]) end
    config:Show()
    config:Raise()
    SetEditingShield(editingShield)
end

UpdateControls = function()
    if not db or not controls.lock then return end
    local p = EditingProfile()
    controls.lock:SetText("Move Orbs...")
    controls.pre:SetText(preview and "End Preview" or "Preview All 3")
    controls.orient:SetText(p.orientation == "horizontal" and "Stack: Horizontal" or "Stack: Vertical")
    if p.orientation == "horizontal" then
        if p.depleteFrom == "left" then
            controls.direction:SetText("Empty: Left -> Right")
        elseif p.depleteFrom == "left-right-middle" then
            controls.direction:SetText("Empty: Left -> Right -> Middle")
        elseif p.depleteFrom == "right-left-middle" then
            controls.direction:SetText("Empty: Right -> Left -> Middle")
        else
            controls.direction:SetText("Empty: Right -> Left")
        end
    else
        controls.direction:SetText(p.depleteFrom == "up" and "Empty: Top -> Bottom" or "Empty: Bottom -> Top")
    end
    controls.pulse:SetChecked(p.pulseEnabled and 1 or nil)
    if controls.on then controls.on:SetChecked(db.enabled and 1 or nil) end
    controls.empty:SetChecked(p.showEmpty and 1 or nil)
    controls.refresh:SetChecked(p.refreshEnabled and 1 or nil)
    if controls.maelstrom then controls.maelstrom:SetChecked(db.maelstromEnabled and 1 or nil) end
    if controls.maelstromPage then controls.maelstromPage:SetChecked(db.maelstromEnabled and 1 or nil) end
    if controls.inCombat then controls.inCombat:SetChecked(p.pulseInCombat and 1 or nil) end
    for _, buttons in ipairs(controls.profileButtons or {}) do
        for _, id in ipairs(SHIELD_ORDER) do
            local label = SHIELDS[id].profile
            buttons[id]:SetText(editingShield == id and ("[" .. label .. "]") or label)
        end
    end
    for _, hint in ipairs(controls.profileLabels or {}) do
        hint:SetText(SHIELDS[editingShield].profile .. " profile")
    end
    for _, button in ipairs(controls.nudges or {}) do
        if db.locked then button:Disable() else button:Enable() end
    end
    if controls.nudgeHint then
        controls.nudgeHint:SetText(db.locked and "Move Orbs opens the positioning grid" or "Position adjustments available")
    end
    if controls.current then
        controls.current:SetText("Shield display: " .. SHIELDS[currentShield].name)
    end
end

local function MakeHomePage(home)
    Text(home, "Welcome to Juggler", 12, -9, "GameFontNormalLarge")
    Text(home, "Lightning Shield, Water Shield, Earth Shield and Maelstrom Weapon",
        12, -39, "GameFontHighlightSmall")
    local start = Panel(home, 69, 164, "LIVE SHIELD DISPLAY")
    for i = 1, 3 do
        local art = OrbArt(start)
        art:SetPoint("TOP", start, "TOP", (i-2)*68, -34)
        controls.homeOrbs = controls.homeOrbs or {}
        controls.homeOrbs[i] = art
    end
    controls.current = Text(start, "", 18, -100, "GameFontHighlight")
    Text(start, "Charges above three appear beside the orbs.", 18, -127, "GameFontDisableSmall")
    local intro = Panel(home, 245, 175, "QUICK ACTIONS")
    Button(intro, "Edit Shield Orbs", 16, -42, 239, function() Open("visuals") end)
    Button(intro, "Combat Reminders", 272, -42, 239, function() Open("combat") end)
    Button(intro, "Maelstrom Effects", 16, -82, 239, function() Open("maelstrom") end)
    Button(intro, "Window & Help", 272, -82, 239, function() Open("general") end)
    Text(intro, "The orb display stays visible while this window is open.", 18, -132, "GameFontDisableSmall")
end

local function MakeVisualsPage(visual)
    ProfileBox(visual, 0, true)
    local v1 = Panel(visual, 73, 177, "ORB APPEARANCE")
    controls.size = Slider(v1, "Size", "Orb diameter", -24, 16, 80, EditingProfile().size,
        function(n) SetNumber("size", n) end, {low="16", high="80"})
    controls.gap = Slider(v1, "Gap", "Orb spacing", -77, -12, 30, EditingProfile().gap,
        function(n) SetNumber("gap", n) end, {low="-12  overlap", high="+30  gap"})
    controls.dim = Slider(v1, "Dim", "Empty orb opacity", -130, 0, 100, EditingProfile().dimAlpha,
        function(n) SetNumber("dim", n) end, {low="0%", high="100%"})
    local v2 = Panel(visual, 260, 103, "ARRANGEMENT")
    controls.orient = Button(v2, "Stack: Horizontal", 15, -32, 246, function()
        local o = EditingProfile().orientation == "horizontal" and "vertical" or "horizontal"
        ChangeProfileField("orientation", o)
        ChangeProfileField("depleteFrom", o == "horizontal" and "left" or "up")
        if editingShield == currentShield then UpdateLayout() end
        UpdateControls()
    end)
    controls.direction = Button(v2, "Empty: Left -> Right", 274, -32, 246, ToggleDirection)
    controls.empty = Toggle(v2, "Show dimmed empty orbs", 15, -68, function()
        ChangeProfileField("showEmpty", IsChecked(controls.empty))
        if editingShield == currentShield then UpdateEmpty() end
        UpdateControls()
    end)
    controls.pre = Button(v2, "Preview All 3", 274, -68, 246, function() Preview(not preview) end)
    local v3 = Panel(visual, 372, 154, "POSITION & VISIBILITY")
    controls.lock = Button(v3, "Move Orbs...", 15, -31, 246, function() BeginPlacement() end)
    Button(v3, "Reset Orb Position", 274, -31, 246, ResetPosition)
    controls.nudgeHint = Text(v3, "Open Move Orbs for a snap-to-grid editor", 15, -60, "GameFontDisableSmall")
    controls.nudges = {
        Button(v3, "Left", 118, -80, 87, function() Nudge(-1, 0) end),
        Button(v3, "Right", 222, -80, 87, function() Nudge(1, 0) end),
        Button(v3, "Up", 326, -80, 87, function() Nudge(0, 1) end),
        Button(v3, "Down", 430, -80, 87, function() Nudge(0, -1) end),
    }
    controls.on = Toggle(v3, "Show shield orbs", 15, -117, function()
        SetDisplayEnabled(IsChecked(controls.on))
    end)
    controls.maelstrom = Toggle(v3, "Maelstrom", 270, -117, function()
        db.maelstromEnabled = IsChecked(controls.maelstrom)
        if JugglerMaelstrom then JugglerMaelstrom.SetEnabled(db.maelstromEnabled) end
        UpdateControls()
    end)
    Button(v3, "Edit", 439, -117, 80, function() Open("maelstrom") end)
end

local function MakeCombatPage(fight)
    ProfileBox(fight, 0)
    local c1 = Panel(fight, 73, 97, "REMINDER CONDITIONS")
    controls.inCombat = Toggle(c1, "Remind when shield is confirmed missing", 15, -30, function()
        ChangeProfileField("pulseInCombat", IsChecked(controls.inCombat))
        if editingShield == currentShield then
            if db.pulseInCombat and inCombat then StartPulse() else StopPulse() end
        end
        UpdateControls()
    end)
    Text(c1, "2 seconds on entry or shield loss; repeat every 15 seconds.",
        15, -51, "GameFontDisableSmall")
    Text(c1, "An active pulse finishes after combat; no new pulse starts.",
        15, -72, "GameFontDisableSmall")
    local c2 = Panel(fight, 180, 222, "MISSING-SHIELD PULSE")
    controls.pulse = Toggle(c2, "Enable pulse", 15, -27, function()
        ChangeProfileField("pulseEnabled", IsChecked(controls.pulse))
        if editingShield == currentShield then
            if db.pulseEnabled and inCombat then StartPulse() else StopPulse() end
        end
        UpdateControls()
    end)
    Text(c2, "Gentle breathing, never rapid flashing", 226, -33, "GameFontDisableSmall")
    controls.rate = Slider(c2, "Rate", "Pulse frequency", -74, 1, 16,
        EditingProfile().pulseRate, function(n) SetNumber("rate", n) end)
    controls.alpha = Slider(c2, "Alpha", "Maximum pulse opacity", -126, 0, 100,
        EditingProfile().pulseMaxAlpha, function(n) SetNumber("alpha", n) end,
        {low="0%", high="100%"})
    controls.duration = Slider(c2, "Duration", "Pulse duration", -178, 10, 50,
        EditingProfile().pulseDuration, function(n) SetNumber("duration", n) end,
        {low="1 sec", high="5 sec"})
    local c3 = Panel(fight, 414, 80, "SHIELD REAPPLICATION & EXPIRY")
    controls.refresh = Toggle(c3, "Refresh fade", 15, -31, function()
        ChangeProfileField("refreshEnabled", IsChecked(controls.refresh))
        if editingShield == currentShield and not db.refreshEnabled then StopRefresh() end
        UpdateControls()
    end)
    Text(c3, "At 60 seconds remaining: three brief flashes", 15, -59, "GameFontDisableSmall")
end

local function MakeMaelstromPage(stormPage)
    -- Maelstrom visuals remain independent of shield charge slots.
    local m1 = Panel(stormPage, 0, 72, "MAELSTROM WEAPON")
    controls.maelstromPage = Toggle(m1, "Show effects at four and five stacks", 15, -29, function()
        db.maelstromEnabled = IsChecked(controls.maelstromPage)
        if JugglerMaelstrom then JugglerMaelstrom.SetEnabled(db.maelstromEnabled) end
        UpdateControls()
    end)
    Button(m1, "Centre Effect", 360, -29, 161, function()
        db.maelstromX, db.maelstromY = 0, 0
        if controls.maelX then controls.maelX:SetValue(0) end
        if controls.maelY then controls.maelY:SetValue(0) end
        if JugglerMaelstrom then
            JugglerMaelstrom.SetTuning(db.maelstromX, db.maelstromY, db.maelstromWidth, db.maelstromScale)
        end
    end)
    Text(m1, "Live effects require a Maelstrom Weapon buff.", 15, -56, "GameFontDisableSmall")
    local function TuneMaelstrom()
        if JugglerMaelstrom then
            JugglerMaelstrom.SetTuning(db.maelstromX, db.maelstromY, db.maelstromWidth, db.maelstromScale)
        end
    end
    local function ChangeMaelNumber(key, n)
        db[key] = n
        TuneMaelstrom()
    end
    local pos = Panel(stormPage, 82, 116, "POSITION")
    controls.maelX = Slider(pos, "MaelX", "Horizontal offset", -23, -80, 80,
        db.maelstromX, function(n) ChangeMaelNumber("maelstromX", n) end,
        {step=1, low="80 px left", high="80 px right"})
    controls.maelY = Slider(pos, "MaelY", "Vertical offset", -77, -60, 60,
        db.maelstromY, function(n) ChangeMaelNumber("maelstromY", n) end,
        {step=1, low="60 px down", high="60 px up"})
    local sizing = Panel(stormPage, 208, 116, "SIZE")
    controls.maelScale = Slider(sizing, "MaelScale", "Overall effect scale", -23, 50, 200,
        db.maelstromScale, function(n) ChangeMaelNumber("maelstromScale", n) end,
        {step=5, low="50%", high="200%"})
    controls.maelWidth = Slider(sizing, "MaelWidth", "Horizontal stretch", -77, 65, 135,
        db.maelstromWidth, function(n) ChangeMaelNumber("maelstromWidth", n) end,
        {step=5, low="65%", high="135%"})
    local colour = Panel(stormPage, 334, 81, "COLOUR")
    controls.maelWhite = Slider(colour, "MaelWhite", "White core intensity", -23, 0, 5,
        db.maelstromWhiteCore, function(n)
            db.maelstromWhiteCore = n
            if JugglerMaelstrom then JugglerMaelstrom.SetWhiteCore(n) end
        end, {step=1})
    local m3 = Panel(stormPage, 425, 96, "PREVIEW")
    Button(m3, "4 Stacks", 15, -32, 118, function()
        if JugglerMaelstrom then JugglerMaelstrom.Test(4) end
        Preview(true)
    end)
    Button(m3, "5 Stacks", 143, -32, 118, function()
        if JugglerMaelstrom then JugglerMaelstrom.Test(5) end
        Preview(true)
    end)
    Button(m3, "Stop", 271, -32, 118, function()
        if JugglerMaelstrom then JugglerMaelstrom.Test(0) end
        Preview(false)
    end)
    Button(m3, "Hide Window", 399, -32, 122, function() config:Hide() end)
    Text(m3, "Preview updates as you adjust position, size and colour.", 15, -69, "GameFontDisableSmall")
end

local function MakeGeneralPage(misc)
    local g1 = Panel(misc, 0, 118, "WINDOW")
    Text(g1, "Drag the title bar to reposition Juggler.", 15, -32, "GameFontHighlightSmall")
    Button(g1, "Reset Window Position", 310, -29, 211, ResetWindow)
    controls.windowScale = Slider(g1, "WindowScale", "Settings window scale", -66, 75, 125,
        db.windowScale, function(n)
            if db.windowScale ~= n then db.windowScale = n; ApplyWindowScale() end
        end, {low="75%", high="125%"})
    local g2 = Panel(misc, 128, 210, "SLASH COMMANDS")
    Text(g2, "COMMAND", 15, -27, "GameFontNormalSmall")
    Text(g2, "FUNCTION", 260, -27, "GameFontNormalSmall")
    local guide = {
        {"/jug", "Open settings"},
        {"/jug visuals", "Edit shield appearance"},
        {"/jug combat", "Pulse and reminder controls"},
        {"/jug maelstrom", "Maelstrom visuals"},
        {"/jug unlock", "Open snap-to-grid editor"},
        {"/jug maelstrom test5", "Preview five stacks"},
        {"/jug status", "Show detection source"},
        {"/jug reset window", "Centre and resize popup"},
    }
    for i, entry in ipairs(guide) do
        local y = -47 - (i - 1) * 19
        Text(g2, entry[1], 15, y, "GameFontHighlightSmall")
        Text(g2, entry[2], 260, y, "GameFontHighlightSmall")
    end
    local g3 = Panel(misc, 350, 73, "RESET")
    Button(g3, "Reset Orb Position", 15, -32, 240, ResetPosition)
    Button(g3, "Reset ALL Settings...", 272, -32, 249, function()
        if resetConfirm then resetConfirm:Show() end
    end)
    Text(misc, "Saved settings are shared across your Shaman characters.", 15, -438, "GameFontDisableSmall")
end

local function MakeSettings()
    config = CreateFrame("Frame", "JugglerSettingsWindow", UIParent)
    SetSize(config, 795, 728)
    config:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=14, insets={left=4,right=4,top=4,bottom=4}})
    config:SetBackdropColor(0.025, 0.045, 0.08, 0.96)
    Text(config, "Juggler " .. VERSION, 18, -10, "GameFontNormal")
    config:SetFrameStrata("DIALOG")
    config:SetMovable(true)
    config:SetClampedToScreen(true)
    config:EnableMouse(true)
    config:RegisterForDrag("LeftButton")
    config:SetScript("OnDragStart", function() config:StartMoving() end)
    config:SetScript("OnDragStop", function()
        config:StopMovingOrSizing()
        SaveWindowPosition()
    end)
    config:SetPoint("CENTER", UIParent, "CENTER", db.windowX, db.windowY)
    ApplyWindowScale()
    table.insert(UISpecialFrames, "JugglerSettingsWindow")

    -- Darkened interior, clear navigation, compact content panels.
    local inset = CreateFrame("Frame", nil, config)
    inset:SetPoint("TOPLEFT", config, "TOPLEFT", 12, -35)
    inset:SetPoint("BOTTOMRIGHT", config, "BOTTOMRIGHT", -12, 45)
    inset:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=10, insets={left=3,right=3,top=3,bottom=3}})
    inset:SetBackdropColor(0.01, 0.024, 0.047, 0.88)
    inset:SetBackdropBorderColor(0.28, 0.39, 0.55, 0.80)
    Text(inset, "SHAMAN SHIELDS  /  MAELSTROM WEAPON", 15, -12, "GameFontNormalSmall")
    local subtitle = Text(inset, "Charge display and combat reminders", 15, -29, "GameFontDisableSmall")
    subtitle:SetTextColor(0.72, 0.78, 0.86)

    navStrip = CreateFrame("Frame", nil, config)
    navStrip:SetPoint("TOPLEFT", config, "TOPLEFT", 19, -91)
    SetSize(navStrip, 162, 579)
    navStrip:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=10, insets={left=3,right=3,top=3,bottom=3}})
    navStrip:SetBackdropColor(0.018, 0.038, 0.066, 0.94)
    navStrip:SetBackdropBorderColor(0.31, 0.41, 0.56, 0.9)
    Text(navStrip, "JUGGLER", 15, -14, "GameFontNormal")
    Text(navStrip, "SETTINGS", 15, -34, "GameFontDisableSmall")
    local tabs = {
        {"overview", "Home"}, {"visuals", "Visuals"}, {"combat", "Combat"},
        {"maelstrom", "Maelstrom"}, {"general", "General"},
    }
    for i, entry in ipairs(tabs) do
        local which, label = entry[1], entry[2]
        local tab = CreateFrame("Button", nil, navStrip)
        tab:SetPoint("TOPLEFT", navStrip, "TOPLEFT", 9, -60 - (i - 1) * 49)
        SetSize(tab, 144, 41)
        tab:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
            edgeSize=8, insets={left=2,right=2,top=2,bottom=2}})
        tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        tab.text:SetPoint("LEFT", tab, "LEFT", 18, 0)
        tab.text:SetText(label)
        tab.accent = tab:CreateTexture(nil, "OVERLAY")
        tab.accent:SetTexture("Interface\\Buttons\\WHITE8X8")
        tab.accent:SetVertexColor(0.23, 0.69, 1, 0.96)
        tab.accent:SetPoint("LEFT", tab, "LEFT", 4, 0)
        SetSize(tab.accent, 3, 26)
        tab:SetScript("OnClick", function() Open(which) end)
        tab:SetScript("OnEnter", function()
            if page ~= which then tab:SetBackdropBorderColor(0.45, 0.64, 0.84, 0.9) end
        end)
        tab:SetScript("OnLeave", function()
            if page ~= which then tab:SetBackdropBorderColor(0.28, 0.34, 0.43, 0.75) end
        end)
        navButtons[which] = tab
    end
    Text(navStrip, "Shortcuts", 15, -340, "GameFontNormalSmall")
    Text(navStrip, "/jug", 15, -366, "GameFontHighlightSmall")
    Text(navStrip, "/jug maelstrom", 15, -388, "GameFontHighlightSmall")
    Text(navStrip, "/jug unlock", 15, -410, "GameFontHighlightSmall")
    Text(navStrip, "Esc: close", 15, -490, "GameFontDisableSmall")

    local header = CreateFrame("Frame", nil, config)
    header:SetPoint("TOPLEFT", config, "TOPLEFT", 196, -91)
    SetSize(header, 574, 40)
    header:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=9, insets={left=2,right=2,top=2,bottom=2}})
    header:SetBackdropColor(0.03, 0.065, 0.12, 0.90)
    header:SetBackdropBorderColor(0.30, 0.43, 0.59, 0.82)
    pageHeading = Text(header, "Visuals", 14, -9, "GameFontNormalLarge")
    Text(header, "Storm  |  Water  |  Earth  |  Maelstrom", 288, -13, "GameFontDisableSmall")

    settingsBody = CreateFrame("Frame", nil, config)
    settingsBody:SetPoint("TOPLEFT", config, "TOPLEFT", 197, -140)
    settingsBody:SetPoint("BOTTOMRIGHT", config, "BOTTOMRIGHT", -18, 51)

    local footer = CreateFrame("Frame", nil, config)
    footer:SetPoint("BOTTOMLEFT", config, "BOTTOMLEFT", 18, 10)
    SetSize(footer, 755, 32)
    footer:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=8, insets={left=2,right=2,top=2,bottom=2}})
    footer:SetBackdropColor(0.03, 0.065, 0.12, 0.86)
    footer:SetBackdropBorderColor(0.26, 0.36, 0.50, 0.75)
    Button(footer, "Hide Window", 12, -4, 123, function() config:Hide() end)
    Text(footer, "Use /jug to reopen", 145, -10, "GameFontDisableSmall")
    Button(footer, "Help", 576, -4, 70, function() Open("general") end)
    Button(footer, "Close", 655, -4, 88, function() config:Hide() end)

    local overview, home = ScrollPage("Overview", 500)
    local visuals, visual = ScrollPage("Visuals", 542)
    local combat, fight = ScrollPage("Combat", 520)
    local general, misc = ScrollPage("General", 482)
    local maelstrom, stormPage = ScrollPage("Maelstrom", 545)
    pages = {overview=overview, visuals=visuals, combat=combat,
        general=general, maelstrom=maelstrom}

    MakeHomePage(home)
    MakeVisualsPage(visual)
    MakeCombatPage(fight)
    MakeMaelstromPage(stormPage)
    MakeGeneralPage(misc)

    -- Confirm destructive reset without leaving the settings window.
    resetConfirm = CreateFrame("Frame", nil, config)
    SetSize(resetConfirm, 420, 175)
    resetConfirm:SetPoint("CENTER", config, "CENTER", 0, 0)
    resetConfirm:SetFrameLevel(config:GetFrameLevel() + 25)
    resetConfirm:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=14, insets={left=4,right=4,top=4,bottom=4}})
    resetConfirm:SetBackdropColor(0.025, 0.045, 0.08, 0.98)
    resetConfirm:SetBackdropBorderColor(0.7, 0.46, 0.20, 0.94)
    Text(resetConfirm, "RESET ALL SETTINGS?", 20, -20, "GameFontNormalLarge")
    Text(resetConfirm, "This restores shield, Maelstrom and window defaults.", 20, -58, "GameFontHighlightSmall")
    Text(resetConfirm, "Your current profiles and positions will be replaced.", 20, -80, "GameFontDisableSmall")
    Button(resetConfirm, "Cancel", 28, -122, 167, function() resetConfirm:Hide() end)
    Button(resetConfirm, "Confirm Reset", 222, -122, 167, function()
        resetConfirm:Hide()
        ResetAll()
    end)
    resetConfirm:Hide()
    config:SetScript("OnHide", function() if resetConfirm then resetConfirm:Hide() end end)

    for _, pane in pairs(pages) do pane:Hide() end
    ApplyStyle()
    SetEditingShield(editingShield)
    UpdateControls()
    config:Hide()
end


-- The positioning grid replaces the Juggler popup while moving.
-- It uses Blizzard's WHITE8X8 texture and does not intercept mouse input.
local function GridLine()
    local texture = placement.grid:CreateTexture(nil, "ARTWORK")
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    table.insert(placement.lines, texture)
    return texture
end

local function DrawGrid()
    if not placement.grid then return end
    local grid = placement.grid
    local pitch = db.gridSize or 20
    local minorAlpha = 0.11
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if not w or not h or w <= 0 or h <= 0 then return end
    local cursor = 0
    local function useLine(x, y, width, height, strong, centre)
        cursor = cursor + 1
        local line = placement.lines[cursor] or GridLine()
        line:ClearAllPoints()
        line:SetPoint("CENTER", UIParent, "CENTER", x, y)
        SetSize(line, width, height)
        if centre then line:SetVertexColor(0.20, 0.72, 1, 0.48)
        elseif strong then line:SetVertexColor(0.36, 0.70, 1, 0.22)
        else line:SetVertexColor(0.52, 0.68, 0.82, minorAlpha) end
        line:Show()
    end
    local maxX = math.ceil(w / (pitch * 2))
    local maxY = math.ceil(h / (pitch * 2))
    for i=-maxX, maxX do
        useLine(i * pitch, 0, 1, h, math.mod(i, 5) == 0, i == 0)
    end
    for i=-maxY, maxY do
        useLine(0, i * pitch, w, 1, math.mod(i, 5) == 0, i == 0)
    end
    for i=cursor + 1, table.getn(placement.lines) do placement.lines[i]:Hide() end
end

local function SnapDisplay()
    if not db.snapEnabled or not display then return end
    local x, y = display:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if not (x and y and cx and cy) then return end
    local pitch = db.gridSize or 20
    local snapX = math.floor((x - cx) / pitch + 0.5) * pitch
    local snapY = math.floor((y - cy) / pitch + 0.5) * pitch
    display:ClearAllPoints()
    display:SetPoint("CENTER", UIParent, "CENTER", snapX, snapY)
end

local function UpdatePlacementPanel()
    if not placement.popup then return end
    if placement.snapButton then
        placement.snapButton:SetText(db.snapEnabled and "Snap: On" or "Snap: Off")
    end
    if placement.sizeButton then
        placement.sizeButton:SetText("Grid: " .. tostring(db.gridSize or 20))
    end
    if placement.coords then
        local x, y = display:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then
            placement.coords:SetText(string.format("Position: %d, %d", math.floor(x-cx+0.5), math.floor(y-cy+0.5)))
        end
    end
end

EndEditorUI = function()
    placement.active = false
    if placement.grid then placement.grid:Hide() end
    if placement.popup then placement.popup:Hide() end
end

FinishPlacement = function(save)
    if not placement.active then return end
    display:StopMovingOrSizing()
    if save then
        SnapDisplay()
        SavePosition()
    elseif placement.original then
        db.positionMode = placement.original.positionMode
        db.x, db.y = placement.original.x, placement.original.y
        PositionDisplay()
    end
    EndEditorUI()
    Lock(true)
    Open("visuals")
end

local function MakePlacementPanel()
    if placement.popup then return end
    local grid = CreateFrame("Frame", "JugglerPlacementGrid", UIParent)
    grid:SetAllPoints(UIParent)
    grid:SetFrameStrata("LOW")
    grid:EnableMouse(false)
    grid:Hide()
    grid:SetScript("OnSizeChanged", function() if placement.active then DrawGrid() end end)
    placement.grid = grid

    local popup = CreateFrame("Frame", "JugglerPlacementPanel", UIParent)
    SetSize(popup, 360, 279)
    popup:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=14, insets={left=4,right=4,top=4,bottom=4}})
    popup:SetBackdropColor(0.025, 0.045, 0.08, 0.96)
    popup:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -35, -120)
    popup:SetFrameStrata("DIALOG")
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    popup:Hide()
    placement.popup = popup
    Text(popup, "Juggler - Position Orbs", 17, -12, "GameFontNormal")
    Text(popup, "Drag the outlined box around your shield orbs.", 17, -42, "GameFontHighlightSmall")
    Text(popup, "Release to align with the grid.", 17, -60, "GameFontDisableSmall")
    placement.snapButton = Button(popup, "Snap: On", 16, -88, 154, function()
        db.snapEnabled = not db.snapEnabled
        SnapDisplay()
        UpdatePlacementPanel()
    end)
    placement.sizeButton = Button(popup, "Grid: 20", 188, -88, 154, function()
        local current = db.gridSize or 20
        db.gridSize = current == 5 and 10 or current == 10 and 20 or current == 20 and 40 or 5
        SnapDisplay()
        DrawGrid()
        UpdatePlacementPanel()
    end)
    placement.coords = Text(popup, "", 17, -124, "GameFontHighlightSmall")
    local function step(dx, dy)
        local unit = db.snapEnabled and (db.gridSize or 20) or 1
        local x, y = display:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if not (x and y and cx and cy) then return end
        x, y = x - cx, y - cy
        if db.snapEnabled then
            x = math.floor(x / unit + 0.5) * unit
            y = math.floor(y / unit + 0.5) * unit
        end
        display:ClearAllPoints()
        display:SetPoint("CENTER", UIParent, "CENTER", x + dx * unit, y + dy * unit)
        UpdatePlacementPanel()
    end
    Button(popup, "Left", 16, -146, 78, function() step(-1, 0) end)
    Button(popup, "Right", 101, -146, 78, function() step(1, 0) end)
    Button(popup, "Up", 186, -146, 74, function() step(0, 1) end)
    Button(popup, "Down", 267, -146, 75, function() step(0, -1) end)
    Text(popup, "Nudge by grid step, or 1 pixel with Snap off.", 17, -180, "GameFontDisableSmall")
    Button(popup, "Lock and Save", 16, -207, 205, function() FinishPlacement(true) end)
    Button(popup, "Cancel", 229, -207, 113, function() FinishPlacement(false) end)
    Text(popup, "Esc or Cancel restores the previous position.", 17, -249, "GameFontDisableSmall")
    popup:SetScript("OnHide", function()
        if placement.active then FinishPlacement(false) end
    end)
    table.insert(UISpecialFrames, "JugglerPlacementPanel")
end

BeginPlacement = function()
    if placement.active then
        if placement.popup then placement.popup:Show() end
        return
    end
    MakePlacementPanel()
    placement.original = {positionMode=db.positionMode, x=db.x, y=db.y}
    placement.active = true
    if config and config:IsShown() then config:Hide() end
    Lock(false)
    placement.grid:Show()
    SnapDisplay()
    DrawGrid()
    UpdatePlacementPanel()
    placement.popup:Show()
end

local function CreateDisplay()
    display = CreateFrame("Frame", "JugglerDisplay", UIParent)
    display:SetFrameStrata("MEDIUM")
    display:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", tile=true, tileSize=16,
        edgeSize=14, insets={left=4,right=4,top=4,bottom=4}})

    display:SetMovable(true)
    display:SetClampedToScreen(true)
    display:RegisterForDrag("LeftButton")
    display:SetScript("OnDragStart", function()
        if not db.locked then display:StartMoving() end
    end)
    display:SetScript("OnDragStop", function()
        display:StopMovingOrSizing()
        if not db.locked then
            if placement.active then
                SnapDisplay()
                UpdatePlacementPanel()
            else
                SavePosition()
            end
        end
    end)
    display:EnableMouse(false)
    local dragLabel = display:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dragLabel:SetPoint("TOP", display, "TOP", 0, -5)
    dragLabel:SetText("Drag Juggler")
    dragLabel:Hide()
    controls.dragLabel = dragLabel

    controls.previewArt = {}
    overflowCount = display:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    overflowCount:Hide()
    alertDriver = CreateFrame("Frame", nil, UIParent)
    alertDriver:SetScript("OnUpdate", UpdateAlert)
    alertDriver:Hide()
    pulseDriver = CreateFrame("Frame", nil, UIParent)
    pulseDriver:SetScript("OnUpdate", UpdatePulse)
    pulseDriver:Hide()
    refreshDriver = CreateFrame("Frame", nil, UIParent)
    refreshDriver:SetScript("OnUpdate", UpdateRefresh)
    refreshDriver:Hide()

    for i = 1, 3 do
        local anchor = CreateFrame("Frame", nil, display)
        anchors[i] = anchor
        local art = OrbArt(anchor)
        art:SetPoint("CENTER", anchor, "CENTER")
        shells[i] = art
        local charge = OrbArt(anchor)
        charge:SetPoint("CENTER", anchor, "CENTER")
        charge:SetFrameLevel(anchor:GetFrameLevel() + 3)
        charge:Hide()
        chargeArt[i] = charge
        local bright = OrbArt(anchor)
        bright:SetPoint("CENTER", anchor, "CENTER")
        bright:Hide()
        bright:SetFrameLevel(anchor:GetFrameLevel() + 4)
        controls.previewArt[i] = bright

        -- Dedicated reminder overlay. A confirmed missing shield is required.
        local pulse = OrbArt(anchor)
        pulse:SetPoint("CENTER", anchor, "CENTER")
        pulse:SetFrameLevel(anchor:GetFrameLevel() + 5)
        pulse:SetAlpha(0)
        pulseArt[i] = pulse
        local refreshed = OrbArt(anchor)
        refreshed:SetPoint("CENTER", anchor, "CENTER")
        refreshed:SetFrameLevel(anchor:GetFrameLevel() + 6)
        refreshed:SetAlpha(0)
        refreshArt[i] = refreshed
        local warning = OrbArt(anchor)
        warning:SetPoint("CENTER", anchor, "CENTER")
        warning:SetFrameLevel(anchor:GetFrameLevel() + 7)
        warning:SetAlpha(0)
        alertArt[i] = warning
    end
    UpdateLayout()
    PositionDisplay()
    SetShown(display, db.enabled)
end

local function ReadPlayerAuras()
    local shield, charges, remaining, maelstrom
    local unreadable = false
    for slot = 0, 31 do
        local index, untilCancelled = GetPlayerBuff(slot, "HELPFUL")
        if index and index >= 0 then
            auraTooltip:SetOwner(UIParent, "ANCHOR_NONE")
            auraTooltip:ClearLines()
            auraTooltip:SetPlayerBuff(index)
            local nameLine = _G.JugglerAuraTooltipTextLeft1
            local name
            if auraTooltip:NumLines() > 0 and nameLine then name = nameLine:GetText() end
            auraTooltip:Hide()
            if not name or name == "" then
                unreadable = true
            elseif SHIELD_BY_AURA[name] then
                shield = SHIELD_BY_AURA[name]
                -- Active single-application auras may report zero additional stacks.
                charges = math.max(1, tonumber(GetPlayerBuffApplications(index)) or 1)
                if untilCancelled ~= 1 and untilCancelled ~= true then
                    remaining = GetPlayerBuffTimeLeft(index)
                end
            elseif name == "Maelstrom Weapon" then
                maelstrom = tonumber(GetPlayerBuffApplications(index)) or 0
            end
        end
    end
    return shield, charges, remaining, maelstrom, unreadable
end

DetectShield = function()
    local ok, found, charges, remaining, maelstrom, unreadable
    local locale = GetLocale and GetLocale() or "enUS"
    local english = locale == "enUS" or locale == "enGB"
    if english and auraTooltip and GetPlayerBuff and GetPlayerBuffApplications and GetPlayerBuffTimeLeft then
        ok, found, charges, remaining, maelstrom, unreadable = pcall(ReadPlayerAuras)
        if not ok then auraTooltip:Hide() end
    end
    if not ok or (not found and unreadable) then
        sourceName = english and "player buff scan unavailable" or "English aura names required"
        shieldPresent, confirmedMissing, shieldCharges = false, false, 0
        expiryAt, expiryWarned = nil, false
        StopPulse()
        StopAlert()
        StopRefresh()
    else
        local now = GetTime()
        local newExpiry = type(remaining) == "number" and remaining > 0 and (now + remaining) or nil
        local gained = found and (not shieldPresent or currentShield ~= found)
        local renewed = newExpiry and expiryAt and newExpiry > expiryAt + 2
        shieldPresent, confirmedMissing = found ~= nil, found == nil
        shieldCharges = charges or 0
        sourceName = "1.12 player buff scan"
        if found and found ~= currentShield then
            currentShield = found
            LoadProfile(currentShield)
            if not (config and config:IsShown()) then editingShield = currentShield end
            UpdateLayout()
            ApplyStyle()
        end
        if shieldPresent then
            db.lastShield = currentShield
            StopPulse()
            nextReminderAt = 0
            if gained or renewed then
                StopAlert()
                expiryWarned = false
                BeginRefresh()
            end
            expiryAt = newExpiry
        else
            expiryAt, expiryWarned = nil, false
            StopAlert()
            StopRefresh()
            StartPulse()
        end
    end
    for i = 1, 3 do SetShown(chargeArt[i], i <= shieldCharges) end
    if shieldCharges > 3 then overflowCount:SetText("x" .. shieldCharges) end
    SetShown(overflowCount, shieldCharges > 3)
    JugglerMaelstrom.SetStacks(ok and maelstrom or 0)
end

local function Setup()
    JugglerDB = type(JugglerDB) == "table" and JugglerDB or
        (type(ShieldWatchDB) == "table" and ShieldWatchDB) or {}
    db = JugglerDB
    db.enabled = db.enabled ~= false
    db.maelstromEnabled = db.maelstromEnabled ~= false
    -- One-time alignment migration: older offsets were relative to the large drag frame.
    -- Reset only the two offsets, preserving shield profiles, artwork, and effect width.
    if db.maelstromAnchorVersion ~= 2 then
        db.maelstromX, db.maelstromY = 0, 0
        db.maelstromAnchorVersion = 2
    end
    db.maelstromX = Clamp(db.maelstromX, -80, 80) or 0
    db.maelstromY = Clamp(db.maelstromY, -60, 60) or 0
    db.maelstromWidth = Clamp(db.maelstromWidth, 65, 135) or 100
    db.maelstromWhiteCore = Clamp(db.maelstromWhiteCore, 0, 5) or 3
    db.maelstromScale = Clamp(db.maelstromScale, 50, 200) or 100
    db.pulseEnabled = db.pulseEnabled ~= false
    -- Convert earlier seconds-per-cycle settings to quarter-pulses per second.
    db.pulseRate = Clamp(db.pulseRate, 1, 16) or
        Clamp(40 / (tonumber(db.pulseCycle) or 20), 1, 16) or 2
    db.pulseMaxAlpha = Clamp(db.pulseMaxAlpha, 0, 100) or 29
    db.pulseDuration = Clamp(db.pulseDuration, 10, 50) or 20
    db.pulseInCombat = db.pulseInCombat ~= false
    db.pulseAfterCombat = false -- Retired: finish current pulse, never initiate after combat.
    db.pulseOnEnter = db.pulseOnEnter ~= false
    db.pulseOnLost = db.pulseOnLost ~= false
    db.pulseOnAggro = db.pulseOnAggro ~= false
    db.aggroDelay = Clamp(db.aggroDelay, 10, 50) or 20
    db.showEmpty = db.showEmpty ~= false
    db.dimAlpha = Clamp(db.dimAlpha, 0, 100) or 28
    db.refreshEnabled = db.refreshEnabled ~= false
    db.size = Clamp(db.size, 16, 80) or 36
    db.gap = Clamp(db.gap, -12, 30) or 0
    db.locked = db.locked ~= false
    db.orientation = db.orientation == "vertical" and "vertical" or "horizontal"
    db.depleteFrom = db.depleteFrom or (db.orientation == "vertical" and "up" or "left")
    db.positionMode = db.positionMode == "custom" and "custom" or "player"
    db.x, db.y = Clamp(db.x, -4000, 4000) or 0, Clamp(db.y, -4000, 4000) or 0
    db.windowX, db.windowY = Clamp(db.windowX, -4000, 4000) or 0, Clamp(db.windowY, -4000, 4000) or 0
    db.windowScale = Clamp(db.windowScale, 75, 125) or 100
    if db.settingsWindowVersion ~= 7 then
        -- Keep user-selected window placement and scale; centre fresh installs.
        if db.settingsWindowVersion == nil then db.windowX, db.windowY = 0, 0 end
        db.settingsWindowVersion = 7
    end
    db.snapEnabled = db.snapEnabled ~= false
    db.gridSize = (db.gridSize == 5 or db.gridSize == 10 or db.gridSize == 20 or db.gridSize == 40) and db.gridSize or 20
    db.profiles = type(db.profiles) == "table" and db.profiles or {}
    -- Saved 2.0.3 settings become the initial profiles on upgrade.
    for _, which in ipairs(SHIELD_ORDER) do
        local p = db.profiles[which]
        if type(p) ~= "table" then
            p = NewProfile()
            db.profiles[which] = p
        end
        if p.pulseRate == nil then
            p.pulseRate = Clamp(40 / (tonumber(p.pulseCycle) or tonumber(db.pulseCycle) or 20), 1, 16) or 2
        end
        p.pulseRate = Clamp(p.pulseRate, 1, 16) or 2
        p.pulseDuration = Clamp(p.pulseDuration, 10, 50) or 20
        for _, key in ipairs(PROFILE_FIELDS) do if p[key] == nil then p[key] = db[key] end end
        p.pulseInCombat = p.pulseInCombat ~= false
        p.pulseAfterCombat = p.pulseAfterCombat ~= false
    end
    currentShield = SHIELDS[db.lastShield] and db.lastShield or "lightning"
    LoadProfile(currentShield)
    editingShield = currentShield
    EnsureDirectionForOrientation()
    inCombat = UnitAffectingCombat("player") and true or false
    auraTooltip = CreateFrame("GameTooltip", "JugglerAuraTooltip", UIParent, "GameTooltipTemplate")
    auraTooltip:Hide()
    CreateDisplay()
    MakeSettings()
    JugglerMaelstrom.SetWhiteCore(db.maelstromWhiteCore)
    JugglerMaelstrom.SetTuning(db.maelstromX, db.maelstromY, db.maelstromWidth, db.maelstromScale)
    JugglerMaelstrom.Initialize(display, db.maelstromEnabled)
    UpdateMaelstromLayout()
    ApplyStyle()
    Lock(true)
    DetectShield()
    local monitor = CreateFrame("Frame", nil, UIParent)
    local elapsed = 0
    monitor:SetScript("OnUpdate", function()
        elapsed = elapsed + arg1
        if elapsed < 0.75 then return end
        elapsed = 0
        DetectShield()
        UpdateExpiry()
    end)
end

-- Init at login, retry at world entry or first /juggle if character data wasn't ready.
local initialized, startupError = false, nil
local function EnsureSetup()
    if initialized then return true end
    if startupError then return false, "failed" end
    if not UnitClass then return false, "pending" end
    local className, classToken = UnitClass("player")
    if not className and not classToken then return false, "pending" end
    if classToken ~= "SHAMAN" and className ~= "Shaman" then
        return false, "class"
    end
    local ok, err = pcall(Setup)
    if not ok then
        if display then display:Hide() end
        if config then config:Hide() end
        startupError = tostring(err)
        Say("Startup failed: " .. startupError)
        return false, "failed"
    end
    initialized = true
    return true
end

SLASH_JUGGLER1 = "/juggle"
SLASH_JUGGLER2 = "/jug"
local function MaelstromCommand(arg)
    if arg == "on" or arg == "off" then
        db.maelstromEnabled = arg == "on"
        if JugglerMaelstrom then JugglerMaelstrom.SetEnabled(db.maelstromEnabled) end
        UpdateControls()
    elseif arg == "test4" or arg == "test5" or arg == "stop" then
        if JugglerMaelstrom then
            JugglerMaelstrom.Test(arg == "test4" and 4 or arg == "test5" and 5 or 0)
        end
        Preview(arg ~= "stop")
    elseif arg == "status" then
        if JugglerMaelstrom then JugglerMaelstrom.Status() end
    elseif arg == "" or arg == "settings" then Open("maelstrom")
    else
        local _, _, key, value = string.find(arg, "^(%S+)%s+([%+%-]?%d+)$")
        local slider = ({x=controls.maelX, y=controls.maelY,
            width=controls.maelWidth, scale=controls.maelScale,
            white=controls.maelWhite})[key]
        local lo, hi = key == "x" and -80 or key == "y" and -60 or key == "white" and 0 or
                key == "scale" and 50 or 65,
            key == "x" and 80 or key == "y" and 60 or key == "white" and 100 or
                key == "scale" and 200 or 135
        if slider and tonumber(value) and tonumber(value) >= lo and tonumber(value) <= hi then
            if key == "white" then
                slider:SetValue(Clamp(tonumber(value) / 20, 0, 5))
            else
                slider:SetValue(tonumber(value))
            end
        else Say("Use /jug maelstrom [on|off|test4|test5|stop|x N|y N|width N|scale 50-200|white 0-100]") end
    end
end

local function PulseCommand(arg)
    local _, _, sub, val = string.find(arg, "^(%S+)%s*(.-)%s*$")
    if sub == "speed" then
        local n = tonumber(val)
        if n and n >= 0.25 and n <= 4 then
            controls.rate:SetValue(Clamp(n * 4, 1, 16))
        else Say("Pulse speed: 0.25 to 4 pulses/sec in 0.25 increments.") end
    elseif sub == "cycle" then
        local n = tonumber(val)
        if n and n >= 0.25 and n <= 5 then
            controls.rate:SetValue(Clamp(4 / n, 1, 16))
        else Say("Pulse cycle: 0.25 to 5 seconds.") end
    elseif sub == "duration" or sub == "hold" then
        local n = tonumber(val)
        if n and n >= 1 and n <= 5 then
            controls.duration:SetValue(Clamp(n * 10, 10, 50))
        else Say("Pulse duration: 1-5 seconds.") end
    elseif sub == "alpha" then
        local n = tonumber(val)
        if n and n >= 0 and n <= 100 then controls.alpha:SetValue(Clamp(n, 0, 100))
        else Say("Pulse max alpha: 0-100%.") end
    elseif arg == "on" or arg == "off" then
        ChangeProfileField("pulseEnabled", arg == "on")
        if editingShield == currentShield and not db.pulseEnabled then StopPulse() end
        UpdateControls()
    else Say("Use /jug pulse on|off, speed 0.5, alpha 29, duration 2.") end
end

local function ReportStatus()
    DetectShield()
    local shieldName = shieldPresent and SHIELDS[currentShield].name or (confirmedMissing and "none" or "unknown")
    Say("Combat=" .. tostring(inCombat) .. ", shieldPresent=" .. tostring(shieldPresent) ..
        ", confirmedMissing=" .. tostring(confirmedMissing) .. ", charges=" .. shieldCharges ..
        ", source=" .. sourceName .. ", shield=" .. shieldName)
    Say("Pulse=" .. tostring(db.pulseEnabled and db.pulseInCombat) ..
        ", next reminder=" .. math.max(0, math.floor(nextReminderAt - GetTime())) .. "s")
    JugglerMaelstrom.Status()
end

local function ResetCommand(cmd, arg)
    if cmd == "reset" then
        if arg == "window" then ResetWindow()
        elseif arg == "position" then ResetPosition()
        elseif arg == "all" then ResetAll()
        else Open("reset") end
    elseif cmd == "anchor" then ResetPosition()
    end
end

SlashCmdList.JUGGLER = function(input)
    if not initialized then
        local ok, reason = EnsureSetup()
        if not ok then
            if reason == "class" then
                Say("Juggler is available on Shaman characters.")
            elseif reason == "pending" then
                Say("Character information is still loading. Try /juggle again.")
            else
                Say("Startup failed: " .. tostring(startupError))
            end
            return
        end
    end
    local _, _, cmd, arg = string.find(string.lower(input or ""), "^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" or cmd == "open" or cmd == "show" then Open(lastTab or "visuals")
    elseif cmd == "visuals" then Open("visuals")
    elseif cmd == "combat" then Open("combat")
    elseif cmd == "general" or cmd == "window" then Open("general")
    elseif cmd == "toggle" then
        if config and config:IsShown() then config:Hide() else Open(lastTab or "visuals") end
    elseif cmd == "close" or cmd == "hide" then
        if config then config:Hide() end
    elseif cmd == "help" or cmd == "?" then Open("general")
    elseif cmd == "unlock" or cmd == "move" then BeginPlacement()
    elseif cmd == "lock" then
        if placement.active then FinishPlacement(true) else Lock(true) end
    elseif cmd == "horizontal" or cmd == "vertical" then
        ChangeProfileField("orientation", cmd)
        ChangeProfileField("depleteFrom", cmd == "horizontal" and "left" or "up")
        if editingShield == currentShield then UpdateLayout() end
        UpdateControls()
    elseif cmd == "orientation" or cmd == "stack" then
        if arg == "horizontal" or arg == "vertical" then
            ChangeProfileField("orientation", arg)
            ChangeProfileField("depleteFrom", arg == "horizontal" and "left" or "up")
            if editingShield == currentShield then UpdateLayout() end
            UpdateControls()
        else Open("visuals") end
    elseif cmd == "direction" or (cmd == "empty" and
        (arg == "left" or arg == "right" or arg == "up" or arg == "down" or
         arg == "left-right-middle" or arg == "right-left-middle" or
         arg == "lrm" or arg == "rlm")) then
        if arg == "left" or arg == "right" or arg == "up" or arg == "down" or
            arg == "left-right-middle" or arg == "right-left-middle" or
            arg == "lrm" or arg == "rlm" then
            local p = EditingProfile()
            local direction = (arg == "lrm" and "left-right-middle") or
                (arg == "rlm" and "right-left-middle") or arg
            if (p.orientation == "horizontal" and
                (direction == "left" or direction == "right" or
                 direction == "left-right-middle" or direction == "right-left-middle")) or
                (p.orientation == "vertical" and (direction == "up" or direction == "down")) then
                ChangeProfileField("depleteFrom", direction)
                if editingShield == currentShield then UpdateLayout() end
                UpdateControls()
            else Say("Direction does not match the selected layout.") end
        else Open("visuals") end
    elseif cmd == "preview" or cmd == "test" then Preview(not preview)
    elseif cmd == "maelstrom" or cmd == "mael" then
        MaelstromCommand(arg)
    elseif cmd == "pulse" then
        PulseCommand(arg)
    elseif cmd == "trigger" then
        local _, _, kind, setting = string.find(arg, "^(%S+)%s+(%S+)$")
        local field = ({enter="pulseInCombat", lost="pulseInCombat", combat="pulseInCombat"})[kind]
        if field and (setting == "on" or setting == "off") then
            ChangeProfileField(field, setting == "on")
            UpdateControls()
        else Say("Use /jug trigger combat on|off. Post-combat pulses are not started.") end
    elseif cmd == "aggro" then
        Say("Aggro is not used. Confirmed missing shields pulse for 2 seconds, then every 15 seconds.")
    elseif cmd == "profile" then
        local id = arg == "storm" and "lightning" or arg
        if SHIELDS[id] then
            SetEditingShield(id)
            Open("visuals")
        else Say("Use /juggle profile storm|water|earth.") end
    elseif cmd == "empty" then
        if arg == "show" or arg == "hide" then
            ChangeProfileField("showEmpty", arg == "show")
            if editingShield == currentShield then UpdateEmpty() end
            UpdateControls()
        else Say("Use /juggle empty show|hide.") end
    elseif cmd == "dim" then
        local n = Clamp(arg, 0, 100)
        if n then controls.dim:SetValue(n) else Say("Dim opacity: 0-100%.") end
    elseif cmd == "refresh" then
        if arg == "on" or arg == "off" then
            ChangeProfileField("refreshEnabled", arg == "on")
            if editingShield == currentShield and not db.refreshEnabled then StopRefresh() end
            UpdateControls()
        else Say("Use /juggle refresh on|off.") end
    elseif cmd == "nudge" then
        if arg == "left" then Nudge(-1,0)
        elseif arg == "right" then Nudge(1,0)
        elseif arg == "up" then Nudge(0,1)
        elseif arg == "down" then Nudge(0,-1)
        else Say("Use /juggle nudge left|right|up|down.") end
    elseif cmd == "on" or cmd == "off" then
        SetDisplayEnabled(cmd == "on")
    elseif cmd == "size" or cmd == "gap" or cmd == "spacing" then
        local lo, hi = cmd == "size" and 16 or -12, cmd == "size" and 80 or 30
        local n = Clamp(arg, lo, hi)
        if n then
            if cmd == "size" then controls.size:SetValue(n) else controls.gap:SetValue(n) end
        else Say("Value must be between " .. lo .. " and " .. hi .. ".") end
    elseif cmd == "status" or cmd == "diagnose" then
        ReportStatus()
    elseif cmd == "style" or cmd == "next" or cmd == "prev" or cmd == "random" then
        Say("Storm, Water and Earth switch automatically with your shield.")
    elseif cmd == "scale" then
        local n = Clamp(arg, 75, 125)
        if n then
            if controls.windowScale then controls.windowScale:SetValue(n) end
        else Say("Window scale: 75-125%.") end
    elseif cmd == "reset" or cmd == "anchor" then ResetCommand(cmd, arg)
    else Say("Unknown command. Type /juggle help.") end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_AURAS_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function()
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        if not EnsureSetup() then return end
        if event == "PLAYER_ENTERING_WORLD" then
            inCombat = UnitAffectingCombat("player") and true or false
            if db.positionMode == "player" then PositionDisplay() end
            DetectShield()
        end
    elseif initialized then
        if event == "PLAYER_REGEN_DISABLED" then
            inCombat = true
            nextReminderAt = 0
        elseif event == "PLAYER_REGEN_ENABLED" then
            inCombat = false
            nextReminderAt = 0
        end
        DetectShield()
    end
end)
