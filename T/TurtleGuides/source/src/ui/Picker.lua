local TG = _G.TurtleGuides
local State = TG.UI.State
local Text = TG.UI.Text
local Theme = TG.UI.Theme

local ROW_HEIGHT = 16
local WINDOW_W = 280
local WINDOW_H = 360
local FOOTER_H = 16
local SCROLLBAR_W = 8
local STEPS_PER_PAGE = 10
local MAX_STEP_ENTRIES = 6
local BAR = "Interface\\AddOns\\TurtleGuides\\Media\\BarTexture"
local DOT = "Interface\\Buttons\\WHITE8X8"
local TITLE_COLOR = Theme.text.title
local MUTED = Theme.text.muted
local ACTIVE_COLOR = Theme.accent
local GITHUB_URL = "https://github.com/NickW16/TurtleGuides"
local KOFI_URL = "https://ko-fi.com/vittv"

local savedEscape
local escapeBound = false

local function captureEscape(button)
  if escapeBound or not SetBinding or not GetBindingAction then
    return
  end
  local name = button and button.GetName and button:GetName()
  if not name then
    return
  end
  savedEscape = GetBindingAction("ESCAPE")
  if SetBinding("ESCAPE", "CLICK " .. name .. ":LeftButton") ~= false then
    escapeBound = true
  else
    savedEscape = nil
  end
end

local function restoreEscape()
  if not escapeBound then
    return
  end
  if SetBinding then
    SetBinding("ESCAPE", savedEscape or "")
  end
  escapeBound = false
  savedEscape = nil
end

local results = {}
local selected = 1
local collapsed = {}
local stepsPage = 1

local function panel(frame)
  frame:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = true,
    tileSize = 4,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
  })
  frame:SetBackdropColor(unpack(Theme.panel.bg))
  frame:SetBackdropBorderColor(unpack(Theme.panel.windowBorder))
end

local function showLinkPopup(url)
  local popup = State.linkPopup
  if not popup then
    popup = CreateFrame("Frame", "TurtleGuidesLinkPopup", UIParent)
    State.linkPopup = popup
    popup:SetWidth(320)
    popup:SetHeight(72)
    popup:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    popup:SetFrameStrata("DIALOG")
    panel(popup)
    popup:EnableMouse(true)
    popup:Hide()

    local label = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", popup, "TOPLEFT", 8, -8)
    label:SetText("Copy link")
    label:SetTextColor(TITLE_COLOR[1], TITLE_COLOR[2], TITLE_COLOR[3])
    Text.register(label, 10)

    local close = CreateFrame("Button", nil, popup)
    close:SetWidth(16)
    close:SetHeight(16)
    close:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -4, -3)
    close:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      tile = true,
      tileSize = 4,
      edgeSize = 1,
      insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    Theme:Bind(close, "SetBackdropColor", Theme.control.closeBg)
    Theme:Bind(close, "SetBackdropBorderColor", Theme.panel.buttonBorder)
    local closeIcon = close:CreateTexture(nil, "ARTWORK")
    closeIcon:SetWidth(10)
    closeIcon:SetHeight(10)
    closeIcon:SetPoint("CENTER", close, "CENTER", 0, 0)
    closeIcon:SetTexture("Interface\\AddOns\\TurtleGuides\\Media\\Close")
    Theme:Bind(closeIcon, "SetVertexColor", Theme.accent)
    close:SetScript("OnEnter", function()
      closeIcon:SetVertexColor(unpack(Theme.accent))
    end)
    close:SetScript("OnLeave", function()
      closeIcon:SetVertexColor(unpack(Theme.accent))
    end)
    close:SetScript("OnClick", function()
      popup:Hide()
    end)

    local box = CreateFrame("EditBox", "TurtleGuidesLinkBox", popup)
    box:SetPoint("TOPLEFT", popup, "TOPLEFT", 8, -28)
    box:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -8, 8)
    box:SetAutoFocus(false)
    box:SetTextInsets(6, 6, 0, 0)
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    box:SetBackdropColor(unpack(Theme.panel.inputBg))
    if box.SetTextColor then
      box:SetTextColor(unpack(Theme.text.input))
    end
    if box.SetFont then
      Text.register(box, 11)
    end
    box:SetScript("OnEscapePressed", function()
      popup:Hide()
    end)
    box:SetScript("OnEditFocusGained", function()
      this:HighlightText()
    end)
    popup.box = box
  end
  popup.box:SetText(url or "")
  popup:Show()
  if popup.box.SetFocus then
    popup.box:SetFocus()
  end
  popup.box:HighlightText()
end

local function applyMenuLayout(picker)
  local width = WINDOW_W - 16
  picker.fieldBox:ClearAllPoints()
  picker.fieldBox:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -32)
  picker.fieldBox:SetWidth(width)
  picker.search:SetWidth(width - 28)
  picker.scroll:ClearAllPoints()
  picker.scroll:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -60)
  picker.scroll:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -8, FOOTER_H)
  local contentW = width - SCROLLBAR_W
  picker.content:SetWidth(contentW)
  for _, row in ipairs(picker.rows or {}) do
    row:SetWidth(contentW)
  end
  local settings = State.settings
  if settings then
    settings:ClearAllPoints()
    settings:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -32)
    settings:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -8, 8 + FOOTER_H)
  end
end

local function applyStepsLayout(picker)
  picker.stepScroll:ClearAllPoints()
  picker.stepScroll:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -40)
  picker.stepScroll:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -8, FOOTER_H)
  local contentW = WINDOW_W - 16 - SCROLLBAR_W
  picker.stepContent:SetWidth(contentW)
  for _, row in ipairs(picker.stepRows or {}) do
    row:SetWidth(contentW)
  end
end

local function getStepRow(picker, index, width)
  while table.getn(picker.stepRows) < index do
    local row = TG.UI.Windows.createRow(picker.stepContent)
    row:SetWidth(width)
    table.insert(picker.stepRows, row)
  end
  return picker.stepRows[index]
end

local function ensureStepRows(picker)
  local needed = STEPS_PER_PAGE * (1 + MAX_STEP_ENTRIES)
  while table.getn(picker.stepRows) < needed do
    local row = TG.UI.Windows.createRow(picker.stepContent)
    row:SetWidth(WINDOW_W - 16 - SCROLLBAR_W)
    row:Hide()
    table.insert(picker.stepRows, row)
  end
end

local function placeStepRow(row, content, width, y, height)
  row:SetWidth(width)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
  row:SetHeight(height)
  row:Show()
  return y - height - 1
end

function TG:RefreshStepPreview()
  local picker = State.picker
  if not picker or not picker.stepScroll:IsShown() then
    return
  end
  local Windows = TG.UI.Windows
  if not Windows or not Windows.renderRow or not Windows.createRow then
    return
  end
  local guide = self.currentGuide
  local steps = guide and guide.steps or {}
  local total = table.getn(steps)
  local pages = math.max(1, math.ceil(total / STEPS_PER_PAGE))
  stepsPage = math.max(1, math.min(pages, stepsPage))
  local from = (stepsPage - 1) * STEPS_PER_PAGE + 1
  local to = math.min(total, from + STEPS_PER_PAGE - 1)
  picker.pageLabel:SetText(stepsPage .. "/" .. pages)
  local gap = 8
  local labelW = picker.pageLabel:GetStringWidth() or 20
  local prevW = picker.pagePrev:GetWidth()
  local nextW = picker.pageNext:GetWidth()
  picker.pageNav:SetWidth(prevW + gap + labelW + gap + nextW)
  picker.pagePrev:ClearAllPoints()
  picker.pagePrev:SetPoint("LEFT", picker.pageNav, "LEFT", 0, 0)
  picker.pageLabel:ClearAllPoints()
  picker.pageLabel:SetPoint("LEFT", picker.pageNav, "LEFT", prevW + gap, 0)
  picker.pageNext:ClearAllPoints()
  picker.pageNext:SetPoint("LEFT", picker.pageNav, "LEFT", prevW + gap + labelW + gap, 0)
  local prevColor = stepsPage > 1 and Theme.accent or Theme.control.iconMuted
  local nextColor = stepsPage < pages and Theme.accent or Theme.control.iconMuted
  if picker.pagePrev.icon then
    picker.pagePrev.icon:SetVertexColor(unpack(prevColor))
  end
  if picker.pageNext.icon then
    picker.pageNext.icon:SetVertexColor(unpack(nextColor))
  end

  local width = picker.stepContent:GetWidth() or (WINDOW_W - 16 - SCROLLBAR_W)
  local used, y = 0, -2

  if total == 0 then
    local row = getStepRow(picker, 1, width)
    used = 1
    local height =
      Windows.renderRow(row, "No guide selected", nil, nil, true, width, nil, nil, nil, nil, nil, false, nil, false)
    y = placeStepRow(row, picker.stepContent, width, y, height)
  else
    for i = from, to do
      local step = steps[i]
      local header = getStepRow(picker, used + 1, width)
      used = used + 1
      local height =
        Windows.renderRow(header, "Step " .. i, nil, nil, true, width, nil, nil, nil, nil, nil, false, nil, false)
      if i == self.currentStepIndex then
        header.text:SetTextColor(ACTIVE_COLOR[1], ACTIVE_COLOR[2], ACTIVE_COLOR[3])
      end
      y = placeStepRow(header, picker.stepContent, width, y, height)

      local entries = Text.entries(step)
      local count = math.min(table.getn(entries), MAX_STEP_ENTRIES)
      if count == 0 then
        count = 1
        entries = { { text = "", state = "note" } }
      end
      for j = 1, count do
        local row = getStepRow(picker, used + 1, width)
        used = used + 1
        local entry = entries[j]
        local rowHeight = Windows.renderRow(
          row,
          entry.text,
          entry.state,
          entry.el,
          false,
          width,
          entry.icon,
          entry.iconColor,
          entry.bulletIcon,
          entry.child,
          entry.contentIcon,
          false,
          nil,
          false,
          entry.contentIcons
        )
        y = placeStepRow(row, picker.stepContent, width, y, rowHeight)
      end
      y = y - 3
    end
  end

  for i = used + 1, table.getn(picker.stepRows) do
    picker.stepRows[i]:Hide()
  end
  picker.stepContent:SetHeight(math.max(20, math.abs(y) + 4))
  picker.stepScrollbar:update()
end

local function moveSelection(delta)
  local count = table.getn(results)
  if count == 0 then
    selected = 1
    return
  end
  local index = selected
  for _ = 1, count do
    index = index + delta
    if index < 1 then
      index = count
    elseif index > count then
      index = 1
    end
    if results[index].kind == "guide" then
      selected = index
      return
    end
  end
end

local function routeLabel(category, group, guideCategory)
  local source = guideCategory or category or ""
  if source == "Speedrun" then
    return "Fast Route"
  end
  if string.find(source, "Survival", 1, true) then
    return "Safe Route"
  end
  return group or ""
end

local function handleKey(key)
  if key == "UP" then
    moveSelection(-1)
    TG:RefreshGuidePicker()
  elseif key == "DOWN" then
    moveSelection(1)
    TG:RefreshGuidePicker()
  elseif key == "ENTER" then
    TG:LoadPickedGuide(selected)
  elseif key == "ESCAPE" and State.picker then
    TG:HideMenu()
  end
end

function TG:ShowMenu(view)
  if not State.picker then
    self:CreateGuidePicker()
  end
  local picker = State.picker
  local isGuides = view == "guides"
  local isSteps = view == "steps"
  local isSettings = not isGuides and not isSteps
  if isSettings and not State.settings then
    self:CreateSettings()
  end
  for _, el in ipairs(picker.guideElements or {}) do
    if isGuides then
      el:Show()
    else
      el:Hide()
    end
  end
  if State.settings then
    if isSettings then
      State.settings:Show()
    else
      State.settings:Hide()
    end
  end
  for _, el in ipairs(picker.stepElements or {}) do
    if isSteps then
      el:Show()
    else
      el:Hide()
    end
  end
  for _, el in ipairs(picker.footerElements or {}) do
    if isSteps then
      el:Hide()
    else
      el:Show()
    end
  end
  if isSteps then
    stepsPage = 1
  end
  if picker.stepGuideLabel then
    local guide = self.currentGuide
    if guide then
      local label = routeLabel(guide.category, guide.group, guide.category)
      picker.stepGuideLabel:SetText(label .. " - " .. (guide.name or ""))
    else
      picker.stepGuideLabel:SetText("No guide selected")
    end
  end
  picker._view = isSteps and "steps" or (isGuides and "guides" or "settings")
  if picker.title then
    picker.title:SetText("TurtleGuides")
  end
  for _, tab in ipairs(picker.viewTabs or {}) do
    local active = tab.view == picker._view
    local color = active and ACTIVE_COLOR or MUTED
    tab.text:SetTextColor(color[1], color[2], color[3])
  end
  if isSteps then
    applyStepsLayout(picker)
  else
    applyMenuLayout(picker)
  end
  picker:Show()
  captureEscape(picker.close)
  if isSteps then
    self:RefreshStepPreview()
  elseif isGuides then
    self:RefreshGuidePicker()
  elseif self.RefreshSettings then
    self:RefreshSettings()
  end
end

function TG:HideMenu()
  restoreEscape()
  if State.picker then
    State.picker:Hide()
  end
end

function TG:ShowGuidePicker()
  self:ShowMenu("guides")
end

function TG:ShowSettings()
  self:ShowMenu("settings")
end

function TG:ToggleMenuView()
  local picker = State.picker
  local view = picker and picker._view == "settings" and "guides" or "settings"
  self:ShowMenu(view)
end

local function makePickerRow(picker, i)
  local row = CreateFrame("Button", nil, picker.content)
  row:SetWidth(WINDOW_W - 16 - SCROLLBAR_W)
  row:SetHeight(ROW_HEIGHT)
  row:SetPoint("TOPLEFT", picker.content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
  local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  text:SetPoint("LEFT", row, "LEFT", 4, 0)
  Text.register(text, 10)
  row.text = text
  local background = row:CreateTexture(nil, "BACKGROUND")
  background:SetTexture("Interface\\Buttons\\WHITE8X8")
  background:SetAllPoints(row)
  row.background = background
  local chevron = row:CreateTexture(nil, "OVERLAY")
  chevron:SetWidth(12)
  chevron:SetHeight(12)
  chevron:SetPoint("LEFT", row, "LEFT", 2, 0)
  Theme:Bind(chevron, "SetVertexColor", Theme.control.chevron)
  row.chevron = chevron
  row:SetScript("OnClick", function()
    if row.index then
      TG:LoadPickedGuide(row.index)
    elseif row.category then
      collapsed[row.category] = not collapsed[row.category]
      TG:RefreshGuidePicker()
    end
  end)
  row:Hide()
  table.insert(picker.rows, row)
end

local function ensureRows(picker, count)
  while table.getn(picker.rows) < count do
    makePickerRow(picker, table.getn(picker.rows) + 1)
  end
end

function TG:CreateGuidePicker()
  local picker = CreateFrame("Frame", "TurtleGuidesPickerFrame", UIParent)
  State.picker = picker
  picker:SetFrameStrata("HIGH")
  if picker.SetToplevel then
    picker:SetToplevel(true)
  end
  picker:SetWidth(WINDOW_W)
  picker:SetHeight(WINDOW_H)
  picker:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  picker:SetMovable(true)
  picker:EnableMouse(true)
  picker:RegisterForDrag("LeftButton")
  picker:SetScript("OnDragStart", function()
    if not TG.db.locked then
      this:StartMoving()
    end
  end)
  picker:SetScript("OnDragStop", function()
    this:StopMovingOrSizing()
  end)
  panel(picker)
  picker:Hide()

  local topbar = picker:CreateTexture(nil, "BORDER")
  topbar:SetTexture(BAR)
  topbar:SetPoint("TOPLEFT", picker, "TOPLEFT", 1, -1)
  topbar:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -1, -1)
  topbar:SetHeight(20)
  topbar:SetVertexColor(unpack(Theme.panel.topbar))
  picker.topbar = topbar

  local topbarLine = picker:CreateTexture(nil, "ARTWORK")
  topbarLine:SetTexture(DOT)
  topbarLine:SetPoint("TOPLEFT", picker, "TOPLEFT", 1, -21)
  topbarLine:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -1, -21)
  topbarLine:SetHeight(1)
  topbarLine:SetVertexColor(unpack(Theme.panel.topbarLine))
  picker.topbarLine = topbarLine

  local title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  title:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -5)
  title:SetText("TurtleGuides")
  title:SetTextColor(TITLE_COLOR[1], TITLE_COLOR[2], TITLE_COLOR[3])
  Text.register(title, 12)
  picker.title = title

  local close = CreateFrame("Button", "TurtleGuidesMenuCloseButton", picker)
  picker.close = close
  close:SetWidth(16)
  close:SetHeight(16)
  close:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -4, -3)
  close:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = true,
    tileSize = 4,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
  })
  Theme:Bind(close, "SetBackdropColor", Theme.control.closeBg)
  Theme:Bind(close, "SetBackdropBorderColor", Theme.panel.buttonBorder)
  local closeIcon = close:CreateTexture(nil, "ARTWORK")
  closeIcon:SetWidth(10)
  closeIcon:SetHeight(10)
  closeIcon:SetPoint("CENTER", close, "CENTER", 0, 0)
  closeIcon:SetTexture("Interface\\AddOns\\TurtleGuides\\Media\\Close")
  Theme:Bind(closeIcon, "SetVertexColor", Theme.accent)
  close.icon = closeIcon
  close:SetScript("OnEnter", function()
    closeIcon:SetVertexColor(unpack(Theme.accent))
  end)
  close:SetScript("OnLeave", function()
    closeIcon:SetVertexColor(unpack(Theme.accent))
  end)
  close:SetScript("OnClick", function()
    TG:HideMenu()
  end)

  local function viewTab(label, view, anchor, x)
    local button = CreateFrame("Button", nil, picker)
    button:SetHeight(14)
    button:SetPoint("RIGHT", anchor, "LEFT", x, 0)
    local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    text:SetText(label)
    text:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    Text.register(text, 10)
    button.text = text
    button:SetWidth((text:GetStringWidth() or 40) + 4)
    button:SetScript("OnClick", function()
      TG:ShowMenu(view)
    end)
    button.view = view
    return button
  end

  picker.settingsTab = viewTab("Settings", "settings", close, -8)
  picker.stepsTab = viewTab("Steps", "steps", picker.settingsTab, -8)
  picker.guidesTab = viewTab("Guides", "guides", picker.stepsTab, -8)
  picker.viewTabs = { picker.guidesTab, picker.stepsTab, picker.settingsTab }

  local footerBg = picker:CreateTexture(nil, "BORDER")
  footerBg:SetTexture(BAR)
  footerBg:SetPoint("BOTTOMLEFT", picker, "BOTTOMLEFT", 1, 1)
  footerBg:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -1, 1)
  footerBg:SetHeight(FOOTER_H)
  footerBg:SetVertexColor(unpack(Theme.panel.footer))
  picker.footerBg = footerBg

  local footerLine = picker:CreateTexture(nil, "ARTWORK")
  footerLine:SetTexture(DOT)
  footerLine:SetPoint("BOTTOMLEFT", picker, "BOTTOMLEFT", 1, FOOTER_H)
  footerLine:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -1, FOOTER_H)
  footerLine:SetHeight(1)
  footerLine:SetVertexColor(unpack(Theme.panel.footerLine))
  picker.footerLine = footerLine

  local function footerLink(name, label, texturePath, x, onClick)
    local button = CreateFrame("Button", nil, picker)
    button:SetHeight(14)
    button:SetPoint("BOTTOMLEFT", picker, "BOTTOMLEFT", x, 1)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetWidth(12)
    icon:SetHeight(12)
    icon:SetPoint("LEFT", button, "LEFT", 0, 0)
    icon:SetTexture(texturePath)
    Theme:Bind(icon, "SetVertexColor", Theme.control.iconMuted)

    local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    text:SetText(label)
    Theme:Bind(text, "SetTextColor", MUTED)
    Text.register(text, 10)

    button:SetWidth(16 + math.max(28, (text:GetStringWidth() or 28) + 2))
    button.icon = icon
    button.label = text
    button.name = name
    button:SetScript("OnEnter", function()
      icon:SetVertexColor(unpack(Theme.text.white))
      text:SetTextColor(unpack(Theme.text.white))
    end)
    button:SetScript("OnLeave", function()
      icon:SetVertexColor(unpack(Theme.control.iconMuted))
      text:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    end)
    button:SetScript("OnClick", onClick)
    return button
  end

  picker.githubButton = footerLink("GitHub", "Source", "Interface\\AddOns\\TurtleGuides\\Media\\GitHub", 8, function()
    showLinkPopup(GITHUB_URL)
  end)
  picker.kofiButton = footerLink("Ko-fi", "Ko-fi", "Interface\\AddOns\\TurtleGuides\\Media\\Kofi", 72, function()
    showLinkPopup(KOFI_URL)
  end)

  local version = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  version:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -8, 3)
  version:SetText("v0.1.0")
  version:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
  Text.register(version, 10)
  picker.version = version
  picker.footerElements = { picker.githubButton, picker.kofiButton, version }

  local fieldBox = CreateFrame("Frame", nil, picker)
  fieldBox:SetWidth(WINDOW_W - 16)
  fieldBox:SetHeight(22)
  fieldBox:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -32)
  fieldBox:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
  fieldBox:SetBackdropColor(unpack(Theme.panel.inputBg))
  picker.fieldBox = fieldBox

  local search = CreateFrame("EditBox", "TurtleGuidesPickerSearch", picker)
  search:SetWidth(WINDOW_W - 44)
  search:SetHeight(18)
  search:SetPoint("TOPLEFT", fieldBox, "TOPLEFT", 16, -2)
  search:SetAutoFocus(false)
  search:SetText("")
  if search.SetTextColor then
    search:SetTextColor(unpack(Theme.text.input))
  end
  if search.SetFont then
    Text.register(search, 12)
  end
  search:SetScript("OnTextChanged", function()
    selected = 1
    if TG.RefreshGuidePicker then
      TG:RefreshGuidePicker()
    end
  end)
  search:SetScript("OnKeyDown", function()
    handleKey(arg1)
  end)
  search:SetScript("OnEscapePressed", function()
    TG:HideMenu()
  end)
  search:SetScript("OnEnterPressed", function()
    TG:LoadPickedGuide(selected)
  end)
  picker.search = search

  local placeholder = fieldBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  placeholder:SetPoint("LEFT", fieldBox, "LEFT", 16, 0)
  placeholder:SetText("Search Guides")
  Text.register(placeholder, 12)
  placeholder:SetTextColor(unpack(Theme.text.placeholder))
  placeholder:SetAlpha(1)
  picker.placeholder = placeholder

  local scroll = CreateFrame("ScrollFrame", "TurtleGuidesPickerScroll", picker)
  scroll:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -60)
  scroll:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -8, FOOTER_H)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetWidth(WINDOW_W - 16 - SCROLLBAR_W)
  content:SetHeight(1)
  scroll:SetScrollChild(content)
  picker.scroll = scroll
  picker.content = content
  picker.guideElements = { fieldBox, search, placeholder, scroll }
  picker.scrollbar = TG.UI.Scrollbar.create(scroll, content)

  local stepScroll = CreateFrame("ScrollFrame", "TurtleGuidesPickerStepScroll", picker)
  stepScroll:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -40)
  stepScroll:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -8, FOOTER_H)
  stepScroll:EnableMouse(true)
  local stepContent = CreateFrame("Frame", nil, stepScroll)
  stepContent:SetWidth(WINDOW_W - 16 - SCROLLBAR_W)
  stepContent:SetHeight(1)
  stepScroll:SetScrollChild(stepContent)
  picker.stepScroll = stepScroll
  picker.stepContent = stepContent
  picker.stepScrollbar = TG.UI.Scrollbar.create(stepScroll, stepContent)
  picker.stepRows = {}
  ensureStepRows(picker)

  local stepGuideLabel = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  stepGuideLabel:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -24)
  Text.register(stepGuideLabel, 11)
  Theme:Bind(stepGuideLabel, "SetTextColor", Theme.text.link)
  picker.stepGuideLabel = stepGuideLabel

  local pageNav = CreateFrame("Frame", nil, picker)
  pageNav:SetHeight(10)
  pageNav:SetPoint("BOTTOM", picker, "BOTTOM", 0, 3)
  picker.pageNav = pageNav

  local function footerArrow(texture, label, delta)
    return TG.UI.Windows.iconButton(pageNav, texture, label, function()
      stepsPage = math.max(1, stepsPage + delta)
      TG:RefreshStepPreview()
    end, 10, true)
  end

  local pagePrev = footerArrow("Interface\\AddOns\\TurtleGuides\\Media\\NavChevronLeft", "Previous page", -1)
  local pageLabel = pageNav:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  Theme:Bind(pageLabel, "SetTextColor", MUTED)
  Text.register(pageLabel, 10)
  local pageNext = footerArrow("Interface\\AddOns\\TurtleGuides\\Media\\NavChevronRight", "Next page", 1)
  picker.pagePrev = pagePrev
  picker.pageLabel = pageLabel
  picker.pageNext = pageNext

  picker.stepElements = { stepGuideLabel, stepScroll, pageNav, pagePrev, pageLabel, pageNext }
  stepGuideLabel:Hide()
  stepScroll:Hide()
  pagePrev:Hide()
  pageLabel:Hide()
  pageNext:Hide()

  picker.rows = {}
  for i = 1, 16 do
    makePickerRow(picker, i)
  end
end

function TG:LoadPickedGuide(index)
  local item = results[index]
  if not item or item.kind ~= "guide" then
    return
  end
  local loaded
  if self.SetGuide then
    loaded = self:SetGuide(item.guide.key, 1, false)
  end
  if loaded ~= false and self.FindMyPlace then
    self:FindMyPlace(true)
  end
  if State.settings then
    State.settings:Hide()
  end
  self:HideMenu()
end

function TG:RefreshGuidePicker()
  local picker = State.picker
  if not picker then
    return
  end
  local query = string.lower(picker.search:GetText() or "")
  picker.placeholder:SetText(query == "" and "Search Guides" or "")
  picker.placeholder:SetTextColor(unpack(Theme.text.placeholder))

  local recommended = {}
  if self.SuggestGuides then
    for _, suggestion in ipairs(self:SuggestGuides() or {}) do
      if suggestion.guide then
        recommended[suggestion.guide.key] = true
      end
    end
  end
  results = {}
  for _, category in ipairs(self:GetGuidesForPicker() or {}) do
    local matches = {}
    for _, guide in ipairs(category.guides or {}) do
      local label = string.lower((guide.group or "") .. " " .. (guide.name or "") .. " " .. (category.name or ""))
      if query == "" or string.find(label, query, 1, true) then
        table.insert(matches, guide)
      end
    end
    if table.getn(matches) > 0 then
      local hidden = (query == "") and collapsed[category.name] and true or false
      table.insert(results, {
        kind = "header",
        label = category.name .. " (" .. table.getn(matches) .. ")",
        category = category.name,
        hidden = hidden,
      })
      if not hidden then
        for _, guide in ipairs(matches) do
          table.insert(results, {
            kind = "guide",
            guide = guide,
            category = category.name,
            rec = recommended[guide.key] and true or false,
          })
        end
      end
    end
  end
  local firstGuide = 0
  for i, item in ipairs(results) do
    if item.kind == "guide" then
      firstGuide = i
      break
    end
  end
  if firstGuide == 0 then
    selected = 1
  elseif selected < firstGuide or selected > table.getn(results) or results[selected].kind ~= "guide" then
    selected = firstGuide
  end

  ensureRows(picker, table.getn(results))
  for i, row in ipairs(picker.rows) do
    local item = results[i]
    if item then
      if item.kind == "header" then
        row.text:SetText(item.label)
        row.text:SetTextColor(ACTIVE_COLOR[1], ACTIVE_COLOR[2], ACTIVE_COLOR[3])
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row, "LEFT", 16, 0)
        row.chevron:SetVertexColor(unpack(Theme.control.chevron))
        row.chevron:SetTexture(
          item.hidden and "Interface\\AddOns\\TurtleGuides\\Media\\ChevronDown_Flat"
            or "Interface\\AddOns\\TurtleGuides\\Media\\ChevronUp_Flat"
        )
        row.chevron:Show()
        row.background:SetVertexColor(unpack(Theme.picker.categoryBg))
        row.index = nil
        row.category = item.category
      else
        local label = routeLabel(item.category, item.guide.group, item.guide.category)
          .. " - "
          .. (item.guide.name or "")
        row.text:SetText(label)
        if i == selected then
          row.text:SetTextColor(unpack(Theme.picker.categoryText))
        elseif item.rec then
          row.text:SetTextColor(unpack(Theme.text.link))
        else
          row.text:SetTextColor(unpack(Theme.picker.rowText))
        end
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row, "LEFT", 16, 0)
        row.chevron:Hide()
        if i == selected then
          row.background:SetVertexColor(unpack(Theme.picker.rowBgSelected))
        elseif math.mod(i, 2) == 0 then
          row.background:SetVertexColor(unpack(Theme.picker.rowBgAlt))
        else
          row.background:SetVertexColor(unpack(Theme.picker.rowBg))
        end
        row.index = i
        row.category = nil
      end
      row:Show()
    else
      row:Hide()
    end
  end
  picker.content:SetHeight(math.max(1, table.getn(results) * ROW_HEIGHT))
  picker.scrollbar:ensure(selected, ROW_HEIGHT)
  picker.scrollbar:update()
end
