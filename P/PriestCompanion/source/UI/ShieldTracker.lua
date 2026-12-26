-- Read-only shield HUD and opt-in prototype controls.
local PC = PriestCompanion
local tracker = PC.Modules.ShieldTracker
local scroll = PC.UI.ShieldTrackerOptionsPanel
local child = PC.UI.ToolsShieldContent
if not tracker or not scroll or not child then return end
local hud = CreateFrame("Frame", "PriestCompanionShieldTracker", UIParent)
PC.UI.ShieldTracker = hud
-- Compact horizontal layout: small icon + thin framed bar + duration.
hud:SetWidth(274)
hud:SetHeight(20)
hud:SetFrameStrata("MEDIUM")
hud:SetMovable(true)
hud:EnableMouse(true)
hud:RegisterForDrag("LeftButton")
hud:SetClampedToScreen(true)
hud:Hide()
local barFrame = CreateFrame("Frame", nil, hud)
barFrame:SetWidth(200)
barFrame:SetHeight(16)
barFrame:SetPoint("LEFT", hud, "LEFT", 18, 0)
barFrame:EnableMouse(false)
barFrame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true,
    tileSize = 8, edgeSize = 9, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
barFrame:SetBackdropColor(0, 0, 0, 0.5)
barFrame:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
local icon = hud:CreateTexture(nil, "ARTWORK")
icon:SetTexture("Interface\\Icons\\Spell_Holy_PowerWordShield")
icon:SetWidth(16)
icon:SetHeight(16)
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
icon:SetPoint("RIGHT", barFrame, "LEFT", -2, 0)
local timeText = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
timeText:SetPoint("LEFT", barFrame, "RIGHT", 4, 0)
timeText:SetWidth(50)
timeText:SetJustifyH("LEFT")
local bar = CreateFrame("StatusBar", nil, barFrame)
bar:SetPoint("TOPLEFT", barFrame, "TOPLEFT", 2, -2)
bar:SetPoint("BOTTOMRIGHT", barFrame, "BOTTOMRIGHT", -2, 2)
bar:EnableMouse(false)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetMinMaxValues(0, 1)
local amount = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
amount:SetPoint("CENTER", bar, "CENTER", 0, 0)
local previewLabel = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
previewLabel:SetPoint("BOTTOM", barFrame, "TOP", 0, 2)
previewLabel:SetText("PREVIEW")
previewLabel:SetTextColor(0.5, 0.8, 1)
previewLabel:Hide()
local preview = false
local moving = false
local Render, RefreshOptions, RenderSchools
local schoolLayoutKey
local durationBinding, durationObject, boundExpiry
local nativeFailed = false
local function StopNativeCountdown()
    if durationBinding then pcall(durationBinding.SetEnabled, durationBinding, false) end
    boundExpiry = nil
    tracker.SetNativeCountdown(false)
end
local function NativeCountdown(data)
    if nativeFailed or preview or not data.expiresAt or not data.timeLeft then return false end
    if type(C_DurationUtil) ~= "table" or type(C_DurationUtil.CreateDuration) ~= "function"
    or type(C_DurationUtil.CreateDurationTextBinding) ~= "function"
    or type(C_StringUtil) ~= "table" or type(C_StringUtil.CreateNumericRuleFormatter) ~= "function" then return false end
    local ok = pcall(function()
        if not durationBinding then
            durationObject = C_DurationUtil.CreateDuration()
            local formatter = C_StringUtil.CreateNumericRuleFormatter()
            formatter:AddBreakpoint({ threshold = 5, format = "%.3fs" })
            formatter:AddBreakpoint({ threshold = 0, format = "|cffff2626%.3fs|r" })
            durationBinding = C_DurationUtil.CreateDurationTextBinding()
            durationBinding:SetEnabled(false)
            durationBinding:SetFontString(timeText)
            durationBinding:SetFormatter(formatter)
            durationBinding:SetExpiredText("|cffff26260.000s|r")
            durationBinding:SetUpdateInterval(0.01)
        end
        if boundExpiry ~= data.expiresAt then
            durationObject:SetTimeFromEnd(data.expiresAt, math.max(data.timeLeft, 0.001))
            durationBinding:SetDuration(durationObject)
            boundExpiry = data.expiresAt
        end
        timeText:SetTextColor(0.95, 0.95, 0.95)
        durationBinding:SetEnabled(true)
    end)
    if not ok then
        nativeFailed = true
        StopNativeCountdown()
        return false
    end
    tracker.SetNativeCountdown(true)
    return true
end
local function StopMoving()
    if not moving then return end
    moving = false
    hud:StopMovingOrSizing()
    local x, y = hud:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if x and y and cx and cy then tracker.SetPosition(x - cx, y - cy) end
end
hud:SetScript("OnDragStart", function()
    if not tracker.GetOption("locked") then moving = true; hud:StartMoving() end
end)
hud:SetScript("OnDragStop", StopMoving)
hud:SetScript("OnHide", function()
    StopMoving()
    StopNativeCountdown()
end)
function hud.SetPreview(value)
    preview = value and tracker.GetOption("enabled") and true or false
    Render()
    if RefreshOptions then RefreshOptions() end
end
Render = function()
    local enabled = tracker.GetOption("enabled")
    if not enabled then preview = false end
    if tracker.GetOption("locked") and moving then StopMoving() end
    if not moving then
        hud:ClearAllPoints()
        hud:SetPoint("CENTER", UIParent, "CENTER", tracker.GetOption("x"), tracker.GetOption("y"))
    end
    local data = tracker.GetState()
    local layoutKey = tostring(enabled) .. tostring(tracker.GetOption("schoolAbsorbs"))
        .. tostring(preview) .. tostring(data.active) .. tostring(moving)
    if RenderSchools and schoolLayoutKey ~= layoutKey then
        schoolLayoutKey = layoutKey
        RenderSchools()
    end
    if not enabled or (not preview and not data.active and not moving) then
        StopNativeCountdown(); hud:Hide(); return
    end
    barFrame:SetBackdropBorderColor(preview and 0.3 or 0.5,
        preview and 0.65 or 0.5, preview and 1 or 0.5, 1)
    if preview then previewLabel:Show() else previewLabel:Hide() end
    if preview then
        data = { remaining = 600, maximum = 942, timeLeft = 18, reason = "Preview - base estimate" }
    end
    if data.remaining and data.maximum then
        bar:SetMinMaxValues(0, data.maximum)
        bar:SetValue(data.remaining)
        bar:SetStatusBarColor(0.5, 0.8, 1)
        amount:SetText(math.floor(data.remaining) .. " / " .. math.floor(data.maximum))
    else
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        bar:SetStatusBarColor(0.4, 0.4, 0.5)
        amount:SetText("Absorb unknown")
    end
    if NativeCountdown(data) then
        -- C++ updates the text; the absorption bar remains damage-driven.
    elseif data.timeLeft then
        StopNativeCountdown()
        timeText:SetText(string.format("%.3fs", data.timeLeft))
        if data.timeLeft < 5 then timeText:SetTextColor(1, 0.15, 0.15)
        else timeText:SetTextColor(0.95, 0.95, 0.95) end
    else
        StopNativeCountdown()
        timeText:SetText("?s")
        timeText:SetTextColor(0.7, 0.7, 0.7)
    end
    hud:Show()
end
local function Label(text, x, y, width, font)
    local label = child:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", child, "TOPLEFT", x, -y)
    label:SetWidth(width or 355)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end
Label("Shield Tracker (prototype)", 14, 12, 355, "GameFontNormal")
Label("Tracks Power Word: Shield on you, whether cast by you or another Priest.", 14, 38)
local function Checkbox(name, text, y, key, help)
    local check = CreateFrame("CheckButton", name, child, "UICheckButtonTemplate")
    check:SetWidth(24)
    check:SetHeight(24)
    check:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -y)
    local caption = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    caption:SetPoint("LEFT", check, "RIGHT", 4, 0)
    caption:SetText(text)
    check.optionCaption = caption
    local hit = CreateFrame("Button", nil, child)
    hit:SetPoint("LEFT", check, "RIGHT", 4, 0)
    hit:SetWidth(300)
    hit:SetHeight(24)
    check.optionHitBox = hit
    check:SetScript("OnClick", function()
        tracker.SetOption(key, this:GetChecked() == 1 or this:GetChecked() == true)
    end)
    hit:SetScript("OnClick", function() tracker.SetOption(key, not tracker.GetOption(key)) end)
    if help then
        local function ShowHelp()
            if not GameTooltip then return end
            GameTooltip:SetOwner(check,"ANCHOR_RIGHT")
            GameTooltip:SetText(text)
            GameTooltip:AddLine(help,1,1,1,true)
            GameTooltip:Show()
        end
        local function HideHelp() if GameTooltip then GameTooltip:Hide() end end
        check:SetScript("OnEnter",ShowHelp); check:SetScript("OnLeave",HideHelp)
        hit:SetScript("OnEnter",ShowHelp); hit:SetScript("OnLeave",HideHelp)
    end
    return check
end
local enable = Checkbox("PriestCompanionShieldEnable", "Enable", 67, "enabled")
local locked = Checkbox("PriestCompanionShieldLocked", "Lock position", 99, "locked")
local schoolOption = Checkbox("PriestCompanionSchoolAbsorbs", "School absorbs / protection potions", 465, "schoolAbsorbs",
    "Show separate bars for active school absorbs and protection potions. ClassicAPI permits damage attribution when only one matching absorb is active. Overlaps, reloads and missing data show unknown capacity. Disable stops this feature's events and updates.")
Label("Separate bars show school-specific absorbs on you. Values are base estimates, including variable potion rolls. Overlapping eligible shields make attribution unknown. Without ClassicAPI, only aura presence and duration are shown.", 14, 500)
local providerLabel = Label("", 14, 141)
Label("A gray bar means the shield is present, but its remaining absorption is unknown.",
    14, 179)
Label("Estimated values start from the rank's base amount, or a learned value from a previous shield break. Talents, gear and OctoWoW modifiers can still change the result.",
    14, 225)
Label("Casts missed during reload remain unknown. Other possible absorbs may make the amount unknown. This version does not track shields on party or raid members.",
    14, 283)
Label("Learning uses a recent damaging hit plus shield removal, with no known competing absorb. A very close expiry may be indistinguishable from a break; dispels are excluded when their event is available.",
    14, 330)
local previewButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
previewButton:SetWidth(145)
previewButton:SetHeight(24)
previewButton:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -380)
previewButton:SetText("Preview Shield")
previewButton:SetScript("OnClick", function() hud.SetPreview(not preview) end)
local reset = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
reset:SetWidth(145)
reset:SetHeight(24)
reset:SetPoint("LEFT", previewButton, "RIGHT", 18, 0)
reset:SetText("Reset position")
reset:SetScript("OnClick", function() StopMoving(); tracker.ResetPosition() end)
local resetLearned = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
resetLearned:SetWidth(145)
resetLearned:SetHeight(24)
resetLearned:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -414)
resetLearned:SetText("Reset learned values")
local resetLearnedArmed = false
resetLearned:SetScript("OnClick", function()
    if not resetLearnedArmed then
        resetLearnedArmed = true
        resetLearned:SetText("Confirm reset")
        return
    end
    tracker.ResetLearned()
    resetLearnedArmed = false
    resetLearned:SetText("Reset learned values")
end)
Label("Clears saved values for you and other priest casters; an active shield returns to its rank base estimate.",
    174, 414, 200)
RefreshOptions = function()
    enable:SetChecked(tracker.GetOption("enabled") and 1 or nil)
    locked:SetChecked(tracker.GetOption("locked") and 1 or nil)
    schoolOption:SetChecked(tracker.GetOption("schoolAbsorbs") and 1 or nil)
    providerLabel:SetText("Events: " .. tracker.GetProvider() .. " | Auras: " .. tracker.GetAuraProvider())
    PC.UI.SetModuleOptionsEnabled(child, enable, tracker.GetOption("enabled"))
    previewButton:SetText(preview and "Close Preview" or "Preview Shield")
end
scroll.Refresh = function() RefreshOptions(); Render() end
scroll:SetScript("OnShow", scroll.Refresh)
scroll:SetScript("OnHide", function()
    hud.SetPreview(false)
    resetLearnedArmed = false
    resetLearned:SetText("Reset learned values")
end)
tracker.AddListener(function() Render(); if scroll:IsShown() then RefreshOptions() end end)
Render()

-- Separate UIParent children keep school bars visible when PW:S is absent.
local schoolTracker = PC.Modules.SchoolAbsorbs
if schoolTracker then
    local rows = {}
    local colors = { Fire={1,0.35,0.15}, Frost={0.35,0.8,1}, Nature={0.3,0.9,0.3},
        Shadow={0.65,0.35,0.9}, Arcane={0.8,0.5,1}, Holy={1,0.9,0.4} }
    local function CreateRow()
        local row = CreateFrame("Frame", nil, UIParent)
        row:SetWidth(274); row:SetHeight(20); row:SetFrameStrata("MEDIUM")
        row:EnableMouse(true); row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function()
            if not tracker.GetOption("locked") then moving=true; hud:Show(); hud:StartMoving() end
        end)
        row:SetScript("OnDragStop", function() StopMoving(); Render() end)
        row:SetScript("OnEnter", function()
            if not row.data or not GameTooltip then return end
            GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
            GameTooltip:SetText(row.data.name or row.data.schoolName)
            GameTooltip:AddLine(row.data.reason or "Capacity unknown",1,1,1,true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        row.icon=row:CreateTexture(nil,"ARTWORK")
        row.icon:SetWidth(16); row.icon:SetHeight(16); row.icon:SetPoint("LEFT",row,"LEFT",0,0)
        row.bar=CreateFrame("StatusBar",nil,row)
        row.bar:SetWidth(200); row.bar:SetHeight(16); row.bar:SetPoint("LEFT",row,"LEFT",18,0)
        row.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        row.bar:EnableMouse(false)
        row.bar:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background"})
        row.bar:SetBackdropColor(0,0,0,0.7)
        row.text=row.bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        row.text:SetPoint("CENTER",row.bar,"CENTER",0,0)
        row.time=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        row.time:SetPoint("LEFT",row.bar,"RIGHT",4,0)
        return row
    end
    RenderSchools = function()
        local data = tracker.GetOption("enabled") and tracker.GetOption("schoolAbsorbs") and schoolTracker.GetRows() or {}
        if preview and tracker.GetOption("schoolAbsorbs") then
            data={{name="Fire Protection (preview)",schoolName="Fire",remaining=1800,maximum=2600,
                timeLeft=120,icon="Interface\\Icons\\Spell_Fire_FireArmor",reason="Preview - base estimate"}}
        end
        local offset=(tracker.GetState().active or preview or moving) and 22 or 0
        for i, info in ipairs(data) do
            if not rows[i] then rows[i]=CreateRow() end
            local row=rows[i]
            row.data=info
            row:ClearAllPoints(); row:SetPoint("CENTER",hud,"CENTER",0,-offset-(i-1)*22)
            row.icon:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            local color=colors[info.schoolName] or {0.6,0.6,0.6}
            row.bar:SetMinMaxValues(0,info.maximum or 1)
            row.bar:SetValue(info.remaining or info.maximum or 1)
            if info.remaining then
                row.bar:SetStatusBarColor(color[1],color[2],color[3])
                row.text:SetText(info.schoolName .. " " .. math.floor(info.remaining) .. " / " .. math.floor(info.maximum))
            else
                row.bar:SetStatusBarColor(0.4,0.4,0.5)
                row.text:SetText(info.schoolName .. " - Absorb unknown")
            end
            row.time:SetText(info.timeLeft and (math.ceil(info.timeLeft) .. "s") or "?s")
            row:Show()
        end
        for i=table.getn(data)+1,table.getn(rows) do rows[i]:Hide(); rows[i].data=nil end
    end
    schoolTracker.AddListener(RenderSchools)
    RenderSchools()
end
