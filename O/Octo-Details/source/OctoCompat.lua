local compat = {}
DetailsOctoCompat = compat

compat.GetNumGroupMembers = GetNumGroupMembers or function()
    local raid = GetNumRaidMembers()
    if raid > 0 then return raid end
    local party = GetNumPartyMembers()
    return party > 0 and party + 1 or 0
end
compat.GetNumSubgroupMembers = GetNumSubgroupMembers or function()
    local raid = GetNumRaidMembers()
    if raid == 0 then return GetNumPartyMembers() end
    local subgroup
    local sizes = {}
    for index = 1, raid do
        local _, _, group = GetRaidRosterInfo(index)
        if group then
            sizes[group] = (sizes[group] or 0) + 1
            if UnitIsUnit("raid" .. index, "player") then subgroup = group end
        end
    end
    return subgroup and sizes[subgroup] - 1 or 0
end
compat.GetUnitName = GetUnitName or function(unit, showServerName)
    local name, realm = UnitName(unit)
    if name and showServerName and realm and realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end
compat.Ambiguate = Ambiguate or function(name) return name end
compat.UnitGroupRolesAssigned = UnitGroupRolesAssigned or function() return "NONE" end

compat.UnitAura = function(unit, index, filter, legacyFilter)
    return C_UnitAuras.UnitAura(unit, index, legacyFilter or filter)
end
compat.UnitBuff = function(unit, index, filter)
    return C_UnitAuras.UnitBuff(unit, index, filter)
end
compat.UnitDebuff = function(unit, index, filter)
    return C_UnitAuras.UnitDebuff(unit, index, filter)
end

local widgetMethods = {}

function compat.GetWidgetMethod(object, field, key)
    local widget = rawget(object, field)
    if not widget or type(widget[key]) ~= "function" then return nil end
    local methods = widgetMethods[field]
    if not methods then
        methods = {}
        widgetMethods[field] = methods
    end
    if not methods[key] then
        methods[key] = function(self, ...)
            local target = self[field]
            return target[key](target, ...)
        end
    end
    return methods[key]
end

local function CreateGlowAnimation(frame, fromAlpha, toAlpha)
    local group = frame:CreateAnimationGroup()
    local fade = group:CreateAnimation("Alpha")
    fade:SetDuration(0.2)
    fade:SetFromAlpha(fromAlpha)
    fade:SetToAlpha(toAlpha)
    group:SetScript("OnPlay", function()
        frame:SetAlpha(fromAlpha)
        if toAlpha > 0 then frame:Show() end
    end)
    group:SetScript("OnFinished", function()
        frame:SetAlpha(toAlpha)
        if toAlpha == 0 then frame:Hide() end
    end)
    return group
end

function compat.CreateActivationGlow(name, parent)
    local frame = CreateFrame("Frame", name, parent)
    local glow = frame:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints(frame)
    glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
    glow:SetBlendMode("ADD")
    frame.outerGlow = glow
    frame.ants = frame:CreateTexture(nil, "OVERLAY")
    frame.ants:SetAllPoints(frame)
    frame.animIn = CreateGlowAnimation(frame, 0, 1)
    frame.animOut = CreateGlowAnimation(frame, 1, 0)
    frame:Hide()
    return frame
end

function compat.CreateButtonFrame(name, parent)
    local frame = CreateFrame("Frame", name, parent)
    frame:EnableMouse(true)
    frame:SetBackdrop({
        bgFile = [[Interface\DialogFrame\UI-DialogBox-Background]],
        edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]],
        edgeSize = 16,
        insets = {left = 4, right = 4, top = 4, bottom = 4},
    })
    local portrait = frame:CreateTexture(nil, "ARTWORK")
    portrait:SetSize(32, 32)
    portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -6)
    frame.portrait = portrait
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", frame, "TOP", 0, -10)
    frame.TitleText = title
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -3)
    close:SetScript("OnClick", function() frame:Hide() end)
    frame.CloseButton = close
    return frame
end

function compat.ApplyButtonTexture(button, state, value, blendMode)
    local setter = button["Set" .. state .. "Texture"]
    if type(value) ~= "string" and type(value) ~= "number" then
        setter(button, value, blendMode)
        return value
    end

    local texture = button["Get" .. state .. "Texture"](button)
    if not texture then
        texture = button:CreateTexture(nil, state == "Highlight" and "HIGHLIGHT" or "ARTWORK")
        texture:SetAllPoints(button)
        setter(button, texture)
    end
    texture:SetTexture(value)
    if blendMode then texture:SetBlendMode(blendMode) end
    return texture
end

function compat.SetButtonTexture(button, state, path, ...)
    local texture = compat.ApplyButtonTexture(button, state, path)
    texture:SetTexCoord(...)
end

function compat.SetScaleAnimation(animation, fromX, fromY, toX, toY)
    local setFrom = animation.SetFromScale or animation.SetScaleFrom
    local setTo = animation.SetToScale or animation.SetScaleTo
    setFrom(animation, fromX, fromY)
    setTo(animation, toX, toY)
end

function compat.GetScrollBarParts(scrollFrame)
    local name = scrollFrame:GetName()
    local bar = scrollFrame.ScrollBar or (name and _G[name .. "ScrollBar"])
    if not bar then return end
    local barName = bar:GetName()
    local up = bar.ScrollUpButton or (barName and _G[barName .. "ScrollUpButton"])
    local down = bar.ScrollDownButton or (barName and _G[barName .. "ScrollDownButton"])
    return bar, up, down
end

function compat.OnFauxVerticalScroll(frame, offset, itemHeight, update)
    local bar = compat.GetScrollBarParts(frame)
    if bar then bar:SetValue(offset) end
    frame.offset = math.floor(offset / itemHeight + 0.5)
    update(frame)
end

function compat.CreateLabeledCheckButton(name, parent)
    local button = CreateFrame("CheckButton", name, parent)
    button:SetSize(24, 24)
    local path = [[Interface\Buttons\UI-CheckBox-]]
    compat.ApplyButtonTexture(button, "Normal", path .. "Up")
    compat.ApplyButtonTexture(button, "Pushed", path .. "Down")
    compat.ApplyButtonTexture(button, "Highlight", path .. "Highlight", "ADD")
    local check = button:CreateTexture(nil, "ARTWORK")
    check:SetAllPoints(button)
    check:SetTexture(path .. "Check")
    button:SetCheckedTexture(check)
    local label = button:CreateFontString(name .. "Text", "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", button, "RIGHT", 0, 0)
    button.Text = label
    return button
end

function compat.GetCenterOffset(frame, parent)
    local x, y = frame:GetCenter()
    local parentX, parentY = parent:GetCenter()
    if not x or not y or not parentX or not parentY then return end
    local scale = frame:GetEffectiveScale() / parent:GetEffectiveScale()
    return x * scale - parentX, y * scale - parentY
end

function compat.AnchorCenter(frame, parent, x, y)
    local scale = parent:GetEffectiveScale() / frame:GetEffectiveScale()
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", parent, "CENTER", x * scale, y * scale)
end

function compat.ClampPanelOffset(x, y, viewportWidth, viewportHeight, panelWidth, panelHeight, sidebarWidth)
    local minX = -viewportWidth / 2 + panelWidth / 2 + sidebarWidth
    local maxX = viewportWidth / 2 - panelWidth / 2
    if minX > maxX then
        minX, maxX = maxX, minX
    end
    local topY = viewportHeight / 2 - panelHeight / 2
    local bottomY = math.min(topY, -viewportHeight / 2 + panelHeight / 2)
    return math.max(minX, math.min(maxX, x)), math.max(bottomY, math.min(topY, y))
end

local descriptionTooltip

function compat.ShowDescription(owner, ...)
    if not descriptionTooltip then
        descriptionTooltip = CreateFrame("GameTooltip", "DetailsOctoDescriptionTooltip", UIParent, "GameTooltipTemplate")
        descriptionTooltip:EnableMouse(false)
        descriptionTooltip:EnableMouseWheel(false)
    end
    local tooltip = descriptionTooltip
    tooltip:SetOwner(owner, "ANCHOR_RIGHT")
    tooltip:ClearLines()
    for index = 1, select("#", ...) do
        local line = select(index, ...)
        tooltip:AddLine(line, 1, 1, 1, true)
    end
    tooltip:Show()
end

function compat.HideDescription(owner)
    if descriptionTooltip and descriptionTooltip:IsOwned(owner) then descriptionTooltip:Hide() end
end

function compat.RegisterOptionalEvent(frame, eventName)
    pcall(frame.RegisterEvent, frame, eventName)
end

function compat.GetCreatureID(guid)
    if type(guid) ~= "string" then return nil end
    if C_CreatureInfo and C_CreatureInfo.GetCreatureID and guid:sub(1, 2) == "0x" then
        return C_CreatureInfo.GetCreatureID(guid)
    end
    local npcID = select(6, strsplit("-", guid))
    return tonumber(npcID)
end

function compat.IsPlayerGUID(guid)
    if type(guid) ~= "string" then return false end
    if guid:sub(1, 2) == "0x" then
        if C_PlayerInfo and C_PlayerInfo.GUIDIsPlayer then
            return C_PlayerInfo.GUIDIsPlayer(guid)
        end
        return guid:match("^0x0+[%da-fA-F]+$") ~= nil
    end
    return guid:match("^Player%-") ~= nil
end

function compat.GetChatFontSize()
    local getWindowInfo = GetChatWindowInfo or FCF_GetChatWindowInfo
    local _, size
    if getWindowInfo then
        _, size = getWindowInfo(1)
    end
    if (type(size) ~= "number" or size < 1) and ChatFrame1 and ChatFrame1.GetFont then
        _, size = ChatFrame1:GetFont()
    end
    return type(size) == "number" and size >= 1 and size or 10
end
