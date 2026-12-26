local PC = PriestCompanion
local M = PC.Modules.AutoMana
local windowLayout = PC.UI.FloatingWindowLayout
local scroll, child = PC.UI.AutoManaOptionsPanel, PC.UI.ToolsAutoManaContent
if not M or not scroll or not child then return end
local function ShowTip(owner, title, details)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 0.82, 0.20)
    GameTooltip:AddLine(details, 1, 1, 1, true)
    GameTooltip:Show()
end
local function HideTip() if GameTooltip then GameTooltip:Hide() end end
local function Tip(control, title, details)
    control:SetScript("OnEnter", function() ShowTip(this, title, details) end)
    control:SetScript("OnLeave", HideTip)
end
local function Label(text, y, font)
    local label = child:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -y)
    label:SetWidth(355)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end
local controls = {}
local preview = false
local previewButton, Refresh
local function Check(key, text, y, details, value)
    local check = CreateFrame("CheckButton", "PriestCompanionAutoMana" .. key .. tostring(value or ""), child, "UICheckButtonTemplate")
    check:SetWidth(24); check:SetHeight(24)
    check:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -y)
    local caption = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    caption:SetPoint("LEFT", check, "RIGHT", 4, 0)
    caption:SetText(text)
    check.optionCaption = caption
    local function Toggle()
        if value then M.SetOption(key, value)
        else M.SetOption(key, not M.GetOption(key)) end
    end
    check:SetScript("OnClick", Toggle)
    local hit = CreateFrame("Button", nil, child)
    hit:SetPoint("LEFT", check, "RIGHT", 4, 0)
    hit:SetWidth(310); hit:SetHeight(23)
    hit:SetScript("OnClick", Toggle)
    check.optionHitBox = hit
    Tip(check, text, details)
    Tip(hit, text, details)
    table.insert(controls, { check = check, key = key, value = value })
    return check
end
Label("Auto Mana", 12, "GameFontNormal")
Label("Hover an option for details. Click the floating item window for manual use.", 38)
local enable = Check("enabled", "Enable", 73,
    "Shows the movable consumable window and enables manual use. Automatic use is a separate option. Disable hides the window, stops inventory and mana monitoring, and cancels any pending spell continuation. Settings are saved per character.")
Check("automatic", "Use automatically when requesting a spell", 105,
    "Checks for a consumable when you press a spell. It does not consume merely because mana drops while you are idle. The floating window remains available for manual clicks. Select an automatic trigger below. An item attempt replaces that spell activation unless Nampower continuation is enabled.")
Label("Automatic trigger (choose one)", 146, "GameFontNormal")
local missing = Check("trigger", "Use when enough mana is missing", 168,
    "Calculates maximum mana minus current mana and compares it with each item's maximum estimated restoration. The first permitted, ready item that fits is chosen. For example, a 1,350-2,250 mana potion waits until at least 2,250 mana is missing. No manual threshold is needed. Tooltip values are preferred; unavailable values use marked base estimates. Gear and server effects may change the actual gain.", "missing")
local insufficient = Check("trigger", "Only if mana is insufficient for the spell", 200,
    "Checks the actual requested spell and rank with current usability or mana cost. A consumable can be used before mana reaches zero. This emergency mode ignores the full-restoration requirement: it tries the first permitted, ready mana item, even if some restoration will be wasted. Unknown spell costs are skipped.", "insufficient")
Check("combatOnly", "Only in combat (manual and automatic)", 244,
    "Restricts both automatic consumption and clicks on the floating window to combat. Turn off to allow out-of-combat use. This does not automatically consume anything on entering combat.")
local groupLabel = Label("Minimum group size: 1 (Solo)", 290)
local group = CreateFrame("Slider", "PriestCompanionAutoManaGroupSize", child, "OptionsSliderTemplate")
group:SetWidth(220); group:SetHeight(17)
group:SetPoint("TOPLEFT", child, "TOPLEFT", 25, -318)
group:SetMinMaxValues(1, 4)
group:SetValueStep(1)
local levels = {1, 5, 10, 20}
local syncingGroup = false
for _, suffix in ipairs({"Low", "High", "Text"}) do
    local label = getglobal("PriestCompanionAutoManaGroupSize" .. suffix)
    if label then label:SetText("") end
end
for i = 1, 4 do
    local label = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOP", group, "TOPLEFT", (i - 1) * 220 / 3, -20)
    label:SetText(tostring(levels[i]))
end
local groupHelp = "Choose 1, 5, 10 or 20 using the slider or mouse wheel. This is a minimum player count, including you: 1 allows solo play, 5 requires at least five players, and 10 or 20 requires that many raid members. Applies to manual and automatic use; it is not an instance-size filter."
Tip(group, "Minimum group size", groupHelp)
local groupHit = CreateFrame("Frame", nil, child)
groupHit:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -281)
groupHit:SetWidth(355); groupHit:SetHeight(27); groupHit:EnableMouse(true)
Tip(groupHit, "Minimum group size", groupHelp)
group:SetScript("OnValueChanged", function()
    if syncingGroup then return end
    local index = math.max(1, math.min(4, math.floor(this:GetValue() + 0.5)))
    if M.GetOption("minGroup") ~= levels[index] then M.SetOption("minGroup", levels[index]) end
end)
group:EnableMouseWheel(true)
group:SetScript("OnMouseWheel", function()
    if not M.GetOption("enabled") then return end
    local index = math.max(1, math.min(4, math.floor(group:GetValue() + 0.5) + (arg1 > 0 and 1 or -1)))
    M.SetOption("minGroup", levels[index])
end)
Check("groupOnly", "Show window only in a group", 370,
    "Show the floating Auto Mana window only in a party or raid meeting Minimum group size. " ..
    "The player counts toward that size. Solo play is hidden even when the minimum is 1. " ..
    "This controls window visibility; existing consumption rules still apply. Preview bypasses the visibility filter and never consumes items.")
Label("Consumables (priority order)", 416, "GameFontNormal")
Label("Use Up / Down to change priority. Checked, ready items that meet the trigger are tried from top to bottom.", 442)
local teaControl = Check("tea", "Tea", 480,
    "Permits Nordanaar Herbal Tea, then Tea with Sugar. The Tea group follows its position in the adjustable priority list; Nordanaar is tried before Tea with Sugar within that group. If absent, locked, cooling down or unsuitable for the automatic mana trigger, the next permitted item is considered. The client tooltip supplies the restoration estimate when readable.")
local rejuvenationControl = Check("rejuvenation", "Major Rejuvenation Potion", 512,
    "Permits this health-and-mana potion at its position in the adjustable priority list. In missing-mana mode its mana restoration determines eligibility; it does not require low health. Its potion cooldown can also prevent Major Mana Potion from being used. Only the mana gain is shown on the floating window.")
local potionControl = Check("potion", "Major Mana Potion", 544,
    "Permits Major Mana Potion at its position in the adjustable priority list. Selection follows the adjustable list; if this potion is unavailable, locked, cooling or unsuitable, the next permitted item is considered. In missing-mana mode, Tea's smaller restoration does not set the potion's threshold.")
local runeControl = Check("runes", "Demonic Rune / Dark Rune", 576,
    "Permits Demonic Rune, then Dark Rune, as one priority group sharing a cooldown. Demonic Rune is tried first to conserve the tradable Dark Rune. These items consume health to restore mana. Both manual and automatic use require current health above the maximum health cost from the item tooltip, or a conservative 1001-health fallback. Mana recovery and eligibility still follow the selected trigger. The group's position is adjustable; cooldowns are read from the game.")
local flaskControl = Check("flask", "Flask of Distilled Wisdom", 608,
    "Explicitly permits this expensive item at its position in the adjustable priority list. It is considered only below 2,000 current mana. Its emergency refill behavior is server-specific; the displayed gain estimates a refill to 2,000, not the maximum-mana buff. Verify this behavior on your server before enabling it.")
local priorityControls = {
    tea = { check = teaControl, name = "Tea" },
    rejuvenation = { check = rejuvenationControl, name = "Major Rejuvenation Potion" },
    potion = { check = potionControl, name = "Major Mana Potion" },
    runes = { check = runeControl, name = "Demonic / Dark Rune" },
    flask = { check = flaskControl, name = "Flask of Distilled Wisdom" }
}
for key, row in pairs(priorityControls) do
    local option = key
    row.check.optionHitBox:SetWidth(220)
    local function MoveButton(text, direction)
        local control = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
        control:SetWidth(42); control:SetHeight(23); control:SetText(text)
        control:SetScript("OnClick", function() M.MoveConsumable(option, direction) end)
        Tip(control, "Consumable priority", "Move this consumable group " ..
            (direction < 0 and "up" or "down") ..
            ". Both manual and automatic selection use this order. Disabled, absent, locked, cooling or unsuitable items are skipped. Permissions are unchanged; changes apply to the next selection.")
        return control
    end
    row.up, row.down = MoveButton("Up", -1), MoveButton("Down", 1)
end
local resetPriority = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
resetPriority:SetWidth(95); resetPriority:SetHeight(22)
resetPriority:SetPoint("TOPLEFT", child, "TOPLEFT", 262, -416)
resetPriority:SetText("Reset order")
resetPriority:SetScript("OnClick", function() M.ResetPriority() end)
Tip(resetPriority, "Reset consumable priority", "Restore Tea, Rejuvenation, Runes, Major Mana, Flask order without changing which consumables are permitted.")
local function RefreshPriority(enabled)
    local order = M.GetPriority()
    for index, key in ipairs(order) do
        local row = priorityControls[key]
        local y = 480 + (index - 1) * 32
        row.check:ClearAllPoints()
        row.check:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -y)
        row.check.optionCaption:SetText(index .. ". " .. row.name)
        row.up:ClearAllPoints(); row.down:ClearAllPoints()
        row.up:SetPoint("TOPLEFT", child, "TOPLEFT", 268, -y)
        row.down:SetPoint("TOPLEFT", child, "TOPLEFT", 314, -y)
        if enabled and index > 1 then row.up:Enable() else row.up:Disable() end
        if enabled and index < table.getn(order) then row.down:Enable() else row.down:Disable() end
    end
end
local continuation = Check("continueSpell", "Resume spell after mana returns (Nampower)", 658,
    "Experimental. After an automatic item attempt, watches for enough mana and submits the original spell request through Nampower's queue as soon as possible. Three seconds is a timeout, NOT a fixed delay. Execution still follows the queue and GCD. A new action, target change, stop cast, timeout or disable cancels the request. Requires QueueScript and a stable resolved target GUID. Without this option, press the spell again. Manual item clicks do not queue a spell.")
Label("Three seconds is the maximum wait for mana, not a delay before queuing.", 696)
Check("locked", "Lock consumable window position", 740,
    "Locks the floating item window in place while keeping it clickable. When unlocked, drag the window to move it. Dragging never uses a consumable. Its position is saved per character.")
Label("The window shows the next manual item and estimated mana gain. Manual clicks ignore the automatic trigger, but respect combat/group rules and item cooldowns.", 784)

Label("Window size", 848, "GameFontNormal")
local windowScaleSlider = CreateFrame("Slider", "PriestCompanionAutoManaScale", child, "OptionsSliderTemplate")
windowScaleSlider:SetWidth(194); windowScaleSlider:SetHeight(17)
windowScaleSlider:SetPoint("TOPLEFT", child, "TOPLEFT", 25, -880)
windowScaleSlider:SetMinMaxValues(0.4, 1.2); windowScaleSlider:SetValueStep(0.05)
local windowScaleLabel = Label("100%", 909)
local syncingWindowScale = false
local function SyncWindowScale()
    syncingWindowScale = true
    local scale = M.GetWindowScale()
    windowScaleSlider:SetValue(scale)
    windowScaleLabel:SetText(tostring(math.floor(scale * 100 + 0.5)) .. "%")
    syncingWindowScale = false
end
windowScaleSlider:SetScript("OnValueChanged", function(value)
    if syncingWindowScale or not M.GetOption("enabled") then return end
    M.SetWindowScale(tonumber(value) or windowScaleSlider:GetValue())
end)
Tip(windowScaleSlider, "Window size", "Resize only the Auto Mana window from 40% to 120% in 5% steps. Other floating windows keep their own sizes.")

previewButton = CreateFrame("Button", nil, child, "UIPanelButtonTemplate")
previewButton:SetWidth(150); previewButton:SetHeight(24)
previewButton:SetPoint("TOPLEFT", child, "TOPLEFT", 14, -945)
previewButton:SetText("Preview window")
previewButton:SetScript("OnClick", function()
    if not M.GetOption("enabled") then return end
    preview = not preview
    Refresh()
end)
Tip(previewButton, "Preview Auto Mana window", "Show a sample window at your saved position and size, even outside a group or combat. Preview clicks never consume an item. Closing these options or disabling the module ends preview.")

-- Match the framed compact HUDs used by Resurrection and Book of Prayer.
local button = CreateFrame("Button", "PriestCompanionAutoManaButton", UIParent)
PC.UI.AutoManaButton = button
button:SetWidth(windowLayout.compactWidth); button:SetHeight(windowLayout.compactHeight)
button:SetFrameStrata("MEDIUM")
button:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true,
    tileSize = 16, edgeSize = 13, insets = {left = 4, right = 4, top = 4, bottom = 4} })
button:SetBackdropColor(0.04, 0.04, 0.09, 0.95)
button:SetMovable(true); button:EnableMouse(true)
button:SetClampedToScreen(true); button:RegisterForDrag("LeftButton")
button:RegisterForClicks("LeftButtonUp")
button:Hide()
local visual = CreateFrame("Frame", nil, button)
visual:SetPoint("CENTER", button, "CENTER", 0, 0)
visual:SetWidth(windowLayout.compactWidth); visual:SetHeight(windowLayout.compactHeight)
visual:EnableMouse(false)
local title = visual:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("TOP", visual, "TOP", 0, -windowLayout.titleOffset)
title:SetText("Auto Mana")
local icon = visual:CreateTexture(nil, "ARTWORK")
icon:SetWidth(windowLayout.iconSize); icon:SetHeight(windowLayout.iconSize)
icon:SetPoint("TOP", visual, "TOP", 0, -windowLayout.iconOffset)
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
-- The native Cooldown widget is optional. Vanilla keeps the textual status.
local cooldown
if PC.Capabilities and PC.Capabilities.classicAPISupported then
    local ok, widget = pcall(CreateFrame, "Cooldown", nil, visual)
    if ok and widget and type(widget.SetCooldown) == "function" then
        cooldown = widget
        cooldown:SetAllPoints(icon)
        cooldown:EnableMouse(false)
        if type(cooldown.SetHideCountdownNumbers) == "function" then cooldown:SetHideCountdownNumbers(true) end
        cooldown:Hide()
    elseif ok and widget then widget:Hide() end
end
local cooldownKey
local function ClearCooldown()
    cooldownKey = nil
    if cooldown then
        if type(cooldown.Clear) == "function" then cooldown:Clear() end
        cooldown:Hide()
    end
end
local amount = visual:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
amount:SetPoint("TOP", icon, "BOTTOM", 0, -6)
amount:SetWidth(windowLayout.textWidth)
local status = visual:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
status:SetPoint("BOTTOM", visual, "BOTTOM", 0, windowLayout.footerOffset)
status:SetWidth(windowLayout.textWidth)
local moving, suppressClick, shownItem = false, false, nil
local function GainText(item)
    if item.gainLow == item.gainHigh then return tostring(item.gainLow) end
    return item.gainLow .. "-" .. item.gainHigh
end
local function HUDTip()
    if preview then
        ShowTip(button, "Auto Mana preview", "Visual preview only. Clicks do not use consumables. Drag to move when unlocked; use Window size to resize. Close Preview or leave these options to return to normal.")
        return
    end
    local details = "No eligible mana item. Check permitted items, cooldowns, current mana, rune health cost, combat and group size."
    if shownItem then
        details = "Left-click: use " .. shownItem.name .. ". Estimated gain: " ..
            GainText(shownItem) .. " mana, capped by missing mana. " ..
            (shownItem.live and "Based on the current item tooltip. " or "Based on a fallback/server-specific estimate. ") ..
            "Actual rolls, gear and server effects may differ. Manual clicks ignore the automatic trigger." ..
            (shownItem.healthHigh and (" Estimated life cost: up to " .. shownItem.healthHigh .. ".") or "") ..
            (shownItem.cooldownRemaining > 0 and (" Ready in about " .. math.ceil(shownItem.cooldownRemaining) .. " seconds.") or "")
    end
    details = details .. " Drag to move when unlocked."
    ShowTip(button, "Auto Mana", details)
end
button:SetScript("OnEnter", HUDTip)
button:SetScript("OnLeave", HideTip)
button:SetScript("OnClick", function()
    if suppressClick then suppressClick = false; return end
    if not preview then M.UseManual() end
end)
button:SetScript("OnMouseDown", function() suppressClick = false end)
button:SetScript("OnDragStart", function()
    suppressClick = true
    if not M.GetOption("locked") then moving = true; button:StartMoving() end
end)
local function StopMoving()
    if not moving then return end
    moving = false; button:StopMovingOrSizing()
    local x,y = button:GetCenter()
    local cx,cy = UIParent:GetCenter()
    if x and y and cx and cy then M.SetOption("x", x-cx); M.SetOption("y", y-cy) end
end
button:SetScript("OnDragStop", StopMoving)
button:SetScript("OnHide", function()
    StopMoving()
    if GameTooltip and GameTooltip:IsOwned(button) then HideTip() end
end)
local function RenderHUD()
    if not M.GetOption("enabled") then return end
    if not moving then
        local scale = M.GetWindowScale()
        button:SetWidth(windowLayout.compactWidth * scale)
        button:SetHeight(windowLayout.compactHeight * scale)
        visual:SetScale(scale)
    end
    local item, reason
    if preview then
        item = { icon = "Interface\\Icons\\INV_Potion_76", gainLow = 1200, gainHigh = 1200,
            ready = true, cooldownRemaining = 0 }
    else item, reason = M.GetConsumableDisplay() end
    shownItem = not preview and item or nil
    icon:SetTexture(item and item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    local ready = item and item.ready
    icon:SetAlpha(ready and 1 or 0.35)
    if cooldown and item and item.cooldownRemaining > 0 then
        local key = item.id .. ":" .. item.cooldownStart .. ":" .. item.cooldownDuration
        if cooldownKey ~= key then
            local ok = pcall(cooldown.SetCooldown, cooldown, item.cooldownStart, item.cooldownDuration, 1)
            if ok then cooldownKey = key else ClearCooldown() end
        end
        if cooldownKey then cooldown:Show() end
    else ClearCooldown() end
    amount:SetText(item and ("~" .. GainText(item) .. " mana") or "-- mana")
    amount:SetTextColor(item and 0.45 or 0.55, item and 0.75 or 0.55, item and 1 or 0.55)
    if preview then status:SetText("Preview - no use")
    elseif item and item.cooldownRemaining > 0 then status:SetText("Ready in " .. math.ceil(item.cooldownRemaining) .. "s")
    else status:SetText(ready and "Manual ready" or reason) end
    button:SetBackdropBorderColor(item and 0.4 or 0.55, item and 0.65 or 0.55, item and 1 or 0.67, 1)
end
local elapsed = 0
local function Tick()
    elapsed = elapsed + (arg1 or 0)
    if elapsed >= 0.25 then elapsed = 0; RenderHUD() end
end
local function Gate(control, allowed)
    if allowed then control:Enable() else control:Disable() end
    if control.optionHitBox then
        if allowed then control.optionHitBox:Enable() else control.optionHitBox:Disable() end
    end
    control:SetAlpha(allowed and 1 or 0.5)
    if control.optionCaption then control.optionCaption:SetAlpha(allowed and 1 or 0.5) end
end
local function RefreshOptions()
    previewButton:SetText(preview and "Close Preview" or "Preview window")
    SyncWindowScale()
    local enabled = M.GetOption("enabled")
    for _, control in ipairs(controls) do
        local selected = control.value and M.GetOption(control.key) == control.value
            or (not control.value and M.GetOption(control.key))
        control.check:SetChecked(selected and 1 or nil)
    end
    syncingGroup = true
    for i = 1, 4 do if levels[i] == M.GetOption("minGroup") then group:SetValue(i) end end
    syncingGroup = false
    groupLabel:SetText("Minimum group size: " .. M.GetOption("minGroup") .. (M.GetOption("minGroup") == 1 and " (Solo)" or ""))
    PC.UI.SetModuleOptionsEnabled(child, enable, enabled)
    RefreshPriority(enabled)
    local automatic = enabled and M.GetOption("automatic")
    Gate(missing, automatic); Gate(insufficient, automatic)
    Gate(continuation, automatic and M.CanContinue())
end
Refresh = function()
    local enabled = M.GetOption("enabled")
    if not enabled then preview = false end
    RefreshOptions()
    if M.GetOption("locked") and moving then StopMoving() end
    if not moving then
        button:ClearAllPoints()
        button:SetPoint("CENTER", UIParent, "CENTER", M.GetOption("x"), M.GetOption("y"))
    end
    if enabled and (preview or M.ShouldShowHUD()) then
        button:Show()
        button:SetScript("OnUpdate", Tick)
        RenderHUD()
    else
        button:SetScript("OnUpdate", nil)
        button:Hide()
        shownItem = nil
        ClearCooldown()
    end
end
scroll.Refresh = RefreshOptions
scroll:SetScript("OnShow", RefreshOptions)
scroll:SetScript("OnHide", function()
    if preview then preview = false; Refresh() end
end)
M.AddListener(Refresh)

Refresh()
