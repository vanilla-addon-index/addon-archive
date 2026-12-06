-- Move only empty outlines. Real group frames keep their anchors until drop.
local groups = {}
local mover = CreateFrame("Frame", "PTFrameDragOutlineMover", UIParent)
mover:SetMovable(true)
mover:SetWidth(1)
mover:SetHeight(1)
mover:SetFrameStrata("TOOLTIP")
mover:Hide()
local owner
local originLeft, originTop

function Puppeteer.StopFrameDrag()
    if not owner then return end
    local previousOwner = owner
    owner = nil -- Hiding outlines may re-enter through OnHide.
    mover:StopMovingOrSizing()
    local parentScale = UIParent:GetEffectiveScale()
    for group, record in pairs(groups) do
        local frame = group:GetContainer()
        local scale = frame:GetEffectiveScale() / parentScale
        -- Read the actual preview position, not a synthetic origin/parent height.
        -- Add its displacement to the original anchor offsets: this also retains
        -- nonzero UIParent origins and avoids changing coordinate conventions.
        local left, top = record.outline:GetLeft(), record.outline:GetTop()
        local dx = left and left - record.left or 0
        local dy = top and top - record.top or 0
        frame:ClearAllPoints()
        frame:SetPoint(record.anchor, record.relative, record.relativePoint,
            record.x + dx / scale, record.y + dy / scale)
        frame:SetUserPlaced(false)
        record.outline:Hide()
        groups[group] = nil
    end
    previousOwner:GetContainer().isMoving = false
    mover:Hide()
end

local function AddGroup(group)
    local frame = group:GetContainer()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    local record = group.dragOutlineRecord
    if not record then
        local outline = CreateFrame("Frame", nil, mover)
        outline:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
        outline:SetBackdropBorderColor(1, 0.8, 0.2, 1)
        outline:EnableMouse(false)
        record = {outline = outline}
        group.dragOutlineRecord = record
    end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    record.left, record.top = left * scale, top * scale
    record.anchor, record.relative, record.relativePoint, record.x, record.y = frame:GetPoint(1)
    local outline = record.outline
    outline:ClearAllPoints()
    outline:SetPoint("TOPLEFT", mover, "TOPLEFT", record.left - originLeft, record.top - originTop)
    outline:SetWidth(frame:GetWidth() * scale)
    outline:SetHeight(frame:GetHeight() * scale)
    outline:Show()
    groups[group] = record
end

function Puppeteer.StartFrameDrag(group)
    if owner or PuppeteerSettings.IsFrameLocked(group.name) then return end
    local frame = group:GetContainer()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    originLeft, originTop = left * scale, top * scale
    mover:ClearAllPoints()
    mover:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
        originLeft - UIParent:GetLeft(), originTop - UIParent:GetBottom())
    mover:SetWidth(frame:GetWidth() * scale)
    mover:SetHeight(frame:GetHeight() * scale)
    local single = (PTUtil.GetKeyModifier() == PTOptions.FrameDrag.AltMoveKey) == PTOptions.FrameDrag.MoveAll
    if single then
        AddGroup(group)
    else
        for _, candidate in pairs(Puppeteer.UnitFrameGroups) do
            if not PuppeteerSettings.IsFrameLocked(candidate.name) and candidate:GetContainer():IsVisible() then
                AddGroup(candidate)
            end
        end
    end
    if not next(groups) then return end
    owner = group
    group:GetContainer().isMoving = true
    mover:Show()
    mover:StartMoving()
    mover:SetUserPlaced(false)
end

function Puppeteer.FrameDragGroupHidden(group)
    if groups[group] then Puppeteer.StopFrameDrag() end
end
mover:SetScript("OnHide", Puppeteer.StopFrameDrag)
