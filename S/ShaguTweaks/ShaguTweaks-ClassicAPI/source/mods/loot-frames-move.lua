local _G = ShaguTweaks.GetGlobalEnv()
local API = ShaguTweaks.API
local events

local outlineBackdrop = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

-- Convert frame coordinates to UIParent units so the outline and its saved
-- anchor work even when the two use different scales.
local function Bounds(frame, uiScale)
  local left, bottom = frame:GetLeft(), frame:GetBottom()
  if not left or not bottom then return end
  local ratio = frame:GetEffectiveScale() / uiScale
  return left * ratio, bottom * ratio, frame:GetWidth() * ratio, frame:GetHeight() * ratio, ratio
end

ShaguTweaks.EnableLootFrameMover = function()
  if events then return end
  local frames, first, improved, layout, defaultPoints
  local mover, outlines, dragging
  local saved = ShaguTweaks_config.LootRollPositions or {}
  ShaguTweaks_config.LootRollPositions = saved

  local function ApplyPosition()
    local point = saved[layout]
    if not point then return end
    local scale = UIParent:GetEffectiveScale() / first:GetEffectiveScale()
    first:ClearAllPoints()
    first:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", point.x * scale, point.y * scale)
  end

  local function PositionOutlines()
    local uiScale = UIParent:GetEffectiveScale()
    local originX, originY = UIParent:GetLeft(), UIParent:GetBottom()
    if not originX or not originY then return end
    local left, bottom, right, top
    for index, frame in ipairs(frames) do
      local outline = outlines[index]
      local x, y, width, height, ratio = Bounds(frame, uiScale)
      if not x then return end
      outline.x, outline.y = x, y
      outline:SetWidth(width)
      outline:SetHeight(height)
      left, bottom = math.min(left or x, x), math.min(bottom or y, y)
      right, top = math.max(right or x + width, x + width), math.max(top or y + height, y + height)
      if outline.icon then
        local icon = frame.iconOutline
        local size = icon.size * ratio
        local offsetX, offsetY = icon.left * ratio, icon.bottom * ratio
        local iconX, iconY = x + offsetX, y + offsetY
        outline.icon:SetWidth(size)
        outline.icon:SetHeight(size)
        outline.icon:ClearAllPoints()
        outline.icon:SetPoint("BOTTOMLEFT", outline, "BOTTOMLEFT", offsetX, offsetY)
        left, bottom = math.min(left, iconX), math.min(bottom, iconY)
        right, top = math.max(right, iconX + size), math.max(top, iconY + size)
      end
    end
    local firstX, firstY = Bounds(first, uiScale)
    if not firstX then return end
    mover.firstX, mover.firstY = firstX - left, firstY - bottom
    mover:SetWidth(right - left)
    mover:SetHeight(top - bottom)
    mover:ClearAllPoints()
    mover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left - originX, bottom - originY)
    for _, outline in ipairs(outlines) do
      outline:ClearAllPoints()
      outline:SetPoint("BOTTOMLEFT", mover, "BOTTOMLEFT", outline.x - left, outline.y - bottom)
    end
    return true
  end

  local function FinishDrag()
    if not dragging then return end
    dragging = nil
    mover:StopMovingOrSizing()
    mover:SetUserPlaced(false)
    local x, y = mover:GetLeft(), mover:GetBottom()
    if x and y then
      saved[layout] = { x = x - UIParent:GetLeft() + mover.firstX, y = y - UIParent:GetBottom() + mover.firstY }
      ApplyPosition()
    end
  end

  local function ResetPosition()
    saved[layout] = nil
    first:ClearAllPoints()
    for _, point in ipairs(defaultPoints) do
      first:SetPoint(point[1], point[2], point[3], point[4], point[5])
    end
    PositionOutlines()
  end

  local function StartDrag()
    if not API.AreMoveModifiersDown() then return end
    dragging = true
    mover:StartMoving()
  end

  local function CreateOutline(parent)
    local outline = CreateFrame("Button", nil, parent)
    outline:SetBackdrop(outlineBackdrop)
    outline:SetBackdropColor(0, 0, 0, .22)
    outline:RegisterForDrag("LeftButton")
    outline:RegisterForClicks("RightButtonUp")
    outline:SetScript("OnDragStart", StartDrag)
    outline:SetScript("OnDragStop", FinishDrag)
    outline:SetScript("OnClick", ResetPosition)
    return outline
  end

  local function CreateOutlines()
    mover = CreateFrame("Frame", nil, UIParent)
    mover:SetFrameStrata("FULLSCREEN_DIALOG")
    mover:SetMovable(true)
    mover:SetClampedToScreen(true)
    mover:Hide()
    mover:SetScript("OnHide", FinishDrag)
    outlines = {}
    for i=1,4 do
      local outline = CreateOutline(mover)
      if frames[i].iconOutline then outline.icon = CreateOutline(outline) end
      local number = outline:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      number:SetPoint("CENTER", outline, "CENTER")
      number:SetText(i)
      outlines[i] = outline
    end
  end

  local function Initialize()
    improved = ShaguTweaks.roll and ShaguTweaks.roll.frames
    local selected = {}
    for i=1,4 do
      selected[i] = improved and improved[i] or _G["GroupLootFrame" .. i]
      if not selected[i] then return end
    end
    frames, first = selected, selected[1]
    layout = improved and "improved" or "default"
    defaultPoints = {}
    for i=1,first:GetNumPoints() do defaultPoints[i] = { first:GetPoint(i) } end
    ApplyPosition()
  end

  events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("MODIFIER_STATE_CHANGED")
  events:SetScript("OnEvent", function()
    if not frames then Initialize() end
    if not frames then return end
    if not API.AreMoveModifiersDown() then
      if mover then FinishDrag(); mover:Hide() end
      return
    end
    if not mover then CreateOutlines() end
    if mover:IsShown() or not PositionOutlines() then return end
    local border = ShaguTweaks.UIBorder
    local r, g, b = border and border.r or 1, border and border.g or 1, border and border.b or 1
    for _, outline in ipairs(outlines) do
      outline:SetBackdropBorderColor(r, g, b, 1)
      if outline.icon then outline.icon:SetBackdropBorderColor(r, g, b, 1) end
    end
    mover:Show()
  end)
end
